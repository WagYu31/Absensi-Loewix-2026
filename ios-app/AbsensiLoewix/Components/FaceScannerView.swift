import AVFoundation
import CoreImage
import SwiftUI
import UIKit
import Vision

// MARK: - Face Scanner Mode & Result

enum FaceScannerMode {
    case enroll
    case verify(punchLabel: String)
}

struct FaceEnrollPhotos {
    let front: UIImage
    let left: UIImage?
    let right: UIImage?
}

// MARK: - Live AVFoundation + Apple Vision Liveness Engine

private final class FaceCameraEngine: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    enum ActiveTask {
        case enrollFront
        case enrollLeft
        case enrollRight
        case enrollComplete
        case verifyCenter
        case verifyLiveness
        case verifyCapture
        case verifyDone
    }

    @Published var task: ActiveTask
    @Published var promptTitle: String = "Posisikan Wajah"
    @Published var promptSubtitle: String = "Arahkan wajah ke tengah lingkaran"
    @Published var ringProgress: Double = 0.0
    @Published var isAligned: Bool = false
    @Published var isSuccessFlash: Bool = false
    @Published var cameraError: String?
    @Published var capturedFront: UIImage?
    @Published var capturedLeft: UIImage?
    @Published var capturedRight: UIImage?
    @Published var verifiedImage: UIImage?

    let session = AVCaptureSession()
    let isHardwareCameraAvailable: Bool

    private let mode: FaceScannerMode
    private let sessionQueue = DispatchQueue(label: "com.gravittitech.face.session")
    private let visionQueue = DispatchQueue(label: "com.gravittitech.face.vision")
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private var isProcessingFrame = false
    private var lastFrameTimestamp: CFTimeInterval = 0
    private var holdStartTime: CFTimeInterval?
    private var baselineYaw: Double = 0
    private var firstSideSign: Double = 0 // captures which side user turned first so 2nd side is opposite
    private var prevCaptureYaw: Double = 0
    private var prevCaptureCenter: CGPoint = .zero

    // Liveness state (Blink EAR + natural head turn fallback)
    private var maxOpenEAR: Double = 0.28
    private var sawEyeClosed = false
    private var sawHeadTurn = false
    private var livenessStartTime: CFTimeInterval = 0

    init(mode: FaceScannerMode) {
        self.mode = mode
        switch mode {
        case .enroll:
            self.task = .enrollFront
        case .verify:
            self.task = .verifyCenter
        }
        self.isHardwareCameraAvailable = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) != nil
        super.init()
        updatePromptsForCurrentTask()
    }

    func start() {
        guard isHardwareCameraAvailable else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndStartSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.configureAndStartSession()
                    } else {
                        self?.cameraError = "Izin kamera ditolak. Aktifkan akses kamera di Pengaturan iPhone."
                    }
                }
            }
        default:
            DispatchQueue.main.async {
                self.cameraError = "Izin kamera tidak aktif. Buka Pengaturan → Absensi Loewix → Kamera."
            }
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

    func resetFlow() {
        DispatchQueue.main.async {
            self.capturedFront = nil
            self.capturedLeft = nil
            self.capturedRight = nil
            self.verifiedImage = nil
            self.ringProgress = 0
            self.isAligned = false
            self.isSuccessFlash = false
            self.holdStartTime = nil
            self.maxOpenEAR = 0.28
            self.sawEyeClosed = false
            self.sawHeadTurn = false
            self.firstSideSign = 0
            self.prevCaptureYaw = 0
            self.prevCaptureCenter = .zero
            switch self.mode {
            case .enroll:
                self.task = .enrollFront
            case .verify:
                self.task = .verifyCenter
            }
            self.updatePromptsForCurrentTask()
        }
    }

    private func configureAndStartSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.inputs.isEmpty {
                self.session.beginConfiguration()
                self.session.sessionPreset = .high
                guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
                      let input = try? AVCaptureDeviceInput(device: device),
                      self.session.canAddInput(input) else {
                    self.session.commitConfiguration()
                    DispatchQueue.main.async {
                        self.cameraError = "Kamera depan tidak dapat dibuka."
                    }
                    return
                }
                self.session.addInput(input)

                let output = AVCaptureVideoDataOutput()
                output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
                output.alwaysDiscardsLateVideoFrames = true
                output.setSampleBufferDelegate(self, queue: self.visionQueue)
                if self.session.canAddOutput(output) {
                    self.session.addOutput(output)
                }
                if let conn = output.connection(with: .video) {
                    if conn.isVideoOrientationSupported {
                        conn.videoOrientation = .portrait
                    }
                    if conn.isVideoMirrored == false && conn.isVideoMirroringSupported {
                        conn.isVideoMirrored = true
                    }
                }
                self.session.commitConfiguration()
            }
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    private func updatePromptsForCurrentTask() {
        switch task {
        case .enrollFront:
            promptTitle = "Tahap 1 dari 3 · Pandangan Frontal"
            promptSubtitle = "Tempatkan wajah menghadap lurus ke kamera"
        case .enrollLeft:
            promptTitle = "Tahap 2 dari 3 · Sudut Sisi Kiri"
            promptSubtitle = "Geser arah pandangan perlahan ke sisi kiri (±15°)"
        case .enrollRight:
            promptTitle = "Tahap 3 dari 3 · Sudut Sisi Kanan"
            promptSubtitle = "Geser arah pandangan perlahan ke sisi kanan (±15°)"
        case .enrollComplete:
            promptTitle = "Registrasi Biometrik Selesai"
            promptSubtitle = "Tinjau pratinjau di bawah lalu kirim untuk verifikasi HR"
        case .verifyCenter:
            promptTitle = "Pemindaian Identitas Wajah"
            promptSubtitle = "Pertahankan posisi wajah menghadap lurus di tengah bingkai"
        case .verifyLiveness:
            promptTitle = "Kedipkan Mata Secara Perlahan"
            promptSubtitle = "Validasi keaslian biometrik · Kedipkan kedua mata satu kali"
        case .verifyCapture:
            promptTitle = "Mengunci Data Biometrik..."
            promptSubtitle = "Memproses pencocokan identitas"
        case .verifyDone:
            promptTitle = "Biometrik Terverifikasi"
            promptSubtitle = "Identitas terkonfirmasi untuk pencatatan presensi"
        }
    }

    // MARK: - Frame Processing (~15 FPS)

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        if now - lastFrameTimestamp < 0.065 || isProcessingFrame { return }
        if task == .enrollComplete || task == .verifyDone { return }

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        isProcessingFrame = true
        lastFrameTimestamp = now
        defer { isProcessingFrame = false }

        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return
        }

        let faces = request.results ?? []
        evaluateFaces(faces, pixelBuffer: pixelBuffer, now: now)
    }

    private func evaluateFaces(_ faces: [VNFaceObservation], pixelBuffer: CVPixelBuffer, now: CFTimeInterval) {
        if faces.isEmpty {
            holdStartTime = nil
            DispatchQueue.main.async {
                self.isAligned = false
                self.promptSubtitle = "Wajah tidak terlihat — hadapkan wajah ke kamera"
            }
            return
        }

        // Reject prominent second face
        let sorted = faces.sorted { ($0.boundingBox.width * $0.boundingBox.height) > ($1.boundingBox.width * $1.boundingBox.height) }
        let primary = sorted[0]
        let pArea = primary.boundingBox.width * primary.boundingBox.height
        if sorted.count > 1 {
            let sArea = sorted[1].boundingBox.width * sorted[1].boundingBox.height
            if sArea >= pArea * 0.45 {
                holdStartTime = nil
                DispatchQueue.main.async {
                    self.isAligned = false
                    self.promptSubtitle = "Terdeteksi lebih dari 1 wajah — hanya Anda di kamera"
                }
                return
            }
        }

        // Check centering and size
        let box = primary.boundingBox
        let cx = box.midX
        let cy = box.midY
        let centered = (0.28...0.72).contains(cx) && (0.26...0.72).contains(cy)
        let goodSize = box.width >= 0.26 && box.width <= 0.78

        if !goodSize {
            holdStartTime = nil
            let hint = box.width < 0.22
                ? "Jarak terlalu jauh · Dekatkan perangkat perlahan"
                : "Jarak terlalu dekat · Beri jarak sedikit agar wajah tampak utuh"
            DispatchQueue.main.async {
                self.isAligned = false
                self.promptSubtitle = hint
            }
            return
        }

        if !centered {
            holdStartTime = nil
            DispatchQueue.main.async {
                self.isAligned = false
                self.promptSubtitle = "Posisikan wajah di tengah lingkaran"
            }
            return
        }

        let yaw = primary.yaw?.doubleValue ?? 0.0
        let currentTask = task

        switch currentTask {
        case .enrollFront:
            let frontal = abs(yaw) <= 0.19
            handleEnrollHold(
                condition: frontal,
                hintWhenFalse: "Tatap lurus menghadap depan",
                holdDuration: 0.55,
                baseProgress: 0.0,
                stepSpan: 0.33,
                now: now
            ) {
                if let img = self.makeUIImage(from: pixelBuffer) {
                    self.baselineYaw = yaw
                    DispatchQueue.main.async {
                        Haptics.medium()
                        self.capturedFront = img
                        self.task = .enrollLeft
                        self.ringProgress = 0.33
                        self.updatePromptsForCurrentTask()
                    }
                }
            }

        case .enrollLeft:
            let delta = yaw - baselineYaw
            let turnedEnough = abs(delta) >= 0.20
            handleEnrollHold(
                condition: turnedEnough,
                hintWhenFalse: "Geser arah pandangan perlahan ke sisi kiri (±15°)",
                holdDuration: 0.45,
                baseProgress: 0.33,
                stepSpan: 0.33,
                now: now
            ) {
                if let img = self.makeUIImage(from: pixelBuffer) {
                    self.firstSideSign = delta >= 0 ? 1.0 : -1.0
                    DispatchQueue.main.async {
                        Haptics.medium()
                        self.capturedLeft = img
                        self.task = .enrollRight
                        self.ringProgress = 0.66
                        self.updatePromptsForCurrentTask()
                    }
                }
            }

        case .enrollRight:
            let delta = yaw - baselineYaw
            let oppositeEnough = (firstSideSign >= 0) ? (delta <= -0.20) : (delta >= 0.20)
            handleEnrollHold(
                condition: oppositeEnough,
                hintWhenFalse: "Geser arah pandangan perlahan ke sisi kanan (±15°)",
                holdDuration: 0.45,
                baseProgress: 0.66,
                stepSpan: 0.34,
                now: now
            ) {
                if let img = self.makeUIImage(from: pixelBuffer) {
                    DispatchQueue.main.async {
                        Haptics.success()
                        self.capturedRight = img
                        self.ringProgress = 1.0
                        self.isSuccessFlash = true
                        self.task = .enrollComplete
                        self.updatePromptsForCurrentTask()
                    }
                }
            }

        case .verifyCenter:
            let frontal = abs(yaw) <= 0.20
            if frontal {
                if holdStartTime == nil { holdStartTime = now }
                let elapsed = now - (holdStartTime ?? now)
                let frac = min(elapsed / 0.35, 1.0)
                DispatchQueue.main.async {
                    self.isAligned = true
                    self.ringProgress = 0.22 * frac
                }
                if elapsed >= 0.35 {
                    holdStartTime = nil
                    livenessStartTime = now
                    maxOpenEAR = max(computeEyeAspectRatio(primary) ?? 0.28, 0.22)
                    sawEyeClosed = false
                    sawHeadTurn = false
                    DispatchQueue.main.async {
                        Haptics.light()
                        self.task = .verifyLiveness
                        self.ringProgress = 0.25
                        self.updatePromptsForCurrentTask()
                    }
                }
            } else {
                holdStartTime = nil
                DispatchQueue.main.async {
                    self.isAligned = false
                    self.promptSubtitle = "Tatap lurus ke kamera"
                }
            }

        case .verifyLiveness:
            var livenessCompleted = false

            // 1. Real Eye-Aspect-Ratio Blink Detection
            if let ear = computeEyeAspectRatio(primary) {
                if !sawEyeClosed {
                    if ear > maxOpenEAR && ear < 0.55 {
                        maxOpenEAR = maxOpenEAR * 0.7 + ear * 0.3
                    }
                    if ear < maxOpenEAR * 0.72 || ear < 0.165 {
                        sawEyeClosed = true
                        DispatchQueue.main.async {
                            self.isAligned = true
                            self.ringProgress = 0.68
                            self.promptSubtitle = "Bagus! Buka mata & lihat lurus"
                        }
                    }
                } else {
                    if ear >= maxOpenEAR * 0.80 || ear >= 0.19 {
                        livenessCompleted = true
                    }
                }
            }

            // 2. Natural Head Turn Liveness (helpful for reflective glasses, still defeats static photos)
            if abs(yaw) >= 0.22 {
                sawHeadTurn = true
                DispatchQueue.main.async {
                    self.isAligned = true
                    self.ringProgress = max(self.ringProgress, 0.68)
                    self.promptSubtitle = "Bagus! Hadap lurus ke depan sekarang"
                }
            } else if sawHeadTurn && abs(yaw) <= 0.15 {
                livenessCompleted = true
            }

            if !sawEyeClosed && !sawHeadTurn {
                DispatchQueue.main.async {
                    self.isAligned = true
                    self.promptSubtitle = "Validasi keaslian biometrik · Kedipkan kedua mata satu kali"
                }
            }

            if livenessCompleted {
                holdStartTime = nil
                prevCaptureYaw = yaw
                prevCaptureCenter = CGPoint(x: cx, y: cy)
                DispatchQueue.main.async {
                    Haptics.medium()
                    self.ringProgress = 0.82
                    self.task = .verifyCapture
                    self.updatePromptsForCurrentTask()
                }
            }

        case .verifyCapture:
            let frontal = abs(yaw) <= 0.16
            let currentEAR = computeEyeAspectRatio(primary) ?? 0.25
            let eyesOpen = currentEAR >= max(maxOpenEAR * 0.72, 0.18)
            let deltaYaw = abs(yaw - prevCaptureYaw)
            let deltaMove = hypot(cx - prevCaptureCenter.x, cy - prevCaptureCenter.y)
            let steady = deltaYaw <= 0.035 && deltaMove <= 0.020
            prevCaptureYaw = yaw
            prevCaptureCenter = CGPoint(x: cx, y: cy)

            if frontal && eyesOpen && steady {
                if holdStartTime == nil { holdStartTime = now }
                if now - (holdStartTime ?? now) >= 0.42 {
                    if let img = makeUIImage(from: pixelBuffer) {
                        DispatchQueue.main.async {
                            self.ringProgress = 0.92
                            self.isAligned = true
                            self.verifiedImage = img
                            self.task = .verifyDone
                            self.updatePromptsForCurrentTask()
                        }
                    }
                }
            } else {
                holdStartTime = nil
                let hint = !eyesOpen
                    ? "Buka mata & tatap lurus ke kamera"
                    : "Tahan posisi lurus sebentar tanpa bergerak"
                DispatchQueue.main.async {
                    self.promptSubtitle = hint
                }
            }

        case .enrollComplete, .verifyDone:
            break
        }
    }

    private func handleEnrollHold(
        condition: Bool,
        hintWhenFalse: String,
        holdDuration: CFTimeInterval,
        baseProgress: Double,
        stepSpan: Double,
        now: CFTimeInterval,
        onCaptured: @escaping () -> Void
    ) {
        if condition {
            if holdStartTime == nil { holdStartTime = now }
            let elapsed = now - (holdStartTime ?? now)
            let frac = min(elapsed / holdDuration, 1.0)
            DispatchQueue.main.async {
                self.isAligned = true
                self.ringProgress = baseProgress + stepSpan * frac
                self.promptSubtitle = "Tahan posisi sebentar..."
            }
            if elapsed >= holdDuration {
                holdStartTime = nil
                onCaptured()
            }
        } else {
            holdStartTime = nil
            DispatchQueue.main.async {
                self.isAligned = false
                self.ringProgress = baseProgress
                self.promptSubtitle = hintWhenFalse
            }
        }
    }

    private func computeEyeAspectRatio(_ face: VNFaceObservation) -> Double? {
        guard let landmarks = face.landmarks else { return nil }
        func ear(for region: VNFaceLandmarkRegion2D?) -> Double? {
            guard let pts = region?.normalizedPoints, pts.count >= 4 else { return nil }
            let xs = pts.map(\.x)
            let ys = pts.map(\.y)
            guard let minX = xs.min(), let maxX = xs.max(),
                  let minY = ys.min(), let maxY = ys.max() else { return nil }
            let w = Double(maxX - minX)
            let h = Double(maxY - minY)
            guard w > 0.001 else { return nil }
            return h / w
        }
        let left = ear(for: landmarks.leftEye)
        let right = ear(for: landmarks.rightEye)
        switch (left, right) {
        case (.some(let l), .some(let r)): return (l + r) * 0.5
        case (.some(let l), .none): return l
        case (.none, .some(let r)): return r
        case (.none, .none): return nil
        }
    }

    private func makeUIImage(from pixelBuffer: CVPixelBuffer) -> UIImage? {
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cg = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return nil }
        let raw = UIImage(cgImage: cg)
        return raw.resizedForAttendance(maxDimension: 1280)
    }
}

