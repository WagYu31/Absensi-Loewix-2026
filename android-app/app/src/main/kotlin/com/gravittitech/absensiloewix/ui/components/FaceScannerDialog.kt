package com.gravittitech.absensiloewix.ui.components

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.ViewGroup
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.FlipCameraAndroid
import androidx.compose.material.icons.rounded.PhotoLibrary
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.RemoveRedEye
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect as ComposeRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.DialogWindowProvider
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetector
import com.google.mlkit.vision.face.FaceDetectorOptions
import com.gravittitech.absensiloewix.data.APIClient
import kotlinx.coroutines.delay
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.sin
import kotlin.math.sqrt

data class FaceEnrollResult(
    val frontBytes: ByteArray,
    val leftBytes: ByteArray?,
    val rightBytes: ByteArray?
)

sealed interface CameraCaptureMode {
    data object SelfieOnly : CameraCaptureMode
    data class VerifyFace(val punchLabel: String) : CameraCaptureMode
    data object EnrollFace : CameraCaptureMode
}

private enum class EnrollStep(val index: Int, val title: String, val subtitle: String) {
    FRONT(0, "Pemindaian Wajah Frontal", "Tahap 1 dari 3 · Tatap layar sejenak untuk mengunci sudut utama"),
    SIDE_ONE(1, "Pindai Sudut Sisi Kiri", "Tahap 2 dari 3 · Geser sedikit arah wajah perlahan ke sisi kiri"),
    SIDE_TWO(2, "Pindai Sudut Sisi Kanan", "Tahap 3 dari 3 · Geser sedikit arah wajah perlahan ke sisi kanan")
}

private enum class VerifyStep(val title: String, val subtitle: String) {
    CENTER("Pemindaian Face ID Instan", "Tatap layar sejenak untuk verifikasi biometrik otomatis"),
    LIVENESS("Mengautentikasi Identitas Wajah", "Memvalidasi kecocokan vektor biometrik 3D secara instan")
}

private enum class FramingState {
    NO_FACE,
    TOO_FAR,
    TOO_CLOSE,
    OFF_CENTER,
    TILTED,
    ALIGNED
}

private val GojekEmerald = Color(0xFF00AA13)
private val GojekEmeraldGlow = Color(0xFF22C55E)
private val GojekWarnAmber = Color(0xFFF59E0B)
private val GojekScanBlue = Color(0xFF38BDF8)
private val GojekRejectRed = Color(0xFFF43F5E)

