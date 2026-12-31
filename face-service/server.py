#!/usr/bin/env python3
"""
Loewix Self-Hosted Face Recognition Service (OpenCV YuNet + SFace ONNX)
Binds to 127.0.0.1:8091 by default (internal localhost only).

Endpoints:
  GET  /health  -> service & model readiness
  POST /detect  -> fast 5-keypoint YuNet bounding box & 3D head pose (~3 ms)
  POST /embed   -> extract 128-D L2-normalized face embedding from image
  POST /verify  -> compare image against 1..N reference embeddings
"""

import base64
import json
import math
import os
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any, Dict, List, Optional, Tuple

import cv2
import numpy as np

HOST = os.environ.get("FACE_SERVICE_HOST", "127.0.0.1")
PORT = int(os.environ.get("FACE_SERVICE_PORT", "8091"))
MODEL_DIR = os.environ.get(
    "FACE_MODEL_DIR", os.path.join(os.path.dirname(os.path.abspath(__file__)), "models")
)
YUNET_PATH = os.path.join(MODEL_DIR, "face_detection_yunet_2023mar.onnx")
SFACE_PATH = os.path.join(MODEL_DIR, "face_recognition_sface_2021dec.onnx")

DEFAULT_THRESHOLD = float(os.environ.get("FACE_MATCH_THRESHOLD", "0.34"))
MAX_IMAGE_DIM = 1280
MAX_BODY_BYTES = 12 * 1024 * 1024


def cosine_similarity(a: np.ndarray, b: np.ndarray) -> float:
    na = float(np.linalg.norm(a))
    nb = float(np.linalg.norm(b))
    if na == 0.0 or nb == 0.0:
        return 0.0
    return float(np.dot(a, b) / (na * nb))


def cosine_to_percent(cos_val: float, threshold: float = DEFAULT_THRESHOLD) -> float:
    """Map SFace cosine similarity into intuitive 0-99.5% score (threshold -> 75%)."""
    if cos_val <= 0.0:
        return 0.0
    if cos_val < threshold:
        pct = (cos_val / max(threshold, 0.01)) * 75.0
    else:
        top = 0.72
        frac = min(max((cos_val - threshold) / max(top - threshold, 0.05), 0.0), 1.0)
        pct = 75.0 + frac * 24.5
    return round(min(max(pct, 0.0), 99.5), 2)