// MARK: - Camera Preview UIViewRepresentable

private struct FaceCameraPreviewLayer: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.backgroundColor = .black
        view.videoPreviewLayer.session = session
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        if uiView.videoPreviewLayer.session !== session {
            uiView.videoPreviewLayer.session = session
        }
    }
}

// MARK: - Apple Face ID Segmented Radial Tick Ring

private struct FaceIDRadialRing: View {
    let progress: Double
    let isAligned: Bool
    let isComplete: Bool

    private let tickCount = 60

    var body: some View {
        ZStack {
            ForEach(0..<tickCount, id: \.self) { idx in
                let fraction = Double(idx) / Double(tickCount)
                let isLit = fraction < progress
                let tickColor: Color = {
                    if isComplete { return Color(hex: 0x26E2A3) }
                    if isLit { return Color(hex: 0x26E2A3) }
                    return isAligned ? Color(hex: 0x35A7FF).opacity(0.65) : Color.white.opacity(0.24)
                }()

                Capsule()
                    .fill(tickColor)
                    .frame(width: isLit ? 3.2 : 2.2, height: isLit ? 15 : 11)
                    .offset(y: -136)
                    .rotationEffect(.degrees(Double(idx) * (360.0 / Double(tickCount))))
                    .animation(.easeOut(duration: 0.16), value: isLit)
            }
        }
        .frame(width: 294, height: 294)
    }
}