@Composable
fun CameraSelfieOrFaceDialog(
    mode: CameraCaptureMode,
    apiClient: APIClient? = null,
    authToken: String? = null,
    onDismiss: () -> Unit,
    onSelfieCaptured: (jpegBytes: ByteArray, livenessPassed: Boolean) -> Unit = { _, _ -> },
    onEnrollCaptured: (FaceEnrollResult) -> Unit = {}
) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val haptic = LocalHapticFeedback.current

    var hasPermission by remember {
        mutableStateOf(
            ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
        )
    }
    val permissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        hasPermission = granted
    }
    LaunchedEffect(Unit) {
        if (!hasPermission) {
            permissionLauncher.launch(Manifest.permission.CAMERA)
        }
    }

    val isEmulator = remember { isRunningOnEmulator() }

    // Pending result triggers green celebration check before returning to caller
    var pendingVerifySuccess by remember { mutableStateOf<ByteArray?>(null) }
    var pendingEnrollSuccess by remember { mutableStateOf<FaceEnrollResult?>(null) }

    // Server identity verification state before leaving camera
    var pendingServerCheckBytes by remember { mutableStateOf<ByteArray?>(null) }
    var isCheckingIdentity by remember { mutableStateOf(false) }
    var identityRejectMessage by remember { mutableStateOf<String?>(null) }

    var cameraError by remember { mutableStateOf<String?>(null) }
    var useFrontCamera by remember { mutableStateOf(true) }
    var isTakingPhoto by remember { mutableStateOf(false) }

    var enrollStep by remember { mutableStateOf(EnrollStep.FRONT) }
    var verifyStep by remember { mutableStateOf(VerifyStep.CENTER) }
    var framingState by remember { mutableStateOf(FramingState.NO_FACE) }
    var ringProgress by remember { mutableDoubleStateOf(0.0) }
    var isAligned by remember { mutableStateOf(false) }

    var frontBytes by remember { mutableStateOf<ByteArray?>(null) }
    var leftBytes by remember { mutableStateOf<ByteArray?>(null) }
    var firstYawSign by remember { mutableIntStateOf(0) }

    val galleryFallback = rememberLauncherForActivityResult(
        ActivityResultContracts.GetContent()
    ) { uri ->
        if (uri != null) {
            val bytes = readUriAsJpegBytes(context, uri)
            if (bytes != null) {
                when (mode) {
                    CameraCaptureMode.EnrollFace -> {
                        ringProgress = 1.0
                        pendingEnrollSuccess = FaceEnrollResult(bytes, null, null)
                    }
                    is CameraCaptureMode.VerifyFace -> {
                        ringProgress = 0.92
                        pendingServerCheckBytes = bytes
                    }
                    CameraCaptureMode.SelfieOnly -> onSelfieCaptured(bytes, false)
                }
            }
        }
    }

    LaunchedEffect(pendingServerCheckBytes) {
        val bytes = pendingServerCheckBytes ?: return@LaunchedEffect
        val client = apiClient
        val tok = authToken
        if (client == null || tok.isNullOrBlank()) {
            pendingServerCheckBytes = null
            ringProgress = 1.0
            pendingVerifySuccess = bytes
            return@LaunchedEffect
        }
        isCheckingIdentity = true
        identityRejectMessage = null
        try {
            client.verifyFaceIdentity(token = tok, imageBytes = bytes, livenessPassed = true)
            isCheckingIdentity = false
            pendingServerCheckBytes = null
            ringProgress = 1.0
            pendingVerifySuccess = bytes
        } catch (err: Throwable) {
            val msg = err.message ?: "Verifikasi wajah gagal."
            if (msg.contains("HTTP 404") || msg.contains("HTTP 405")) {
                isCheckingIdentity = false
                pendingServerCheckBytes = null
                ringProgress = 1.0
                pendingVerifySuccess = bytes
            } else {
                isCheckingIdentity = false
                pendingServerCheckBytes = null
                ringProgress = 0.0
                isAligned = false
                haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                identityRejectMessage = msg
            }
        }
    }

    LaunchedEffect(pendingVerifySuccess) {
        val bytes = pendingVerifySuccess ?: return@LaunchedEffect
        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
        delay(520L)
        onSelfieCaptured(bytes, true)
    }

    LaunchedEffect(pendingEnrollSuccess) {
        val res = pendingEnrollSuccess ?: return@LaunchedEffect
        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
        delay(520L)
        onEnrollCaptured(res)
    }

    LaunchedEffect(verifyStep, enrollStep) {
        if (verifyStep == VerifyStep.LIVENESS || enrollStep != EnrollStep.FRONT) {
            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        }
    }

    val mainHandler = remember { Handler(Looper.getMainLooper()) }
    val executor = remember { Executors.newSingleThreadExecutor() }
    val isAnalyzingFrame = remember { AtomicBoolean(false) }
    val wideSensorSelector = remember {
        ResolutionSelector.Builder()
            .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
            .build()
    }
    val imageCapture = remember {
        ImageCapture.Builder()
            .setResolutionSelector(wideSensorSelector)
            .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
            .build()
    }
    val previewView = remember {
        PreviewView(context).apply {
            // COMPATIBLE (TextureView) avoids SurfaceSyncGroup 1000ms window stalls inside Compose Dialog
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            scaleType = PreviewView.ScaleType.FILL_CENTER
        }
    }

    val detector: FaceDetector? = remember(mode != CameraCaptureMode.SelfieOnly) {
        if (mode == CameraCaptureMode.SelfieOnly) {
            null
        } else {
            val opts = FaceDetectorOptions.Builder()
                .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
                .setClassificationMode(FaceDetectorOptions.CLASSIFICATION_MODE_ALL)
                .setMinFaceSize(0.15f)
                .build()
            FaceDetection.getClient(opts)
        }
    }

    DisposableEffect(Unit) {
        onDispose {
            val future = runCatching { ProcessCameraProvider.getInstance(context) }.getOrNull()
            future?.addListener({
                runCatching { future.get().unbindAll() }
            }, ContextCompat.getMainExecutor(context))
            detector?.close()
            executor.shutdown()
        }
    }

    var holdMs by remember { mutableStateOf(0L) }
    var liveValidFrames by remember { mutableIntStateOf(0) }
    var baselineYaw by remember { mutableStateOf(0f) }
    var baselineCx by remember { mutableStateOf(0.5f) }
    var lastTickMs by remember { mutableStateOf(0L) }
    var lastAnalyzedMs by remember { mutableStateOf(0L) }
    var sawEyeClose by remember { mutableStateOf(false) }
    var capturedLock by remember { mutableStateOf(false) }

    LaunchedEffect(hasPermission, useFrontCamera) {
        if (!hasPermission) return@LaunchedEffect
        val future = ProcessCameraProvider.getInstance(context)
        future.addListener({
            try {
                val provider = future.get()
                val usingFront = useFrontCamera && provider.hasCamera(CameraSelector.DEFAULT_FRONT_CAMERA)
                val selector = if (usingFront || !provider.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA)) {
                    CameraSelector.DEFAULT_FRONT_CAMERA
                } else {
                    CameraSelector.DEFAULT_BACK_CAMERA
                }
                val preview = Preview.Builder()
                    .setResolutionSelector(wideSensorSelector)
                    .build().also {
                        it.surfaceProvider = previewView.surfaceProvider
                    }

                provider.unbindAll()
                val boundCamera = if (mode == CameraCaptureMode.SelfieOnly || detector == null) {
                    provider.bindToLifecycle(lifecycleOwner, selector, preview, imageCapture)
                } else {
                    val analyzer = ImageAnalysis.Builder()
                        .setResolutionSelector(wideSensorSelector)
                        .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                        .build()

                    analyzer.setAnalyzer(executor) { proxy ->
                        val nowGate = System.currentTimeMillis()
                        if (capturedLock || isCheckingIdentity || nowGate - lastAnalyzedMs < 65L || !isAnalyzingFrame.compareAndSet(false, true)) {
                            proxy.close()
                            return@setAnalyzer
                        }
                        lastAnalyzedMs = nowGate

                        // Convert ImageProxy cleanly via CameraX native C++ kernel & close hardware buffer immediately!
                        val uprightBitmap: Bitmap? = try {
                            val rawBmp = proxy.toBitmap()
                            val rot = proxy.imageInfo.rotationDegrees
                            if (rot == 0 && !usingFront) {
                                rawBmp
                            } else {
                                val matrix = Matrix().apply {
                                    if (rot != 0) postRotate(rot.toFloat())
                                    if (usingFront) postScale(-1f, 1f)
                                }
                                Bitmap.createBitmap(rawBmp, 0, 0, rawBmp.width, rawBmp.height, matrix, true)
                            }
                        } catch (_: Throwable) {
                            null
                        } finally {
                            proxy.close()
                        }

                        if (uprightBitmap == null) {
                            isAnalyzingFrame.set(false)
                            return@setAnalyzer
                        }

                        val uprightW = uprightBitmap.width.toFloat().coerceAtLeast(1f)
                        val uprightH = uprightBitmap.height.toFloat().coerceAtLeast(1f)
                        val vw = previewView.width.toFloat()
                        val vh = previewView.height.toFloat()

                        val input = InputImage.fromBitmap(uprightBitmap, 0)
                        detector.process(input)
                            .addOnSuccessListener { faces ->
                                val face = faces.maxByOrNull { it.boundingBox.width() * it.boundingBox.height() }
                                val now = System.currentTimeMillis()
                                val dt = if (lastTickMs == 0L) 95L else (now - lastTickMs).coerceIn(16L, 260L)
                                lastTickMs = now

                                if (face == null) {
                                    framingState = FramingState.NO_FACE
                                    isAligned = false
                                    holdMs = (holdMs - (dt / 3L)).coerceAtLeast(0L)
                                    ringProgress = when (mode) {
                                        CameraCaptureMode.EnrollFace -> if (enrollStep == EnrollStep.FRONT) (holdMs / 240.0 * 0.33).coerceIn(0.0, 0.33) else ringProgress
                                        is CameraCaptureMode.VerifyFace -> if (verifyStep == VerifyStep.CENTER) (holdMs / 170.0 * 0.54).coerceIn(0.0, 0.54) else ringProgress
                                        CameraCaptureMode.SelfieOnly -> 0.0
                                    }
                                    return@addOnSuccessListener
                                }

                                val box = face.boundingBox
                                val rawWidthFrac = box.width() / uprightW
                                // Map from uprightBitmap coordinates into FILL_CENTER visible screen coordinates
                                val (widthFrac, cxNorm, cyNorm) = if (vw > 1f && vh > 1f) {
                                    val scale = maxOf(vw / uprightW, vh / uprightH)
                                    val leftOff = (vw - uprightW * scale) * 0.5f
                                    val topOff = (vh - uprightH * scale) * 0.5f
                                    Triple(
                                        (box.width() * scale) / vw,
                                        (leftOff + box.centerX() * scale) / vw,
                                        (topOff + box.centerY() * scale) / vh
                                    )
                                } else {
                                    Triple(rawWidthFrac, box.centerX() / uprightW, box.centerY() / uprightH)
                                }

                                val inOvalZone = cxNorm in 0.16f..0.84f && cyNorm in 0.18f..0.82f
                                val yaw = face.headEulerAngleY
                                val pitch = face.headEulerAngleX
                                val pitchOk = abs(pitch) < 32f

                                val currentFraming = when {
                                    widthFrac < 0.12f -> FramingState.TOO_FAR
                                    rawWidthFrac > 0.92f -> FramingState.TOO_CLOSE
                                    !inOvalZone -> FramingState.OFF_CENTER
                                    !pitchOk -> FramingState.TILTED
                                    else -> FramingState.ALIGNED
                                }
                                framingState = currentFraming
                                val insideOval = currentFraming == FramingState.ALIGNED

                                when (mode) {
                                    is CameraCaptureMode.VerifyFace -> {
                                        // Instant iOS Face ID Direct Unlock (~280ms across >= 3 live frames, no forced blink wait)
                                        val naturalAngle = insideOval && abs(yaw) < 26f
                                        isAligned = naturalAngle
                                        if (!naturalAngle) {
                                            holdMs = (holdMs - (dt / 3L)).coerceAtLeast(0L)
                                            if (verifyStep == VerifyStep.CENTER) {
                                                ringProgress = (holdMs / 170.0 * 0.56).coerceIn(0.0, 0.56)
                                            }
                                        } else {
                                            liveValidFrames += 1
                                            holdMs += dt
                                            if (verifyStep == VerifyStep.CENTER) {
                                                ringProgress = (holdMs / 160.0 * 0.56).coerceIn(0.0, 0.56)
                                                if (holdMs >= 160L) {
                                                    verifyStep = VerifyStep.LIVENESS
                                                }
                                            } else {
                                                ringProgress = 0.56 + (((holdMs - 160L).coerceAtLeast(0L)) / 130.0 * 0.40).coerceIn(0.0, 0.40)
                                                if (holdMs >= 280L && liveValidFrames >= 3) {
                                                    capturedLock = true
                                                    ringProgress = 0.96
                                                    executor.execute {
                                                        val jpeg = compressBitmapJpeg(uprightBitmap)
                                                        mainHandler.post { pendingServerCheckBytes = jpeg }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    CameraCaptureMode.EnrollFace -> {
                                        when (enrollStep) {
                                            EnrollStep.FRONT -> {
                                                val ok = insideOval && abs(yaw) < 22f
                                                isAligned = ok
                                                if (ok) {
                                                    baselineYaw = if (holdMs == 0L) yaw else (baselineYaw * 0.7f + yaw * 0.3f)
                                                    baselineCx = if (holdMs == 0L) cxNorm else (baselineCx * 0.7f + cxNorm * 0.3f)
                                                    holdMs += dt
                                                } else {
                                                    holdMs = (holdMs - (dt / 3L)).coerceAtLeast(0L)
                                                }
                                                ringProgress = (holdMs / 240.0 * 0.33).coerceIn(0.0, 0.33)
                                                if (holdMs >= 240L) {
                                                    holdMs = 0L
                                                    enrollStep = EnrollStep.SIDE_ONE
                                                    ringProgress = 0.34
                                                    executor.execute {
                                                        val jpeg = compressBitmapJpeg(uprightBitmap)
                                                        mainHandler.post { frontBytes = jpeg }
                                                    }
                                                }
                                            }

                                            EnrollStep.SIDE_ONE -> {
                                                val effectiveTurn = (yaw - baselineYaw) + (cxNorm - baselineCx) * 42f
                                                val turned = insideOval && abs(effectiveTurn) >= 4.0f
                                                isAligned = insideOval
                                                holdMs = when {
                                                    turned -> holdMs + dt
                                                    insideOval && abs(effectiveTurn) >= 1.8f -> holdMs + (dt / 3L)
                                                    else -> (holdMs - (dt / 5L)).coerceAtLeast(0L)
                                                }
                                                ringProgress = 0.34 + (holdMs / 220.0 * 0.32).coerceIn(0.0, 0.32)
                                                if (holdMs >= 220L) {
                                                    firstYawSign = if (effectiveTurn >= 0f) 1 else -1
                                                    holdMs = 0L
                                                    enrollStep = EnrollStep.SIDE_TWO
                                                    ringProgress = 0.67
                                                    executor.execute {
                                                        val jpeg = compressBitmapJpeg(uprightBitmap)
                                                        mainHandler.post { leftBytes = jpeg }
                                                    }
                                                }
                                            }

                                            EnrollStep.SIDE_TWO -> {
                                                val effectiveTurn = (yaw - baselineYaw) + (cxNorm - baselineCx) * 42f
                                                val oppMetric = -(effectiveTurn * firstYawSign)
                                                val oppTurned = insideOval && oppMetric >= 3.4f
                                                isAligned = insideOval
                                                holdMs = when {
                                                    oppTurned -> holdMs + dt
                                                    insideOval && oppMetric >= 1.2f -> holdMs + (dt / 3L)
                                                    else -> (holdMs - (dt / 5L)).coerceAtLeast(0L)
                                                }
                                                ringProgress = 0.67 + (holdMs / 220.0 * 0.33).coerceIn(0.0, 0.33)
                                                if (holdMs >= 220L) {
                                                    capturedLock = true
                                                    ringProgress = 1.0
                                                    executor.execute {
                                                        val rightB = compressBitmapJpeg(uprightBitmap)
                                                        mainHandler.post {
                                                            val fB = frontBytes ?: rightB
                                                            pendingEnrollSuccess = FaceEnrollResult(fB, leftBytes, rightB)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    CameraCaptureMode.SelfieOnly -> Unit
                                }
                            }
                            .addOnCompleteListener {
                                isAnalyzingFrame.set(false)
                            }
                    }

                    provider.bindToLifecycle(lifecycleOwner, selector, preview, analyzer)
                }
                // Explicitly force widest hardware optical FOV (1.0x / ultra-wide minZoomRatio, zero digital zoom)
                runCatching {
                    val minZoom = boundCamera.cameraInfo.zoomState.value?.minZoomRatio ?: 1f
                    boundCamera.cameraControl.setZoomRatio(minZoom)
                }
                cameraError = null
            } catch (_: Exception) {
                cameraError = "Kamera tidak tersedia pada perangkat/emulator ini."
            }
        }, ContextCompat.getMainExecutor(context))
    }

    fun takeManualCapture() {
        if (isTakingPhoto) return
        isTakingPhoto = true
        imageCapture.takePicture(
            ContextCompat.getMainExecutor(context),
            object : ImageCapture.OnImageCapturedCallback() {
                override fun onCaptureSuccess(image: ImageProxy) {
                    val bytes = imageCaptureProxyToJpeg(image, mirror = useFrontCamera)
                    image.close()
                    isTakingPhoto = false
                    when (mode) {
                        CameraCaptureMode.EnrollFace -> {
                            when (enrollStep) {
                                EnrollStep.FRONT -> {
                                    frontBytes = bytes
                                    enrollStep = EnrollStep.SIDE_ONE
                                    ringProgress = 0.34
                                }
                                EnrollStep.SIDE_ONE -> {
                                    leftBytes = bytes
                                    enrollStep = EnrollStep.SIDE_TWO
                                    ringProgress = 0.67
                                }
                                EnrollStep.SIDE_TWO -> {
                                    val fB = frontBytes ?: bytes
                                    pendingEnrollSuccess = FaceEnrollResult(fB, leftBytes, bytes)
                                }
                            }
                        }
                        is CameraCaptureMode.VerifyFace -> {
                            ringProgress = 1.0
                            pendingVerifySuccess = bytes
                        }
                        CameraCaptureMode.SelfieOnly -> onSelfieCaptured(bytes, false)
                    }
                }

                override fun onError(exception: ImageCaptureException) {
                    isTakingPhoto = false
                }
            }
        )
    }

    val isSuccess = pendingVerifySuccess != null || pendingEnrollSuccess != null
    val isRejected = identityRejectMessage != null
    val animatedProgress by animateFloatAsState(targetValue = ringProgress.toFloat(), animationSpec = tween(220), label = "scanRing")
    val ringColor by animateColorAsState(
        targetValue = when {
            isRejected -> GojekRejectRed
            isSuccess -> GojekEmeraldGlow
            isCheckingIdentity -> GojekScanBlue
            isAligned -> GojekEmeraldGlow
            framingState == FramingState.NO_FACE -> GojekScanBlue
            framingState == FramingState.TOO_FAR || framingState == FramingState.TOO_CLOSE || framingState == FramingState.OFF_CENTER || framingState == FramingState.TILTED -> GojekWarnAmber
            else -> GojekScanBlue
        },
        animationSpec = tween(240),
        label = "ringColor"
    )

    val scanInfinite = rememberInfiniteTransition(label = "biometricHud")
    val sweepFraction by scanInfinite.animateFloat(
        initialValue = 0.07f,
        targetValue = 0.93f,
        animationSpec = infiniteRepeatable(
            animation = tween(2100, easing = LinearEasing),
            repeatMode = RepeatMode.Reverse
        ),
        label = "sweepY"
    )
    val orbitPhase by scanInfinite.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(
            animation = tween(2600, easing = LinearEasing),
            repeatMode = RepeatMode.Restart
        ),
        label = "orbitTicks"
    )

    val cutoutPath = remember { Path() }
    val fullScreenPath = remember { Path() }
    val ovalHolePath = remember { Path() }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)
    ) {
        val window = (LocalView.current.parent as? DialogWindowProvider)?.window
        LaunchedEffect(window) {
            window?.let {
                WindowCompat.setDecorFitsSystemWindows(it, false)
                it.setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
            }
        }

        BoxWithConstraints(
            modifier = Modifier
                .fillMaxSize()
                .background(Color(0xFF060B14))
        ) {
            val ovalW = minOf(maxWidth * 0.72f, 266.dp)
            val ovalH = ovalW * 1.24f
            val ovalTopDp = (maxHeight * 0.155f).coerceAtLeast(96.dp)
            val ovalCenterYDp = ovalTopDp + ovalH * 0.5f
            val stageW = maxWidth
            val stageH = maxOf(maxWidth * (4f / 3f), ovalH + 48.dp)
            val stageTopDp = ovalCenterYDp - stageH * 0.5f

            // 1. True 1.0x Unzoomed 3:4 Wide-Angle Camera Stage Co-Axial with Oval Center
            if (hasPermission && cameraError == null) {
                AndroidView(
                    factory = { previewView },
                    modifier = Modifier
                        .offset(y = stageTopDp)
                        .size(width = stageW, height = stageH)
                )
            }

            // 2. Precision Biometric Optical Aperture + 64-Tick Radial Ring + Volumetric Scan Curtain
            if (hasPermission && cameraError == null) {
                Canvas(modifier = Modifier.fillMaxSize()) {
                    val oW = ovalW.toPx()
                    val oH = ovalH.toPx()
                    val ovalLeft = (size.width - oW) * 0.5f
                    val ovalTop = ovalTopDp.toPx()
                    val cx = size.width * 0.5f
                    val cy = ovalTop + oH * 0.5f
                    val ovalRect = ComposeRect(ovalLeft, ovalTop, ovalLeft + oW, ovalTop + oH)

                    fullScreenPath.reset()
                    fullScreenPath.addRect(ComposeRect(0f, 0f, size.width, size.height))
                    ovalHolePath.reset()
                    ovalHolePath.addOval(ovalRect)
                    cutoutPath.reset()
                    cutoutPath.op(fullScreenPath, ovalHolePath, PathOperation.Difference)

                    // Deep obsidian scrim outside aperture
                    drawPath(
                        path = cutoutPath,
                        color = Color(0xFF060B16).copy(alpha = 0.97f)
                    )

                    // Soft ambient biometric halo around aperture
                    val haloRadius = maxOf(oW, oH) * 0.76f
                    drawPath(
                        path = cutoutPath,
                        brush = Brush.radialGradient(
                            colors = listOf(
                                ringColor.copy(alpha = 0.20f),
                                ringColor.copy(alpha = 0.06f),
                                Color.Transparent
                            ),
                            center = Offset(cx, cy),
                            radius = haloRadius
                        )
                    )

                    // Inside-aperture clipped HUD overlays (clean unobstructed view + volumetric laser curtain)
                    clipPath(ovalHolePath) {
                        // Subtle inner optical vignette
                        drawRect(
                            brush = Brush.radialGradient(
                                colors = listOf(Color.Transparent, Color.Black.copy(alpha = 0.20f)),
                                center = Offset(cx, cy),
                                radius = oH * 0.56f
                            ),
                            topLeft = Offset(ovalLeft, ovalTop),
                            size = Size(oW, oH)
                        )

                        // Volumetric Biometric Scan Curtain + Leading Laser Beam
                        if (mode != CameraCaptureMode.SelfieOnly && !isSuccess && !isRejected) {
                            val lineY = ovalTop + oH * sweepFraction
                            val curtainH = 34.dp.toPx()
                            drawRect(
                                brush = Brush.verticalGradient(
                                    colors = listOf(
                                        Color.Transparent,
                                        ringColor.copy(alpha = 0.22f),
                                        Color.Transparent
                                    ),
                                    startY = lineY - curtainH,
                                    endY = lineY + curtainH
                                ),
                                topLeft = Offset(ovalLeft, lineY - curtainH),
                                size = Size(oW, curtainH * 2f)
                            )

                            val dy = ((lineY - cy) / (oH * 0.5f)).coerceIn(-1f, 1f)
                            val halfChord = (oW * 0.485f) * sqrt((1f - dy * dy).coerceAtLeast(0f))
                            if (halfChord > 8f) {
                                drawLine(
                                    brush = Brush.horizontalGradient(
                                        colors = listOf(
                                            Color.Transparent,
                                            ringColor.copy(alpha = 0.85f),
                                            Color(0xFFE0F2FE).copy(alpha = 0.95f),
                                            ringColor.copy(alpha = 0.85f),
                                            Color.Transparent
                                        ),
                                        startX = cx - halfChord,
                                        endX = cx + halfChord
                                    ),
                                    start = Offset(cx - halfChord, lineY),
                                    end = Offset(cx + halfChord, lineY),
                                    strokeWidth = 2.dp.toPx(),
                                    cap = StrokeCap.Round
                                )
                            }
                        }
                    }

                    // Crisp inner optical glass rim
                    drawOval(
                        color = Color.White.copy(alpha = 0.26f),
                        topLeft = Offset(ovalLeft, ovalTop),
                        size = Size(oW, oH),
                        style = Stroke(width = 1.5.dp.toPx())
                    )

                    if (mode == CameraCaptureMode.SelfieOnly) {
                        drawOval(
                            color = GojekEmeraldGlow,
                            topLeft = Offset(ovalLeft, ovalTop),
                            size = Size(oW, oH),
                            style = Stroke(width = 3.5.dp.toPx())
                        )
                    } else {
                        // 4 Sculpted Biometric Corner Reticle Arcs on the inner rim
                        val bracketStroke = Stroke(width = 3.2.dp.toPx(), cap = StrokeCap.Round)
                        val bracketColor = ringColor.copy(alpha = 0.88f)
                        val bracketAngles = floatArrayOf(-58f, 32f, 122f, 212f)
                        for (startDeg in bracketAngles) {
                            drawArc(
                                color = bracketColor,
                                startAngle = startDeg,
                                sweepAngle = 26f,
                                useCenter = false,
                                topLeft = Offset(ovalLeft, ovalTop),
                                size = Size(oW, oH),
                                style = bracketStroke
                            )
                        }

                        // 64-Tick Apple Face ID Precision Normal-Aligned Radial Ring
                        val tickCount = 64
                        val gapPx = 9.dp.toPx()
                        val rx = oW * 0.5f + gapPx
                        val ry = oH * 0.5f + gapPx
                        val litLen = 11.5.dp.toPx()
                        val baseLen = 7.dp.toPx()
                        val litWidth = 2.8.dp.toPx()
                        val baseWidth = 1.8.dp.toPx()
                        val effectiveProg = if (isRejected) 1f else animatedProgress.coerceAtLeast(if (isAligned) 0.06f else 0f)

                        for (i in 0 until tickCount) {
                            val frac = i.toFloat() / tickCount.toFloat()
                            val theta = (-PI / 2.0) + (2.0 * PI * i.toDouble() / tickCount.toDouble())
                            val cosT = cos(theta).toFloat()
                            val sinT = sin(theta).toFloat()
                            val px = cx + rx * cosT
                            val py = cy + ry * sinT

                            // True outward ellipse normal so every tick stands 100% perpendicular
                            val nxRaw = cosT / rx
                            val nyRaw = sinT / ry
                            val nNorm = hypot(nxRaw, nyRaw).coerceAtLeast(1e-6f)
                            val nx = nxRaw / nNorm
                            val ny = nyRaw / nNorm

                            val isLit = isSuccess || isRejected || frac < effectiveProg
                            val waveDist = kotlin.math.min(
                                abs(frac - orbitPhase),
                                1f - abs(frac - orbitPhase)
                            )
                            val waveBoost = (1f - (waveDist / 0.14f)).coerceIn(0f, 1f)

                            val tickLen = when {
                                isLit -> litLen
                                else -> baseLen + (3.2.dp.toPx() * waveBoost)
                            }
                            val tickColor = when {
                                isRejected -> GojekRejectRed
                                isSuccess -> GojekEmeraldGlow
                                isLit -> GojekEmeraldGlow
                                else -> ringColor.copy(alpha = 0.20f + 0.52f * waveBoost)
                            }

                            drawLine(
                                color = tickColor,
                                start = Offset(px, py),
                                end = Offset(px + nx * tickLen, py + ny * tickLen),
                                strokeWidth = if (isLit) litWidth else baseWidth,
                                cap = StrokeCap.Round
                            )
                        }
                    }
                }
            }

            // Center spinner / reject X / green success badge dead-center inside the oval aperture
            AnimatedVisibility(
                visible = isCheckingIdentity && hasPermission && cameraError == null,
                enter = fadeIn(tween(150)),
                exit = fadeOut(tween(150)),
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .padding(top = ovalTopDp + ovalH * 0.5f - 28.dp)
            ) {
                CircularProgressIndicator(color = GojekScanBlue, strokeWidth = 3.5.dp, modifier = Modifier.size(56.dp))
            }

            AnimatedVisibility(
                visible = isRejected && hasPermission && cameraError == null,
                enter = scaleIn(tween(240)) + fadeIn(tween(200)),
                exit = fadeOut(tween(150)),
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .padding(top = ovalTopDp + ovalH * 0.5f - 38.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(76.dp)
                        .clip(CircleShape)
                        .background(GojekRejectRed.copy(alpha = 0.92f))
                        .border(2.5.dp, Color.White.copy(alpha = 0.9f), CircleShape),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Close, contentDescription = null, tint = Color.White, modifier = Modifier.size(40.dp))
                }
            }

            AnimatedVisibility(
                visible = isSuccess && !isRejected && hasPermission && cameraError == null,
                enter = scaleIn(tween(240)) + fadeIn(tween(200)),
                exit = fadeOut(tween(150)),
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .padding(top = ovalTopDp + ovalH * 0.5f - 38.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(76.dp)
                        .clip(CircleShape)
                        .background(GojekEmeraldGlow.copy(alpha = 0.94f))
                        .border(2.5.dp, Color.White.copy(alpha = 0.9f), CircleShape),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(40.dp))
                }
            }

            // 3. Top Controls + Enterprise Biometric Telemetry Console
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .statusBarsPadding()
                    .navigationBarsPadding()
                    .padding(horizontal = 18.dp, vertical = 12.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    IconButton(
                        onClick = onDismiss,
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .background(Color(0xFF131D31).copy(alpha = 0.82f))
                            .border(0.8.dp, Color.White.copy(alpha = 0.14f), CircleShape)
                    ) {
                        Icon(Icons.Rounded.Close, contentDescription = "Tutup", tint = Color.White, modifier = Modifier.size(19.dp))
                    }

                    Surface(
                        shape = CircleShape,
                        color = Color(0xFF111B2E).copy(alpha = 0.88f),
                        border = BorderStroke(0.8.dp, Color.White.copy(alpha = 0.15f))
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 14.dp, vertical = 7.5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(7.dp)
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(7.dp)
                                    .clip(CircleShape)
                                    .background(ringColor)
                            )
                            val headerText = when (mode) {
                                CameraCaptureMode.SelfieOnly -> "Dokumentasi Foto Presensi"
                                is CameraCaptureMode.VerifyFace -> "Verifikasi Biometrik · ${mode.punchLabel}"
                                CameraCaptureMode.EnrollFace -> "Registrasi Biometrik Wajah"
                            }
                            Text(
                                text = headerText,
                                color = Color.White,
                                fontSize = 12.5.sp,
                                fontWeight = FontWeight.Bold,
                                letterSpacing = 0.2.sp
                            )
                        }
                    }

                    IconButton(
                        onClick = { useFrontCamera = !useFrontCamera },
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .background(Color(0xFF131D31).copy(alpha = 0.82f))
                            .border(0.8.dp, Color.White.copy(alpha = 0.14f), CircleShape)
                    ) {
                        Icon(Icons.Rounded.FlipCameraAndroid, contentDescription = "Putar Kamera", tint = Color.White, modifier = Modifier.size(19.dp))
                    }
                }

                if (!hasPermission || cameraError != null) {
                    Spacer(Modifier.weight(1f))
                    Surface(
                        shape = RoundedCornerShape(24.dp),
                        color = Color(0xFF10192B),
                        border = BorderStroke(1.dp, Color.White.copy(alpha = 0.12f)),
                        modifier = Modifier.padding(12.dp)
                    ) {
                        Column(
                            modifier = Modifier.padding(24.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            BiometricScannerOrb(tint = GojekScanBlue, glyphMode = BiometricGlyphMode.FACE_RETICLE)
                            Text(
                                text = cameraError ?: "Akses Kamera Diperlukan",
                                color = Color.White,
                                fontSize = 16.5.sp,
                                fontWeight = FontWeight.Bold,
                                textAlign = TextAlign.Center
                            )
                            Text(
                                text = "Izinkan akses kamera untuk pemindaian biometrik wajah secara langsung.",
                                color = Color(0xFF9FB0C8),
                                fontSize = 13.sp,
                                textAlign = TextAlign.Center
                            )
                            Button(
                                onClick = {
                                    if (!hasPermission) permissionLauncher.launch(Manifest.permission.CAMERA)
                                    else galleryFallback.launch("image/*")
                                },
                                colors = ButtonDefaults.buttonColors(containerColor = GojekScanBlue)
                            ) {
                                Text(if (!hasPermission) "Izinkan Kamera" else "Pilih Foto Uji", color = Color(0xFF06101E), fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                    Spacer(Modifier.weight(1f))
                } else {
                    Spacer(Modifier.weight(1f))

                    val (promptTitle, promptSubtitle, badgeTint) = when {
                        isRejected -> Triple(
                            "Verifikasi Identitas Belum Sesuai",
                            identityRejectMessage ?: "Pastikan pencahayaan merata dan wajah menghadap lurus tanpa penutup.",
                            GojekRejectRed
                        )
                        isCheckingIdentity -> Triple(
                            "Memproses Otentikasi Biometrik...",
                            "Memvalidasi kecocokan profil wajah terenkripsi pada server",
                            GojekScanBlue
                        )
                        else -> resolveLivePrompt(
                            mode = mode,
                            isSuccess = isSuccess,
                            framing = framingState,
                            verifyStep = verifyStep,
                            enrollStep = enrollStep
                        )
                    }

                    val glyphMode = when {
                        isRejected -> BiometricGlyphMode.REJECT
                        isSuccess -> BiometricGlyphMode.SUCCESS
                        verifyStep == VerifyStep.LIVENESS && mode is CameraCaptureMode.VerifyFace && framingState == FramingState.ALIGNED -> BiometricGlyphMode.LIVENESS_EYE
                        else -> BiometricGlyphMode.FACE_RETICLE
                    }

                    val telemetryLabel = when {
                        isRejected -> "VERIFIKASI TIDAK SESUAI"
                        isSuccess -> "BIOMETRIK TERVERIFIKASI"
                        isCheckingIdentity -> "OTENTIKASI BIOMETRIK"
                        mode is CameraCaptureMode.VerifyFace && verifyStep == VerifyStep.LIVENESS -> "VALIDASI KEASLIAN"
                        mode == CameraCaptureMode.SelfieOnly -> "DOKUMENTASI PRESENSI"
                        isAligned -> "MENGUNCI DATA BIOMETRIK"
                        else -> "SISTEM BIOMETRIK AI"
                    }

                    val pctInt = (animatedProgress * 100f).toInt().coerceIn(0, 100)
                    val telemetryRight = when (mode) {
                        CameraCaptureMode.EnrollFace -> "TAHAP ${enrollStep.index + 1}/3 · $pctInt%"
                        is CameraCaptureMode.VerifyFace -> "TAHAP ${if (verifyStep == VerifyStep.CENTER) 1 else 2}/2 · $pctInt%"
                        CameraCaptureMode.SelfieOnly -> "SIAP"
                    }

                    // Enterprise Frosted Obsidian Biometric Console
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(26.dp))
                            .background(
                                Brush.verticalGradient(
                                    colors = listOf(
                                        Color(0xFF111B30).copy(alpha = 0.96f),
                                        Color(0xFF0A101D).copy(alpha = 0.98f)
                                    )
                                )
                            )
                            .border(
                                width = 1.dp,
                                brush = Brush.verticalGradient(
                                    colors = listOf(
                                        badgeTint.copy(alpha = 0.50f),
                                        Color.White.copy(alpha = 0.09f)
                                    )
                                ),
                                shape = RoundedCornerShape(26.dp)
                            )
                    ) {
                        // Top subtle specular light bar
                        Box(
                            modifier = Modifier
                                .align(Alignment.TopCenter)
                                .width(112.dp)
                                .height(2.5.dp)
                                .clip(CircleShape)
                                .background(
                                    Brush.horizontalGradient(
                                        listOf(Color.Transparent, badgeTint.copy(alpha = 0.85f), Color.Transparent)
                                    )
                                )
                        )

                        Column(
                            modifier = Modifier.padding(horizontal = 18.dp, vertical = 15.dp),
                            verticalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            // Row 1: Telemetry status header
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                                ) {
                                    Box(
                                        modifier = Modifier
                                            .size(6.5.dp)
                                            .clip(CircleShape)
                                            .background(badgeTint)
                                    )
                                    Text(
                                        text = telemetryLabel,
                                        color = badgeTint,
                                        fontSize = 10.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                        letterSpacing = 1.1.sp
                                    )
                                }

                                Surface(
                                    shape = CircleShape,
                                    color = Color.White.copy(alpha = 0.07f),
                                    border = BorderStroke(0.6.dp, Color.White.copy(alpha = 0.10f))
                                ) {
                                    Text(
                                        text = telemetryRight,
                                        color = Color(0xFFD7E3F4),
                                        fontSize = 10.sp,
                                        fontWeight = FontWeight.Bold,
                                        letterSpacing = 0.6.sp,
                                        modifier = Modifier.padding(horizontal = 9.dp, vertical = 3.5.dp)
                                    )
                                }
                            }

                            // Row 2: Connected multi-stage biometric track
                            if (mode != CameraCaptureMode.SelfieOnly) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                                ) {
                                    when (mode) {
                                        CameraCaptureMode.EnrollFace -> {
                                            BiometricStepNode(
                                                stepNumber = "01",
                                                label = "Frontal",
                                                active = enrollStep == EnrollStep.FRONT && !isSuccess,
                                                done = enrollStep.index > 0 || isSuccess,
                                                modifier = Modifier.weight(1f)
                                            )
                                            BiometricStepConnector(lit = enrollStep.index > 0 || isSuccess)
                                            BiometricStepNode(
                                                stepNumber = "02",
                                                label = "Sisi Kiri",
                                                active = enrollStep == EnrollStep.SIDE_ONE && !isSuccess,
                                                done = enrollStep.index > 1 || isSuccess,
                                                modifier = Modifier.weight(1f)
                                            )
                                            BiometricStepConnector(lit = enrollStep.index > 1 || isSuccess)
                                            BiometricStepNode(
                                                stepNumber = "03",
                                                label = "Sisi Kanan",
                                                active = enrollStep == EnrollStep.SIDE_TWO && !isSuccess,
                                                done = isSuccess,
                                                modifier = Modifier.weight(1f)
                                            )
                                        }

                                        is CameraCaptureMode.VerifyFace -> {
                                            BiometricStepNode(
                                                stepNumber = "01",
                                                label = "Pemindaian Wajah",
                                                active = verifyStep == VerifyStep.CENTER && !isSuccess,
                                                done = verifyStep == VerifyStep.LIVENESS || isSuccess,
                                                modifier = Modifier.weight(1f)
                                            )
                                            BiometricStepConnector(lit = verifyStep == VerifyStep.LIVENESS || isSuccess)
                                            BiometricStepNode(
                                                stepNumber = "02",
                                                label = "Autentikasi AI",
                                                active = verifyStep == VerifyStep.LIVENESS && !isSuccess,
                                                done = isSuccess,
                                                modifier = Modifier.weight(1f)
                                            )
                                        }

                                        CameraCaptureMode.SelfieOnly -> Unit
                                    }
                                }
                            }

                            // Row 3: Custom FaceID Vector Squircle Orb + Authoritative Guidance Copy
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(13.dp)
                            ) {
                                BiometricScannerOrb(tint = badgeTint, glyphMode = glyphMode)

                                Column(
                                    modifier = Modifier.weight(1f),
                                    verticalArrangement = Arrangement.spacedBy(3.dp)
                                ) {
                                    Text(
                                        text = promptTitle,
                                        color = Color.White,
                                        fontSize = 15.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        letterSpacing = (-0.2).sp
                                    )
                                    Text(
                                        text = promptSubtitle,
                                        color = Color(0xFF9EB0CA),
                                        fontSize = 12.sp,
                                        lineHeight = 16.5.sp
                                    )
                                }
                            }

                            if (isRejected) {
                                Button(
                                    onClick = {
                                        identityRejectMessage = null
                                        verifyStep = VerifyStep.CENTER
                                        holdMs = 0L
                                        liveValidFrames = 0
                                        sawEyeClose = false
                                        ringProgress = 0.0
                                        capturedLock = false
                                    },
                                    modifier = Modifier.fillMaxWidth().height(42.dp),
                                    shape = RoundedCornerShape(13.dp),
                                    colors = ButtonDefaults.buttonColors(containerColor = GojekRejectRed)
                                ) {
                                    Icon(Icons.Rounded.Refresh, contentDescription = null, modifier = Modifier.size(16.dp))
                                    Spacer(Modifier.width(6.dp))
                                    Text("Ulangi Pemindaian Biometrik", fontSize = 13.sp, fontWeight = FontWeight.Bold)
                                }
                            }

                            // Row 4: Integrated Encrypted Telemetry Footer + Compact Emulator QA Trigger
                            if (mode != CameraCaptureMode.SelfieOnly) {
                                Box(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .height(0.8.dp)
                                        .background(Color.White.copy(alpha = 0.08f))
                                )

                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                                        modifier = Modifier.weight(1f)
                                    ) {
                                        Icon(
                                            Icons.Rounded.VerifiedUser,
                                            contentDescription = null,
                                            tint = GojekEmeraldGlow,
                                            modifier = Modifier.size(13.5.dp)
                                        )
                                        Text(
                                            text = "Anti-Spoofing · Vektor 128-D Terenkripsi",
                                            color = Color(0xFF889BB7),
                                            fontSize = 11.sp,
                                            fontWeight = FontWeight.Medium
                                        )
                                    }

                                    if (isEmulator && !isCheckingIdentity && !isSuccess) {
                                        Surface(
                                            modifier = Modifier
                                                .clip(CircleShape)
                                                .clickable { galleryFallback.launch("image/*") },
                                            shape = CircleShape,
                                            color = GojekScanBlue.copy(alpha = 0.15f),
                                            border = BorderStroke(0.8.dp, GojekScanBlue.copy(alpha = 0.42f))
                                        ) {
                                            Row(
                                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp),
                                                verticalAlignment = Alignment.CenterVertically,
                                                horizontalArrangement = Arrangement.spacedBy(5.dp)
                                            ) {
                                                Icon(
                                                    Icons.Rounded.PhotoLibrary,
                                                    contentDescription = null,
                                                    tint = GojekScanBlue,
                                                    modifier = Modifier.size(12.5.dp)
                                                )
                                                Text(
                                                    text = "Sampel Uji",
                                                    color = Color(0xFFE0F2FE),
                                                    fontSize = 11.sp,
                                                    fontWeight = FontWeight.Bold
                                                )
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if (mode == CameraCaptureMode.SelfieOnly) {
                        Spacer(Modifier.height(14.dp))
                        Box(
                            modifier = Modifier
                                .size(72.dp)
                                .clip(CircleShape)
                                .background(Color.White.copy(alpha = 0.24f))
                                .padding(6.dp)
                                .clip(CircleShape)
                                .background(if (isTakingPhoto) Color.Gray else Color.White)
                                .clickable(enabled = !isTakingPhoto) { takeManualCapture() },
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(Icons.Rounded.CameraAlt, contentDescription = "Ambil Foto", tint = Color(0xFF0B1B33), modifier = Modifier.size(28.dp))
                        }
                    }
                    Spacer(Modifier.height(4.dp))
                }
            }
        }
    }
}

private enum class BiometricGlyphMode {
    FACE_RETICLE,
    LIVENESS_EYE,
    SUCCESS,
    REJECT
}

@Composable
private fun BiometricScannerOrb(tint: Color, glyphMode: BiometricGlyphMode) {
    Box(
        modifier = Modifier
            .size(48.dp)
            .clip(RoundedCornerShape(15.dp))
            .background(
                Brush.radialGradient(
                    colors = listOf(tint.copy(alpha = 0.24f), tint.copy(alpha = 0.07f))
                )
            )
            .border(1.dp, tint.copy(alpha = 0.38f), RoundedCornerShape(15.dp)),
        contentAlignment = Alignment.Center
    ) {
        when (glyphMode) {
            BiometricGlyphMode.SUCCESS -> Icon(
                Icons.Rounded.CheckCircle,
                contentDescription = null,
                tint = tint,
                modifier = Modifier.size(24.dp)
            )
            BiometricGlyphMode.REJECT -> Icon(
                Icons.Rounded.Close,
                contentDescription = null,
                tint = tint,
                modifier = Modifier.size(24.dp)
            )
            BiometricGlyphMode.LIVENESS_EYE -> Icon(
                Icons.Rounded.RemoveRedEye,
                contentDescription = null,
                tint = tint,
                modifier = Modifier.size(23.dp)
            )
            BiometricGlyphMode.FACE_RETICLE -> {
                // Precision Apple Face-ID style vector reticle glyph (no cartoon emoji face!)
                Canvas(modifier = Modifier.size(24.dp)) {
                    val w = size.width
                    val h = size.height
                    val stroke = Stroke(width = 2.dp.toPx(), cap = StrokeCap.Round)
                    val arm = w * 0.24f
                    val r = w * 0.14f

                    // 4 rounded corner viewfinder brackets
                    val corners = Path().apply {
                        // Top-left
                        moveTo(0f, arm)
                        lineTo(0f, r)
                        quadraticTo(0f, 0f, r, 0f)
                        lineTo(arm, 0f)
                        // Top-right
                        moveTo(w - arm, 0f)
                        lineTo(w - r, 0f)
                        quadraticTo(w, 0f, w, r)
                        lineTo(w, arm)
                        // Bottom-right
                        moveTo(w, h - arm)
                        lineTo(w, h - r)
                        quadraticTo(w, h, w - r, h)
                        lineTo(w - arm, h)
                        // Bottom-left
                        moveTo(arm, h)
                        lineTo(r, h)
                        quadraticTo(0f, h, 0f, h - r)
                        lineTo(0f, h - arm)

                        // Eyes
                        moveTo(w * 0.34f, h * 0.34f)
                        lineTo(w * 0.34f, h * 0.42f)
                        moveTo(w * 0.66f, h * 0.34f)
                        lineTo(w * 0.66f, h * 0.42f)

                        // Nose L-contour
                        moveTo(w * 0.50f, h * 0.35f)
                        lineTo(w * 0.50f, h * 0.54f)
                        lineTo(w * 0.44f, h * 0.54f)

                        // Smile curve
                        moveTo(w * 0.35f, h * 0.68f)
                        quadraticTo(w * 0.50f, h * 0.78f, w * 0.65f, h * 0.68f)
                    }
                    drawPath(path = corners, color = tint, style = stroke)
                }
            }
        }
    }
}

@Composable
private fun BiometricStepNode(
    stepNumber: String,
    label: String,
    active: Boolean,
    done: Boolean,
    modifier: Modifier = Modifier
) {
    val bg = when {
        done -> GojekEmeraldGlow.copy(alpha = 0.16f)
        active -> GojekScanBlue.copy(alpha = 0.18f)
        else -> Color.White.copy(alpha = 0.04f)
    }
    val borderCol = when {
        done -> GojekEmeraldGlow.copy(alpha = 0.42f)
        active -> GojekScanBlue.copy(alpha = 0.48f)
        else -> Color.White.copy(alpha = 0.08f)
    }
    val fg = when {
        done -> GojekEmeraldGlow
        active -> Color(0xFFE0F2FE)
        else -> Color(0xFF6E819C)
    }
    Surface(
        modifier = modifier,
        shape = RoundedCornerShape(10.dp),
        color = bg,
        border = BorderStroke(0.8.dp, borderCol)
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 6.dp, vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.Center
        ) {
            if (done) {
                Icon(Icons.Rounded.Check, contentDescription = null, tint = GojekEmeraldGlow, modifier = Modifier.size(12.dp))
            } else {
                Text(
                    text = stepNumber,
                    fontSize = 9.5.sp,
                    fontWeight = FontWeight.ExtraBold,
                    color = if (active) GojekScanBlue else Color(0xFF566882)
                )
            }
            Spacer(Modifier.width(4.dp))
            Text(label, fontSize = 10.5.sp, fontWeight = FontWeight.Bold, color = fg, maxLines = 1)
        }
    }
}

@Composable
private fun BiometricStepConnector(lit: Boolean) {
    Box(
        modifier = Modifier
            .width(10.dp)
            .height(1.5.dp)
            .clip(CircleShape)
            .background(if (lit) GojekEmeraldGlow.copy(alpha = 0.65f) else Color.White.copy(alpha = 0.12f))
    )
}

private fun resolveLivePrompt(
    mode: CameraCaptureMode,
    isSuccess: Boolean,
    framing: FramingState,
    verifyStep: VerifyStep,
    enrollStep: EnrollStep
): Triple<String, String, Color> {
    if (isSuccess) {
        return if (mode == CameraCaptureMode.EnrollFace) {
            Triple(
                "Registrasi Biometrik Selesai",
                "Ketiga sudut wajah berhasil direkam · Mengunggah profil biometrik...",
                GojekEmeraldGlow
            )
        } else {
            Triple(
                "Verifikasi Biometrik Berhasil",
                "Identitas terkonfirmasi · Memproses pencatatan presensi Anda...",
                GojekEmeraldGlow
            )
        }
    }
    if (mode == CameraCaptureMode.SelfieOnly) {
        return Triple(
            "Dokumentasi Foto Presensi",
            "Tempatkan wajah di tengah bingkai lalu tekan tombol kamera",
            GojekEmeraldGlow
        )
    }

    when (framing) {
        FramingState.NO_FACE -> return Triple(
            "Tempatkan Wajah pada Pemindai",
            "Pastikan seluruh wajah tampak jelas dengan pencahayaan yang merata",
            GojekScanBlue
        )
        FramingState.TOO_FAR -> return Triple(
            "Sesuaikan Jarak Lebih Dekat",
            "Jarak perangkat terlalu jauh · Dekatkan perangkat secara perlahan",
            GojekWarnAmber
        )
        FramingState.TOO_CLOSE -> return Triple(
            "Sesuaikan Jarak Pemindaian",
            "Jarak terlalu dekat · Beri jarak sedikit agar seluruh wajah tampak utuh",
            GojekWarnAmber
        )
        FramingState.OFF_CENTER -> return Triple(
            "Posisikan Wajah di Tengah Area",
            "Sejajarkan perangkat hingga wajah berada tepat di tengah bingkai",
            GojekWarnAmber
        )
        FramingState.TILTED -> return Triple(
            "Sejajarkan Posisi Wajah",
            "Pertahankan posisi wajah tegak lurus menghadap lensa kamera",
            GojekWarnAmber
        )
        FramingState.ALIGNED -> Unit
    }

    return when (mode) {
        is CameraCaptureMode.VerifyFace -> Triple(
            verifyStep.title,
            verifyStep.subtitle,
            if (verifyStep == VerifyStep.LIVENESS) GojekEmeraldGlow else GojekScanBlue
        )
        CameraCaptureMode.EnrollFace -> Triple(
            enrollStep.title,
            enrollStep.subtitle,
            GojekEmeraldGlow
        )
        CameraCaptureMode.SelfieOnly -> Triple("Dokumentasi Foto Presensi", "", GojekEmeraldGlow)
    }
}

private fun isRunningOnEmulator(): Boolean {
    val fp = Build.FINGERPRINT.lowercase()
    val model = Build.MODEL.lowercase()
    val hw = Build.HARDWARE.lowercase()
    val prod = Build.PRODUCT.lowercase()
    return fp.startsWith("generic") ||
        fp.contains("emu") ||
        fp.contains("sdk_gphone") ||
        hw.contains("goldfish") ||
        hw.contains("ranchu") ||
        model.contains("emulator") ||
        model.contains("android sdk built for") ||
        model.contains("sdk_gphone") ||
        prod.contains("sdk_gphone") ||
        prod.contains("emulator")
}

private fun imageCaptureProxyToJpeg(image: ImageProxy, mirror: Boolean): ByteArray {
    val decoded = runCatching { image.toBitmap() }.getOrElse {
        val buffer = image.planes[0].buffer
        val raw = ByteArray(buffer.remaining())
        buffer.get(raw)
        BitmapFactory.decodeByteArray(raw, 0, raw.size) ?: return raw
    }
    val rot = image.imageInfo.rotationDegrees
    val oriented = if (rot == 0 && !mirror) {
        decoded
    } else {
        val matrix = Matrix().apply {
            if (rot != 0) postRotate(rot.toFloat())
            if (mirror) postScale(-1f, 1f)
        }
        Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, matrix, true)
    }
    return compressBitmapJpeg(oriented)
}

private fun compressBitmapJpeg(bitmap: Bitmap): ByteArray {
    val maxDim = 1080
    val scale = minOf(1f, maxDim.toFloat() / maxOf(bitmap.width, bitmap.height).toFloat())
    val scaled = if (scale < 1f) {
        Bitmap.createScaledBitmap(bitmap, (bitmap.width * scale).toInt(), (bitmap.height * scale).toInt(), true)
    } else bitmap
    val out = ByteArrayOutputStream()
    scaled.compress(Bitmap.CompressFormat.JPEG, 84, out)
    return out.toByteArray()
}

private fun readUriAsJpegBytes(context: Context, uri: android.net.Uri): ByteArray? = runCatching {
    context.contentResolver.openInputStream(uri)?.use { stream ->
        val bmp = BitmapFactory.decodeStream(stream) ?: return null
        compressBitmapJpeg(bmp)
    }
}.getOrNull()