class FaceEngine:
    def __init__(self, yunet_path: str, sface_path: str) -> None:
        if not os.path.isfile(yunet_path):
            raise FileNotFoundError(f"Model YuNet tidak ditemukan: {yunet_path}")
        if not os.path.isfile(sface_path):
            raise FileNotFoundError(f"Model SFace tidak ditemukan: {sface_path}")

        self.lock = threading.Lock()
        self.pose_lock = threading.Lock()
        self.clahe = cv2.createCLAHE(clipLimit=2.2, tileGridSize=(8, 8))
        self.detector = cv2.FaceDetectorYN.create(
            model=yunet_path,
            config="",
            input_size=(320, 320),
            score_threshold=0.50,
            nms_threshold=0.3,
            top_k=10,
        )
        self.pose_detector = cv2.FaceDetectorYN.create(
            model=yunet_path,
            config="",
            input_size=(320, 320),
            score_threshold=0.44,
            nms_threshold=0.3,
            top_k=5,
        )
        self.recognizer = cv2.FaceRecognizerSF.create(model=sface_path, config="")

    def _enhance_backlit(self, img: np.ndarray) -> np.ndarray:
        lab = cv2.cvtColor(img, cv2.COLOR_BGR2LAB)
        l_ch, a_ch, b_ch = cv2.split(lab)
        l_eq = self.clahe.apply(l_ch)
        return cv2.cvtColor(cv2.merge((l_eq, a_ch, b_ch)), cv2.COLOR_LAB2BGR)

    def _decode_image(self, raw_bytes: bytes) -> Optional[np.ndarray]:
        arr = np.frombuffer(raw_bytes, dtype=np.uint8)
        img = cv2.imdecode(arr, cv2.IMREAD_COLOR)
        if img is None or img.size == 0:
            return None
        h, w = img.shape[:2]
        longest = max(h, w)
        if longest > MAX_IMAGE_DIM:
            scale = MAX_IMAGE_DIM / float(longest)
            img = cv2.resize(
                img, (int(w * scale), int(h * scale)), interpolation=cv2.INTER_AREA
            )
        return img

    def detect_frame(self, raw_bytes: bytes) -> Tuple[Optional[Dict[str, Any]], Optional[str], Optional[str]]:
        img = self._decode_image(raw_bytes)
        if img is None:
            return None, "invalid_image", "Format gambar tidak dapat dibaca."

        h, w = img.shape[:2]
        with self.pose_lock:
            self.pose_detector.setInputSize((w, h))
            _, faces = self.pose_detector.detect(img)
            if faces is None or len(faces) == 0:
                enh = self._enhance_backlit(img)
                _, faces = self.pose_detector.detect(enh)

        if faces is None or len(faces) == 0:
            return (
                {
                    "has_face": False,
                    "face_count": 0,
                    "img_w": w,
                    "img_h": h,
                },
                None,
                None,
            )

        sorted_faces = sorted(
            faces, key=lambda f: float(f[2]) * float(f[3]), reverse=True
        )
        primary = sorted_faces[0]
        bx, by = float(primary[0]), float(primary[1])
        bw, bh = float(primary[2]), float(primary[3])
        x_re, y_re = float(primary[4]), float(primary[5])
        x_le, y_le = float(primary[6]), float(primary[7])
        x_nt, y_nt = float(primary[8]), float(primary[9])
        det_score = float(primary[14])

        eye_mid_x = 0.5 * (x_re + x_le)
        eye_span = max(math.hypot(x_le - x_re, y_le - y_re), bw * 0.22, 1.0)
        eye_ratio = (x_nt - eye_mid_x) / eye_span
        raw_yaw_deg = math.degrees(math.atan2(eye_ratio, 0.57))
        pitch_ratio = (y_nt - by) / max(bh, 1.0)
        roll_deg = math.degrees(math.atan2(y_le - y_re, max(1.0, x_le - x_re)))

        return (
            {
                "has_face": True,
                "face_count": len(sorted_faces),
                "det_score": round(det_score, 4),
                "img_w": w,
                "img_h": h,
                "box": {
                    "x": round(bx, 2),
                    "y": round(by, 2),
                    "w": round(bw, 2),
                    "h": round(bh, 2),
                },
                "raw_yaw_deg": round(raw_yaw_deg, 2),
                "pitch_ratio": round(pitch_ratio, 4),
                "roll_deg": round(roll_deg, 2),
            },
            None,
            None,
        )

    def extract(self, raw_bytes: bytes) -> Tuple[Optional[Dict[str, Any]], Optional[str], Optional[str]]:
        img = self._decode_image(raw_bytes)
        if img is None:
            return None, "invalid_image", "Format gambar tidak dapat dibaca."

        h, w = img.shape[:2]
        with self.lock:
            self.detector.setInputSize((w, h))
            _, faces = self.detector.detect(img)
            work_img = img

            if faces is None or len(faces) == 0:
                work_img = self._enhance_backlit(img)
                _, faces = self.detector.detect(work_img)

            if faces is None or len(faces) == 0:
                return (
                    None,
                    "no_face",
                    "Wajah tidak terdeteksi. Pastikan wajah terlihat jelas dan pencahayaan cukup.",
                )

            # Sort faces by bounding box area descending
            sorted_faces = sorted(
                faces, key=lambda f: float(f[2]) * float(f[3]), reverse=True
            )
            primary = sorted_faces[0]
            pw, ph = float(primary[2]), float(primary[3])
            p_area = pw * ph
            det_score = float(primary[14])

            # Reject if a second prominent face (>= 45% area of primary) is in frame
            if len(sorted_faces) > 1:
                second = sorted_faces[1]
                s_area = float(second[2]) * float(second[3])
                s_score = float(second[14])
                if s_score >= 0.72 and s_area >= p_area * 0.45:
                    return (
                        None,
                        "multiple_faces",
                        "Terdeteksi lebih dari satu wajah. Pastikan hanya wajah Anda di dalam frame.",
                    )

            if min(pw, ph) < 34.0:
                return (
                    None,
                    "face_too_small",
                    "Wajah terlalu jauh dari kamera. Dekatkan wajah ke tengah layar.",
                )

            # Basic blur & backlit shadow check on face ROI (tolerant of older denoise cameras)
            x1 = max(int(primary[0]), 0)
            y1 = max(int(primary[1]), 0)
            x2 = min(int(primary[0] + pw), w)
            y2 = min(int(primary[1] + ph), h)
            roi = work_img[y1:y2, x1:x2]
            sharpness = 0.0
            if roi.size > 0:
                gray = cv2.cvtColor(roi, cv2.COLOR_BGR2GRAY)
                if work_img is img and float(gray.mean()) < 72.0:
                    work_img = self._enhance_backlit(img)
                    roi = work_img[y1:y2, x1:x2]
                    gray = cv2.cvtColor(roi, cv2.COLOR_BGR2GRAY)
                sharpness = float(cv2.Laplacian(gray, cv2.CV_64F).var())
                if sharpness < 4.0:
                    return (
                        None,
                        "blurry_face",
                        "Foto wajah terlalu gelap atau tertutup. Arahkan wajah ke tempat yang cukup cahaya.",
                    )

            aligned = self.recognizer.alignCrop(work_img, primary)
            feature = self.recognizer.feature(aligned).astype(np.float64).flatten()
            norm = float(np.linalg.norm(feature))
            if norm == 0.0 or math.isnan(norm):
                return None, "embedding_failed", "Gagal mengekstrak fitur wajah."
            feature = feature / norm

        return (
            {
                "embedding": [round(float(x), 6) for x in feature.tolist()],
                "det_score": round(det_score, 4),
                "face_area_ratio": round(p_area / float(w * h), 4),
                "sharpness": round(sharpness, 2),
                "face_count": len(sorted_faces),
            },
            None,
            None,
        )