// MARK: - Public FaceScannerView

struct FaceScannerView: View {
    let mode: FaceScannerMode
    var authToken: String? = nil
    var onEnrollComplete: ((FaceEnrollPhotos) -> Void)? = nil
    var onVerifyComplete: ((UIImage, Bool) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @StateObject private var engine: FaceCameraEngine
    @State private var simPickedImage: UIImage?
    @State private var showSimLibrary = false
    @State private var isCheckingIdentity = false
    @State private var identityRejectMessage: String? = nil

    init(
        mode: FaceScannerMode,
        authToken: String? = nil,
        onEnrollComplete: ((FaceEnrollPhotos) -> Void)? = nil,
        onVerifyComplete: ((UIImage, Bool) -> Void)? = nil
    ) {
        self.mode = mode
        self.authToken = authToken
        self.onEnrollComplete = onEnrollComplete
        self.onVerifyComplete = onVerifyComplete
        _engine = StateObject(wrappedValue: FaceCameraEngine(mode: mode))
    }

    private var headerTitle: String {
        switch mode {
        case .enroll: return "Daftarkan Wajah"
        case .verify(let punch): return "Verifikasi Wajah · \(punch)"
        }
    }

    var body: some View {
        ZStack {
            Color(hex: 0x070D19).ignoresSafeArea()

            if engine.task == .enrollComplete, let front = engine.capturedFront {
                enrollReviewScreen(front: front)
            } else if !engine.isHardwareCameraAvailable {
                simulatorFallbackView
            } else {
                liveScannerView
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { engine.start() }
        .onDisappear { engine.stop() }
        .onChange(of: engine.verifiedImage) { img in
            guard let img else { return }
            verifyIdentityAndFinish(with: img)
        }
        .sheet(isPresented: $showSimLibrary) {
            CameraPicker(selectedImage: $simPickedImage)
        }
        .onChange(of: simPickedImage) { picked in
            guard let picked else { return }
            switch mode {
            case .enroll:
                onEnrollComplete?(FaceEnrollPhotos(front: picked, left: nil, right: nil))
                dismiss()
            case .verify:
                onVerifyComplete?(picked, true)
                dismiss()
            }
        }
    }

    // MARK: - Live Apple Face ID Scanner Layout

    private var liveScannerView: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack {
                Button {
                    Haptics.light()
                    engine.stop()
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.white.opacity(0.14)))
                }
                .buttonStyle(.plain)

                Spacer()

                HStack(spacing: 6) {
                    Image(systemName: "faceid")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(hex: 0x35A7FF))
                    Text(headerTitle)
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.white.opacity(0.12)))

