#!/usr/bin/env bash
set -euo pipefail

WEBROOT="/www/wwwroot/ssll.id-giti.com"
SRC_DIR="${WEBROOT}/face-service"
RUNTIME_DIR="${WEBROOT}/face-service-runtime"
MODEL_DIR="${RUNTIME_DIR}/models"
VENV_DIR="${RUNTIME_DIR}/venv"
SERVICE_DST="/etc/systemd/system/loewix-face.service"

if [[ "${EUID}" -ne 0 ]]; then
  echo "Harap jalankan sebagai root / sudo."
  exit 1
fi

echo "==> 1. Menyiapkan folder runtime ${RUNTIME_DIR}..."
mkdir -p "${RUNTIME_DIR}" "${MODEL_DIR}" "${WEBROOT}/uploads/face_profiles"
cp -f "${SRC_DIR}/server.py" "${RUNTIME_DIR}/server.py"
cp -f "${SRC_DIR}/requirements.txt" "${RUNTIME_DIR}/requirements.txt"
chmod 755 "${RUNTIME_DIR}/server.py"

echo "==> 2. Menyiapkan Python virtualenv & install opencv-python-headless + numpy..."
PYTHON_BIN="$(command -v python3 || true)"
if [[ -z "${PYTHON_BIN}" ]]; then
  echo "ERROR: python3 tidak ditemukan di server. Install python3 + python3-venv terlebih dahulu."
  exit 1
fi

if [[ ! -d "${VENV_DIR}" ]]; then
  "${PYTHON_BIN}" -m venv "${VENV_DIR}" || {
    echo "Mencoba install python3-venv..."
    apt-get update -qq && apt-get install -y -qq python3-venv libglib2.0-0 libgl1 >/dev/null 2>&1 || true
    "${PYTHON_BIN}" -m venv "${VENV_DIR}"
  }
fi

"${VENV_DIR}/bin/pip" install --upgrade pip -q
"${VENV_DIR}/bin/pip" install -r "${RUNTIME_DIR}/requirements.txt" -q

echo "==> 3. Mengunduh model ONNX resmi OpenCV Zoo (YuNet + SFace)..."
YUNET_FILE="${MODEL_DIR}/face_detection_yunet_2023mar.onnx"
SFACE_FILE="${MODEL_DIR}/face_recognition_sface_2021dec.onnx"

if [[ ! -s "${YUNET_FILE}" ]]; then
  curl -fSL -o "${YUNET_FILE}" \
    "https://github.com/opencv/opencv_zoo/raw/main/models/face_detection_yunet/face_detection_yunet_2023mar.onnx"
fi
if [[ ! -s "${SFACE_FILE}" ]]; then
  curl -fSL -o "${SFACE_FILE}" \
    "https://github.com/opencv/opencv_zoo/raw/main/models/face_recognition_sface/face_recognition_sface_2021dec.onnx"
fi

if id -u www >/dev/null 2>&1; then
  chown -R www:www "${RUNTIME_DIR}" "${WEBROOT}/uploads/face_profiles"
fi
chmod 775 "${WEBROOT}/uploads/face_profiles"

echo "==> 4. Memasang & menjalankan systemd service loewix-face..."
cp -f "${SRC_DIR}/face-service.service" "${SERVICE_DST}"
systemctl daemon-reload
systemctl enable loewix-face
systemctl restart loewix-face

echo "==> 5. Verifikasi loewix-face health endpoint..."
systemctl is-active loewix-face
curl -fsS --retry 10 --retry-delay 1 --retry-connrefused http://127.0.0.1:8091/health
echo ""
echo "SELESAI! Face Recognition Service aktif di http://127.0.0.1:8091"