ENGINE: Optional[FaceEngine] = None
ENGINE_ERROR: Optional[str] = None


def decode_image_payload(payload: Dict[str, Any]) -> Optional[bytes]:
    b64 = str(payload.get("image_base64") or "").strip()
    if not b64:
        return None
    if "," in b64 and b64.lower().startswith("data:image"):
        b64 = b64.split(",", 1)[1]
    b64 = b64.replace(" ", "+")
    try:
        return base64.b64decode(b64)
    except Exception:
        return None


class FaceRequestHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args: Any) -> None:
        # Keep stdout logs concise
        pass

    def _send_json(self, status: int, body: Dict[str, Any]) -> None:
        data = json.dumps(body).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def _read_json(self) -> Optional[Dict[str, Any]]:
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            return None
        if length <= 0 or length > MAX_BODY_BYTES:
            return None
        raw = self.rfile.read(length)
        try:
            return json.loads(raw.decode("utf-8"))
        except Exception:
            return None

    def do_GET(self) -> None:
        if self.path.rstrip("/") == "/health":
            self._send_json(
                200 if ENGINE is not None else 503,
                {
                    "ok": ENGINE is not None,
                    "engine": "opencv-yunet-sface",
                    "models_ready": ENGINE is not None,
                    "threshold": DEFAULT_THRESHOLD,
                    "error": ENGINE_ERROR,
                },
            )
            return
        self._send_json(404, {"ok": False, "error": "not_found"})

    def do_POST(self) -> None:
        if ENGINE is None:
            self._send_json(
                503,
                {
                    "ok": False,
                    "code": "engine_unavailable",
                    "message": f"Layanan pengenalan wajah belum siap: {ENGINE_ERROR}",
                },
            )
            return

        route = self.path.split("?", 1)[0].rstrip("/")
        payload = self._read_json()
        if payload is None:
            self._send_json(
                400,
                {"ok": False, "code": "invalid_json", "message": "Payload JSON tidak valid."},
            )
            return

        if route == "/detect":
            raw_img = decode_image_payload(payload)
            if not raw_img:
                self._send_json(
                    400,
                    {"ok": False, "code": "missing_image", "message": "image_base64 wajib diisi."},
                )
                return
            info, err_code, err_msg = ENGINE.detect_frame(raw_img)
            if err_code:
                self._send_json(
                    422, {"ok": False, "code": err_code, "message": err_msg}
                )
                return
            self._send_json(200, {"ok": True, **info})
            return

        if route == "/embed":
            raw_img = decode_image_payload(payload)
            if not raw_img:
                self._send_json(
                    400,
                    {"ok": False, "code": "missing_image", "message": "image_base64 wajib diisi."},
                )
                return
            info, err_code, err_msg = ENGINE.extract(raw_img)
            if err_code:
                self._send_json(
                    422, {"ok": False, "code": err_code, "message": err_msg}
                )
                return
            self._send_json(200, {"ok": True, **info})
            return

        if route == "/verify":
            raw_img = decode_image_payload(payload)
            refs = payload.get("reference_embeddings") or []
            threshold = float(payload.get("threshold") or DEFAULT_THRESHOLD)
            if not raw_img or not isinstance(refs, list) or len(refs) == 0:
                self._send_json(
                    400,
                    {
                        "ok": False,
                        "code": "invalid_input",
                        "message": "image_base64 dan reference_embeddings wajib diisi.",
                    },
                )
                return

            info, err_code, err_msg = ENGINE.extract(raw_img)
            if err_code:
                self._send_json(
                    422, {"ok": False, "code": err_code, "message": err_msg}
                )
                return

            probe = np.array(info["embedding"], dtype=np.float64)
            best_cos = -1.0
            for ref in refs:
                try:
                    ref_vec = np.array(ref, dtype=np.float64)
                    if ref_vec.shape == probe.shape:
                        sim = cosine_similarity(probe, ref_vec)
                        if sim > best_cos:
                            best_cos = sim
                except Exception:
                    continue

            if best_cos < -0.99:
                best_cos = 0.0

            score_pct = cosine_to_percent(best_cos, threshold)
            matched = best_cos >= threshold
            self._send_json(
                200,
                {
                    "ok": True,
                    "matched": matched,
                    "cosine": round(best_cos, 4),
                    "score_percent": score_pct,
                    "threshold": threshold,
                    "det_score": info["det_score"],
                },
            )
            return

        self._send_json(404, {"ok": False, "error": "not_found"})


def main() -> None:
    global ENGINE, ENGINE_ERROR
    try:
        ENGINE = FaceEngine(YUNET_PATH, SFACE_PATH)
        print(f"[face-service] YuNet + SFace loaded successfully from {MODEL_DIR}", flush=True)
    except Exception as exc:
        ENGINE_ERROR = str(exc)
        print(f"[face-service] ERROR loading models: {exc}", flush=True)

    server = ThreadingHTTPServer((HOST, PORT), FaceRequestHandler)
    print(f"[face-service] Listening on http://{HOST}:{PORT}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