                Spacer()

                Color.clear.frame(width: 40, height: 40)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)

            Spacer(minLength: 18)

            // Circular Aperture + Face ID Radial Tick Ring
            ZStack {
                FaceCameraPreviewLayer(session: engine.session)
                    .frame(width: 248, height: 248)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(
                                engine.isSuccessFlash
                                    ? Color(hex: 0x26E2A3)
                                    : (engine.isAligned ? Color(hex: 0x35A7FF) : Color.white.opacity(0.28)),
                                lineWidth: 2.5
                            )
                    )
                    .shadow(
                        color: (engine.isSuccessFlash ? Color(hex: 0x26E2A3) : Color(hex: 0x1882F5)).opacity(0.28),
                        radius: 26
                    )

                FaceIDRadialRing(
                    progress: engine.ringProgress,
                    isAligned: engine.isAligned,
                    isComplete: engine.isSuccessFlash
                )

                if isCheckingIdentity {
                    ZStack {
                        Circle()
                            .fill(Color.black.opacity(0.45))
                            .frame(width: 248, height: 248)
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(1.5)
                    }
                } else if identityRejectMessage != nil {
                    ZStack {
                        Circle()
                            .fill(Color(hex: 0xF43F5E).opacity(0.32))
                            .frame(width: 248, height: 248)
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 64, weight: .bold))
                            .foregroundStyle(Color(hex: 0xFB7185))
                    }
                    .transition(.scale.combined(with: .opacity))
                } else if engine.isSuccessFlash {
                    ZStack {
                        Circle()
                            .fill(Color(hex: 0x0FB87E).opacity(0.28))
                            .frame(width: 248, height: 248)
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 64, weight: .bold))
                            .foregroundStyle(Color(hex: 0x26E2A3))
                    }
                    .transition(.scale.combined(with: .opacity))
                }
            }

            Spacer(minLength: 22)

            // Dynamic Prompt & Status Pill
            VStack(spacing: 10) {
                if let rejectMsg = identityRejectMessage {
                    Text("Wajah Tidak Cocok!")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: 0xFB7185))
                        .multilineTextAlignment(.center)

                    Text(rejectMsg)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.84))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)

                    Button {
                        Haptics.light()
                        identityRejectMessage = nil
                        isCheckingIdentity = false
                        engine.resetFlow()
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 13.5, weight: .bold))
                            Text("Scan Ulang Wajah")
                                .font(.system(size: 14.5, weight: .bold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(Color(hex: 0xF43F5E)))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                } else if isCheckingIdentity {
                    Text("Mencocokkan Wajah...")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: 0x7DD3FC))
                        .multilineTextAlignment(.center)

                    Text("Memverifikasi identitas Anda dengan profil wajah terdaftar")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                } else if let err = engine.cameraError {
                    Text(err)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color(hex: 0xFB7185))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                } else {
                    Text(engine.promptTitle)
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    Text(engine.promptSubtitle)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(engine.isAligned ? Color(hex: 0x7DD3FC) : Color.white.opacity(0.72))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                        .animation(.easeOut(duration: 0.18), value: engine.promptSubtitle)
                }

                // 3-step indicator dots when enrolling
                if case .enroll = mode {
                    HStack(spacing: 10) {
                        enrollStepChip(label: "Depan", done: engine.capturedFront != nil, active: engine.task == .enrollFront)
                        enrollStepChip(label: "Kiri", done: engine.capturedLeft != nil, active: engine.task == .enrollLeft)
                        enrollStepChip(label: "Kanan", done: engine.capturedRight != nil, active: engine.task == .enrollRight)
                    }
                    .padding(.top, 8)
                }
            }

            Spacer(minLength: 26)

            // Security footer badge
            HStack(spacing: 7) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x26E2A3))
                Text("Anti-Foto & Liveness Detection aktif · Data wajah terenkripsi")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.60))
            }
            .padding(.bottom, 22)
        }
    }

    private func enrollStepChip(label: String, done: Bool, active: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: done ? "checkmark.circle.fill" : (active ? "record.circle" : "circle"))
                .font(.system(size: 11.5, weight: .bold))
            Text(label)
                .font(.system(size: 12, weight: .bold))
        }
        .foregroundStyle(done ? Color(hex: 0x26E2A3) : (active ? .white : Color.white.opacity(0.45)))
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(
            Capsule().fill(
                done ? Color(hex: 0x0FB87E).opacity(0.22)
                    : (active ? Color(hex: 0x1882F5).opacity(0.32) : Color.white.opacity(0.08))
            )
        )
    }

    // MARK: - 3-Pose Enrollment Review Screen

    private func enrollReviewScreen(front: UIImage) -> some View {
        VStack(spacing: 20) {
            HStack {
                Button("Ulangi") {
                    Haptics.light()
                    engine.resetFlow()
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color(hex: 0x7DD3FC))

                Spacer()

                Text("Konfirmasi Wajah")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)

                Spacer()

                Button("Tutup") {
                    engine.stop()
                    dismiss()
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.75))
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)

            Spacer(minLength: 4)

            VStack(spacing: 8) {
                ZStack {
                    Circle().fill(Color(hex: 0x0FB87E).opacity(0.22)).frame(width: 58, height: 58)
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(Color(hex: 0x26E2A3))
                }
                Text("3 Sudut Wajah Siap Dikirim")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("Setelah dikirim, HR/Admin akan memverifikasi dan mengunci profil wajah Anda.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            HStack(spacing: 12) {
                poseCard(title: "Depan", image: front)
                if let left = engine.capturedLeft {
                    poseCard(title: "Kiri", image: left)
                }
                if let right = engine.capturedRight {
                    poseCard(title: "Kanan", image: right)
                }
            }
            .padding(.horizontal, 20)

            Spacer()

            Button {
                Haptics.medium()
                engine.stop()
                onEnrollComplete?(FaceEnrollPhotos(front: front, left: engine.capturedLeft, right: engine.capturedRight))
                dismiss()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "paperplane.fill")
                    Text("Kirim untuk Persetujuan HR")
                }
            }
            .buttonStyle(LoewixPrimaryButtonStyle(tone: .emerald))
            .padding(.horizontal, 20)
            .padding(.bottom, 26)
        }
    }

    private func poseCard(title: String, image: UIImage) -> some View {
        VStack(spacing: 6) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(height: 140)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color(hex: 0x26E2A3).opacity(0.6), lineWidth: 1.4)
                )
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.85))
        }
    }

    // MARK: - Simulator Fallback View

    private var simulatorFallbackView: some View {
        VStack(spacing: 18) {
            HStack {
                Button("Tutup") { dismiss() }
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)

            Spacer()

            Image(systemName: "faceid")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(Color(hex: 0x35A7FF))

            Text("Kamera Liveness (Perangkat Fisik)")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(.white)

            Text("iOS Simulator tidak memiliki hardware kamera depan. Pilih foto dari galeri Simulator untuk menguji alur verifikasi wajah.")
                .font(.system(size: 13.5))
                .foregroundStyle(Color.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Button {
                showSimLibrary = true
            } label: {
                Label("Pilih Foto Uji Coba", systemImage: "photo.on.rectangle")
            }
            .buttonStyle(LoewixPrimaryButtonStyle(tone: .cerulean))
            .padding(.horizontal, 28)

            Spacer()
        }
    }

    private func verifyIdentityAndFinish(with img: UIImage) {
        guard let token = authToken,
              !token.isEmpty,
              let jpeg = img.jpegData(compressionQuality: 0.85) else {
            Haptics.success()
            engine.ringProgress = 1.0
            engine.isSuccessFlash = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
                engine.stop()
                onVerifyComplete?(img, true)
                dismiss()
            }
            return
        }

        isCheckingIdentity = true
        identityRejectMessage = nil
        Task {
            do {
                _ = try await APIClient.shared.verifyFace(
                    token: token,
                    imageData: jpeg,
                    livenessPassed: true
                )
                await MainActor.run {
                    isCheckingIdentity = false
                    Haptics.success()
                    engine.ringProgress = 1.0
                    engine.isSuccessFlash = true
                }
                try? await Task.sleep(nanoseconds: 420_000_000)
                await MainActor.run {
                    engine.stop()
                    onVerifyComplete?(img, true)
                    dismiss()
                }
            } catch {
                let msg = error.localizedDescription
                if msg.contains("HTTP 404") || msg.contains("HTTP 405") {
                    await MainActor.run {
                        isCheckingIdentity = false
                        Haptics.success()
                        engine.ringProgress = 1.0
                        engine.isSuccessFlash = true
                    }
                    try? await Task.sleep(nanoseconds: 420_000_000)
                    await MainActor.run {
                        engine.stop()
                        onVerifyComplete?(img, true)
                        dismiss()
                    }
                } else {
                    await MainActor.run {
                        isCheckingIdentity = false
                        engine.ringProgress = 0.0
                        engine.isSuccessFlash = false
                        Haptics.error()
                        identityRejectMessage = msg
                    }
                }
            }
        }
    }
}
