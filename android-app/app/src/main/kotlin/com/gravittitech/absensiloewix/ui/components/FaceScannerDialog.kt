package com.gravittitech.absensiloewix.ui.components

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageFormat
import android.graphics.Matrix
import android.graphics.Rect
import android.graphics.YuvImage
import android.view.ViewGroup
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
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
import androidx.compose.material.icons.rounded.Face
import androidx.compose.material.icons.rounded.FlipCameraAndroid
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.RemoveRedEye
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.WbSunny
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
import com.google.mlkit.vision.face.FaceDetectorOptions
import com.gravittitech.absensiloewix.data.APIClient
import kotlinx.coroutines.delay
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors
import kotlin.math.abs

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
    FRONT(0, "Hadap Lurus ke Kamera", "Langkah 1 dari 3 · Pastikan seluruh wajah berada di dalam bingkai oval"),
    SIDE_ONE(1, "Tolehkan Kepala Perlahan", "Langkah 2 dari 3 · Putar wajah ke kiri atau kanan sekitar 15°"),
    SIDE_TWO(2, "Toleh ke Arah Sebaliknya", "Langkah 3 dari 3 · Putar kepala perlahan ke sisi sebaliknya")
}

private enum class VerifyStep(val title: String, val subtitle: String) {
    CENTER("Posisikan Wajah di Dalam Oval", "Tatap kamera secara lurus dengan pencahayaan yang cukup"),
    LIVENESS("Kedipkan Mata Anda", "Kedipkan mata sekali (atau toleh perlahan) untuk liveness check")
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

    val galleryFallback = rememberLauncherForActivityResult(
        ActivityResultContracts.GetContent()
    ) { uri ->
        if (uri != null) {
            val bytes = readUriAsJpegBytes(context, uri)
            if (bytes != null) {
                when (mode) {
                    CameraCaptureMode.EnrollFace -> onEnrollCaptured(FaceEnrollResult(bytes, null, null))
                    else -> onSelfieCaptured(bytes, false)
                }
            }
        }
    }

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

    // Server identity verification state before leaving camera
    var pendingServerCheckBytes by remember { mutableStateOf<ByteArray?>(null) }
    var isCheckingIdentity by remember { mutableStateOf(false) }
    var identityRejectMessage by remember { mutableStateOf<String?>(null) }

    // Pending result triggers green celebration check before returning to caller
    var pendingVerifySuccess by remember { mutableStateOf<ByteArray?>(null) }
    var pendingEnrollSuccess by remember { mutableStateOf<FaceEnrollResult?>(null) }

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

    val executor = remember { Executors.newSingleThreadExecutor() }
    val imageCapture = remember {
        ImageCapture.Builder()
            .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
            .build()
    }
    val previewView = remember {
        PreviewView(context).apply {
            scaleType = PreviewView.ScaleType.FILL_CENTER
        }
    }

    val detector = remember {
        val opts = FaceDetectorOptions.Builder()
            .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
            .setClassificationMode(FaceDetectorOptions.CLASSIFICATION_MODE_ALL)
            .setMinFaceSize(0.18f)
            .build()
        FaceDetection.getClient(opts)
    }

    DisposableEffect(Unit) {
        onDispose {
            val future = runCatching { ProcessCameraProvider.getInstance(context) }.getOrNull()
            future?.addListener({
                runCatching { future.get().unbindAll() }
            }, ContextCompat.getMainExecutor(context))
            detector.close()
            executor.shutdown()
        }
    }

    var holdMs by remember { mutableStateOf(0L) }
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
                val selector = if (useFrontCamera && provider.hasCamera(CameraSelector.DEFAULT_FRONT_CAMERA)) {
                    CameraSelector.DEFAULT_FRONT_CAMERA
                } else {
                    CameraSelector.DEFAULT_BACK_CAMERA
                }
                val preview = Preview.Builder().build().also {
                    it.surfaceProvider = previewView.surfaceProvider
                }

                val analyzer = ImageAnalysis.Builder()
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .build()

                if (mode != CameraCaptureMode.SelfieOnly) {
                    analyzer.setAnalyzer(executor) { proxy ->
                        val nowGate = System.currentTimeMillis()
                        if (capturedLock || nowGate - lastAnalyzedMs < 90L) {
                            proxy.close()
                            return@setAnalyzer
                        }
                        lastAnalyzedMs = nowGate
                        val mediaImg = proxy.image
                        if (mediaImg == null) {
                            proxy.close()
                            return@setAnalyzer
                        }
                        val rot = proxy.imageInfo.rotationDegrees
                        val uprightW = (if (rot % 180 == 90) mediaImg.height else mediaImg.width).toFloat().coerceAtLeast(1f)
                        val uprightH = (if (rot % 180 == 90) mediaImg.width else mediaImg.height).toFloat().coerceAtLeast(1f)

                        val input = InputImage.fromMediaImage(mediaImg, rot)
                        detector.process(input)
                            .addOnSuccessListener { faces ->
                                val face = faces.maxByOrNull { it.boundingBox.width() * it.boundingBox.height() }
                                val now = System.currentTimeMillis()
                                val dt = if (lastTickMs == 0L) 80L else (now - lastTickMs).coerceIn(16L, 250L)
                                lastTickMs = now

                                if (face == null) {
                                    framingState = FramingState.NO_FACE
                                    isAligned = false
                                    holdMs = 0L
                                    ringProgress = when (mode) {
                                        CameraCaptureMode.EnrollFace -> enrollStep.index / 3.0
                                        is CameraCaptureMode.VerifyFace -> if (verifyStep == VerifyStep.CENTER) 0.0 else 0.45
                                        CameraCaptureMode.SelfieOnly -> 0.0
                                    }
                                    return@addOnSuccessListener
                                }

                                val box = face.boundingBox
                                val widthFrac = box.width() / uprightW
                                val cxNorm = box.centerX() / uprightW
                                val cyNorm = box.centerY() / uprightH
                                val inOvalZone = cxNorm in 0.24f..0.76f && cyNorm in 0.20f..0.74f

                                val yaw = face.headEulerAngleY
                                val pitch = face.headEulerAngleX
                                val pitchOk = abs(pitch) < 22f
                                val leftOpen = face.leftEyeOpenProbability ?: 1f
                                val rightOpen = face.rightEyeOpenProbability ?: 1f

                                val currentFraming = when {
                                    widthFrac < 0.23f -> FramingState.TOO_FAR
                                    widthFrac > 0.80f -> FramingState.TOO_CLOSE
                                    !inOvalZone -> FramingState.OFF_CENTER
                                    !pitchOk -> FramingState.TILTED
                                    else -> FramingState.ALIGNED
                                }
                                framingState = currentFraming
                                val insideOval = currentFraming == FramingState.ALIGNED

                                when (mode) {
                                    is CameraCaptureMode.VerifyFace -> {
                                        if (verifyStep == VerifyStep.CENTER) {
                                            val straight = insideOval && abs(yaw) < 15f
                                            isAligned = straight
                                            if (straight) holdMs += dt else holdMs = (holdMs - dt).coerceAtLeast(0L)
                                            ringProgress = (holdMs / 650.0 * 0.45).coerceIn(0.0, 0.45)
                                            if (holdMs >= 650L) {
                                                verifyStep = VerifyStep.LIVENESS
                                                holdMs = 0L
                                                sawEyeClose = false
                                            }
                                        } else {
                                            isAligned = insideOval
                                            if (insideOval) {
                                                val blinked = leftOpen < 0.35f && rightOpen < 0.35f
                                                val turned = abs(yaw) > 12f
                                                if (blinked) sawEyeClose = true
                                                if ((sawEyeClose && leftOpen > 0.58f && rightOpen > 0.58f) || turned) {
                                                    capturedLock = true
                                                    ringProgress = 0.92
                                                    val bmp = imageProxyToBitmap(proxy, flipHorizontal = useFrontCamera)
                                                    pendingServerCheckBytes = compressBitmapJpeg(bmp)
                                                } else {
                                                    ringProgress = if (sawEyeClose) 0.82 else 0.55
                                                }
                                            }
                                        }
                                    }

                                    CameraCaptureMode.EnrollFace -> {
                                        when (enrollStep) {
                                            EnrollStep.FRONT -> {
                                                val ok = insideOval && abs(yaw) < 13f
                                                isAligned = ok
                                                if (ok) holdMs += dt else holdMs = (holdMs - dt).coerceAtLeast(0L)
                                                ringProgress = (holdMs / 700.0 * 0.33).coerceIn(0.0, 0.33)
                                                if (holdMs >= 700L) {
                                                    val bmp = imageProxyToBitmap(proxy, flipHorizontal = useFrontCamera)
                                                    frontBytes = compressBitmapJpeg(bmp)
                                                    holdMs = 0L
                                                    enrollStep = EnrollStep.SIDE_ONE
                                                    ringProgress = 0.34
                                                }
                                            }

                                            EnrollStep.SIDE_ONE -> {
                                                val turned = insideOval && abs(yaw) in 12f..46f
                                                isAligned = turned
                                                if (turned) holdMs += dt else holdMs = 0L
                                                ringProgress = 0.34 + (holdMs / 600.0 * 0.32).coerceIn(0.0, 0.32)
                                                if (holdMs >= 600L) {
                                                    val bmp = imageProxyToBitmap(proxy, flipHorizontal = useFrontCamera)
                                                    leftBytes = compressBitmapJpeg(bmp)
                                                    firstYawSign = if (yaw >= 0f) 1 else -1
                                                    holdMs = 0L
                                                    enrollStep = EnrollStep.SIDE_TWO
                                                    ringProgress = 0.67
                                                }
                                            }

                                            EnrollStep.SIDE_TWO -> {
                                                val oppTurned = insideOval && (yaw * firstYawSign) < -10f
                                                isAligned = oppTurned
                                                if (oppTurned) holdMs += dt else holdMs = 0L
                                                ringProgress = 0.67 + (holdMs / 600.0 * 0.33).coerceIn(0.0, 0.33)
                                                if (holdMs >= 600L) {
                                                    capturedLock = true
                                                    ringProgress = 1.0
                                                    val bmp = imageProxyToBitmap(proxy, flipHorizontal = useFrontCamera)
                                                    val rightB = compressBitmapJpeg(bmp)
                                                    val fB = frontBytes ?: rightB
                                                    pendingEnrollSuccess = FaceEnrollResult(fB, leftBytes, rightB)
                                                }
                                            }
                                        }
                                    }

                                    CameraCaptureMode.SelfieOnly -> Unit
                                }
                            }
                            .addOnCompleteListener {
                                proxy.close()
                            }
                    }
                }

                provider.unbindAll()
                if (mode == CameraCaptureMode.SelfieOnly) {
                    provider.bindToLifecycle(lifecycleOwner, selector, preview, imageCapture)
                } else {
                    provider.bindToLifecycle(lifecycleOwner, selector, preview, imageCapture, analyzer)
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
    val animatedProgress by animateFloatAsState(targetValue = ringProgress.toFloat(), label = "scanRing")
    val ringColor by animateColorAsState(
        targetValue = when {
            isRejected -> GojekRejectRed
            isSuccess -> GojekEmeraldGlow
            isCheckingIdentity -> GojekScanBlue
            isAligned -> GojekEmeraldGlow
            framingState == FramingState.NO_FACE -> Color.White.copy(alpha = 0.55f)
            framingState == FramingState.TOO_FAR || framingState == FramingState.TOO_CLOSE || framingState == FramingState.OFF_CENTER -> GojekWarnAmber
            else -> GojekScanBlue
        },
        animationSpec = tween(220),
        label = "ringColor"
    )

    val scanInfinite = rememberInfiniteTransition(label = "laserSweep")
    val sweepFraction by scanInfinite.animateFloat(
        initialValue = 0.08f,
        targetValue = 0.92f,
        animationSpec = infiniteRepeatable(
            animation = tween(1750, easing = LinearEasing),
            repeatMode = RepeatMode.Reverse
        ),
        label = "sweepY"
    )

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
                .background(Color(0xFF070C16))
        ) {
            val ovalW = minOf(maxWidth * 0.68f, 252.dp)
            val ovalH = ovalW * 1.26f
            val ovalTopDp = (maxHeight * 0.20f).coerceAtLeast(114.dp)

            // 1. Live Fullscreen Camera Feed
            if (hasPermission && cameraError == null) {
                AndroidView(
                    factory = { previewView },
                    modifier = Modifier.fillMaxSize()
                )
            }

            // 2. Gojek Spotlight Oval Cutout Mask + Laser Sweep Overlay (draw-only invalidation, zero layout relayouts)
            if (hasPermission && cameraError == null) {
                Canvas(modifier = Modifier.fillMaxSize()) {
                    val oW = ovalW.toPx()
                    val oH = ovalH.toPx()
                    val ovalLeft = (size.width - oW) * 0.5f
                    val ovalTop = ovalTopDp.toPx()
                    val ovalRect = ComposeRect(ovalLeft, ovalTop, ovalLeft + oW, ovalTop + oH)

                    val cutout = Path().apply {
                        val full = Path().apply { addRect(ComposeRect(0f, 0f, size.width, size.height)) }
                        val hole = Path().apply { addOval(ovalRect) }
                        op(full, hole, PathOperation.Difference)
                    }
                    drawPath(
                        path = cutout,
                        color = Color(0xFF0A101D).copy(alpha = 0.86f)
                    )

                    if (mode != CameraCaptureMode.SelfieOnly && !isSuccess) {
                        val lineY = ovalTop + oH * sweepFraction
                        val dy = (lineY - (ovalTop + oH * 0.5f)) / (oH * 0.5f)
                        val halfChord = (oW * 0.48f) * kotlin.math.sqrt((1f - dy * dy).coerceAtLeast(0f))
                        if (halfChord > 8f) {
                            drawLine(
                                brush = Brush.horizontalGradient(
                                    colors = listOf(Color.Transparent, ringColor.copy(alpha = 0.78f), Color.Transparent),
                                    startX = size.width * 0.5f - halfChord,
                                    endX = size.width * 0.5f + halfChord
                                ),
                                start = Offset(size.width * 0.5f - halfChord, lineY),
                                end = Offset(size.width * 0.5f + halfChord, lineY),
                                strokeWidth = 2.4.dp.toPx(),
                                cap = StrokeCap.Round
                            )
                        }
                    }

                    val strokePx = 4.5.dp.toPx()
                    drawOval(
                        color = Color.White.copy(alpha = 0.22f),
                        topLeft = Offset(ovalLeft, ovalTop),
                        size = Size(oW, oH),
                        style = Stroke(width = strokePx)
                    )

                    if (mode == CameraCaptureMode.SelfieOnly) {
                        drawOval(
                            color = GojekEmeraldGlow,
                            topLeft = Offset(ovalLeft, ovalTop),
                            size = Size(oW, oH),
                            style = Stroke(width = strokePx)
                        )
                    } else {
                        drawArc(
                            color = ringColor,
                            startAngle = -90f,
                            sweepAngle = if (isRejected) 360f else 360f * animatedProgress.coerceAtLeast(if (isAligned) 0.08f else 0f),
                            useCenter = false,
                            topLeft = Offset(ovalLeft, ovalTop),
                            size = Size(oW, oH),
                            style = Stroke(width = 5.5.dp.toPx(), cap = StrokeCap.Round)
                        )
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
                CircularProgressIndicator(color = Color.White, strokeWidth = 4.dp, modifier = Modifier.size(56.dp))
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
                        .background(GojekRejectRed)
                        .border(3.dp, Color.White, CircleShape),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Close, contentDescription = null, tint = Color.White, modifier = Modifier.size(42.dp))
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
                        .background(GojekEmeraldGlow)
                        .border(3.dp, Color.White, CircleShape),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(42.dp))
                }
            }

            // 3. Top Controls + Prompt Card + Bottom Tips/Controls
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .statusBarsPadding()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 12.dp),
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
                            .background(Color.White.copy(alpha = 0.12f))
                    ) {
                        Icon(Icons.Rounded.Close, contentDescription = "Tutup", tint = Color.White)
                    }

                    Surface(
                        shape = CircleShape,
                        color = Color.White.copy(alpha = 0.12f),
                        border = BorderStroke(0.8.dp, Color.White.copy(alpha = 0.16f))
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 13.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.VerifiedUser,
                                contentDescription = null,
                                tint = GojekEmeraldGlow,
                                modifier = Modifier.size(15.dp)
                            )
                            val headerText = when (mode) {
                                CameraCaptureMode.SelfieOnly -> "Foto Selfie Presensi"
                                is CameraCaptureMode.VerifyFace -> "Verifikasi Wajah · ${mode.punchLabel}"
                                CameraCaptureMode.EnrollFace -> "Pendaftaran Wajah"
                            }
                            Text(
                                text = headerText,
                                color = Color.White,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.Bold
                            )
                        }
                    }

                    if (mode == CameraCaptureMode.SelfieOnly) {
                        IconButton(
                            onClick = { useFrontCamera = !useFrontCamera },
                            modifier = Modifier
                                .size(40.dp)
                                .clip(CircleShape)
                                .background(Color.White.copy(alpha = 0.12f))
                        ) {
                            Icon(Icons.Rounded.FlipCameraAndroid, contentDescription = "Putar Kamera", tint = Color.White, modifier = Modifier.size(20.dp))
                        }
                    } else {
                        Spacer(Modifier.size(40.dp))
                    }
                }

                if (!hasPermission || cameraError != null) {
                    Spacer(Modifier.weight(1f))
                    Surface(
                        shape = RoundedCornerShape(24.dp),
                        color = Color(0xFF131C2E),
                        border = BorderStroke(1.dp, Color.White.copy(alpha = 0.10f)),
                        modifier = Modifier.padding(12.dp)
                    ) {
                        Column(
                            modifier = Modifier.padding(24.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            Icon(Icons.Rounded.Face, contentDescription = null, tint = GojekEmeraldGlow, modifier = Modifier.size(48.dp))
                            Text(
                                text = cameraError ?: "Izin Kamera Dibutuhkan",
                                color = Color.White,
                                fontSize = 16.5.sp,
                                fontWeight = FontWeight.Bold,
                                textAlign = TextAlign.Center
                            )
                            Text(
                                text = "Aktifkan akses kamera untuk verifikasi wajah otomatis, atau gunakan foto galeri.",
                                color = Color(0xFF9FB0C8),
                                fontSize = 13.sp,
                                textAlign = TextAlign.Center
                            )
                            Button(
                                onClick = {
                                    if (!hasPermission) permissionLauncher.launch(Manifest.permission.CAMERA)
                                    else galleryFallback.launch("image/*")
                                },
                                colors = ButtonDefaults.buttonColors(containerColor = GojekEmerald)
                            ) {
                                Text(if (!hasPermission) "Izinkan Kamera" else "Pilih dari Galeri", fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                    Spacer(Modifier.weight(1f))
                } else {
                    // Positioned cleanly underneath the oval spotlight aperture
                    Spacer(Modifier.weight(1f))

                    // Dynamic Gojek Instruction Card
                    val (promptTitle, promptSubtitle, badgeTint) = when {
                        isRejected -> Triple(
                            "Wajah Tidak Cocok!",
                            identityRejectMessage ?: "Gunakan wajah Anda sendiri.",
                            GojekRejectRed
                        )
                        isCheckingIdentity -> Triple(
                            "Mencocokkan Wajah...",
                            "Memverifikasi identitas Anda dengan profil wajah terdaftar",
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

                    Surface(
                        modifier = Modifier.fillMaxWidth(),
                        shape = RoundedCornerShape(22.dp),
                        color = Color(0xFF131B2B).copy(alpha = 0.94f),
                        border = BorderStroke(1.dp, badgeTint.copy(alpha = 0.40f))
                    ) {
                        Column(
                            modifier = Modifier.padding(horizontal = 18.dp, vertical = 14.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            // Step progress indicators for Verify/Enroll
                            if (mode != CameraCaptureMode.SelfieOnly) {
                                Row(
                                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    when (mode) {
                                        is CameraCaptureMode.VerifyFace -> {
                                            GojekStepPill("1. Posisi", active = verifyStep == VerifyStep.CENTER, done = verifyStep == VerifyStep.LIVENESS || isSuccess)
                                            GojekStepPill("2. Liveness", active = verifyStep == VerifyStep.LIVENESS && !isSuccess, done = isSuccess)
                                        }
                                        CameraCaptureMode.EnrollFace -> {
                                            GojekStepPill("Depan", active = enrollStep == EnrollStep.FRONT, done = enrollStep.index > 0 || isSuccess)
                                            GojekStepPill("Sisi 1", active = enrollStep == EnrollStep.SIDE_ONE, done = enrollStep.index > 1 || isSuccess)
                                            GojekStepPill("Sisi 2", active = enrollStep == EnrollStep.SIDE_TWO && !isSuccess, done = isSuccess)
                                        }
                                        CameraCaptureMode.SelfieOnly -> Unit
                                    }
                                }
                            }

                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                Icon(
                                    imageVector = when {
                                        isSuccess -> Icons.Rounded.CheckCircle
                                        verifyStep == VerifyStep.LIVENESS && mode is CameraCaptureMode.VerifyFace && framingState == FramingState.ALIGNED -> Icons.Rounded.RemoveRedEye
                                        else -> Icons.Rounded.Face
                                    },
                                    contentDescription = null,
                                    tint = badgeTint,
                                    modifier = Modifier.size(20.dp)
                                )
                                Text(
                                    text = promptTitle,
                                    color = Color.White,
                                    fontSize = 16.sp,
                                    fontWeight = FontWeight.Bold,
                                    textAlign = TextAlign.Center
                                )
                            }

                            Text(
                                text = promptSubtitle,
                                color = Color(0xFFB3C1D6),
                                fontSize = 12.5.sp,
                                lineHeight = 17.sp,
                                textAlign = TextAlign.Center
                            )

                            if (isRejected) {
                                Button(
                                    onClick = {
                                        identityRejectMessage = null
                                        verifyStep = VerifyStep.CENTER
                                        holdMs = 0L
                                        sawEyeClose = false
                                        ringProgress = 0.0
                                        capturedLock = false
                                    },
                                    shape = CircleShape,
                                    colors = ButtonDefaults.buttonColors(containerColor = GojekRejectRed)
                                ) {
                                    Icon(Icons.Rounded.Refresh, contentDescription = null, modifier = Modifier.size(16.dp))
                                    Spacer(Modifier.width(6.dp))
                                    Text("Scan Ulang Wajah", fontWeight = FontWeight.Bold)
                                }
                            }
                        }
                    }

                    Spacer(Modifier.height(12.dp))

                    // Compact Gojek preparation tips / shutter area
                    if (mode == CameraCaptureMode.SelfieOnly) {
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
                    } else {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.Center,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(Icons.Rounded.Lock, contentDescription = null, tint = GojekEmeraldGlow, modifier = Modifier.size(14.dp))
                            Spacer(Modifier.width(6.dp))
                            Text(
                                text = "Anti-Foto & Liveness Detection aktif · Lepas masker",
                                color = Color(0xFF9FB0C8),
                                fontSize = 11.5.sp
                            )
                        }
                    }
                    Spacer(Modifier.height(6.dp))
                }
            }
        }
    }
}

@Composable
private fun GojekStepPill(label: String, active: Boolean, done: Boolean) {
    val bg = when {
        done -> GojekEmerald.copy(alpha = 0.28f)
        active -> GojekScanBlue.copy(alpha = 0.24f)
        else -> Color.White.copy(alpha = 0.08f)
    }
    val fg = when {
        done -> GojekEmeraldGlow
        active -> GojekScanBlue
        else -> Color(0xFF7D8DA6)
    }
    Surface(shape = CircleShape, color = bg) {
        Row(
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            if (done) {
                Icon(Icons.Rounded.Check, contentDescription = null, tint = fg, modifier = Modifier.size(12.dp))
            }
            Text(label, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = fg)
        }
    }
}

private fun resolveLivePrompt(
    mode: CameraCaptureMode,
    isSuccess: Boolean,
    framing: FramingState,
    verifyStep: VerifyStep,
    enrollStep: EnrollStep
): Triple<String, String, Color> {
    if (isSuccess) {
        return Triple(
            "Verifikasi Wajah Berhasil!",
            "Memproses foto presensi Anda sekarang...",
            GojekEmeraldGlow
        )
    }
    if (mode == CameraCaptureMode.SelfieOnly) {
        return Triple(
            "Ambil Foto Selfie",
            "Posisikan wajah di dalam bingkai oval lalu tekan tombol kamera",
            GojekEmeraldGlow
        )
    }

    // Immediate actionable framing guidance (prevents looking at ceiling / cropped chin)
    when (framing) {
        FramingState.NO_FACE -> return Triple(
            "Wajah Belum Terdeteksi",
            "Arahkan kamera tepat ke wajah Anda di dalam bingkai oval",
            GojekWarnAmber
        )
        FramingState.TOO_FAR -> return Triple(
            "Terlalu Jauh",
            "Dekatkan wajah Anda sedikit ke kamera agar memenuhi bingkai",
            GojekWarnAmber
        )
        FramingState.TOO_CLOSE -> return Triple(
            "Terlalu Dekat",
            "Jauhkan HP sedikit supaya seluruh wajah terlihat di oval",
            GojekWarnAmber
        )
        FramingState.OFF_CENTER -> return Triple(
            "Arahkan ke Bingkai Oval",
            "Geser posisi HP hingga wajah berada tepat di tengah bingkai",
            GojekWarnAmber
        )
        FramingState.TILTED -> return Triple(
            "Tegakkan Kepala",
            "Hadapkan wajah sejajar dengan kamera (jangan menunduk/mendongak)",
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
        CameraCaptureMode.SelfieOnly -> Triple("Ambil Foto Selfie", "", GojekEmeraldGlow)
    }
}

private fun imageCaptureProxyToJpeg(image: ImageProxy, mirror: Boolean): ByteArray {
    val buffer = image.planes[0].buffer
    val raw = ByteArray(buffer.remaining())
    buffer.get(raw)
    val decoded = BitmapFactory.decodeByteArray(raw, 0, raw.size) ?: return raw
    val matrix = Matrix().apply {
        postRotate(image.imageInfo.rotationDegrees.toFloat())
        if (mirror) postScale(-1f, 1f)
    }
    val oriented = Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, matrix, true)
    return compressBitmapJpeg(oriented)
}

private fun imageProxyToBitmap(proxy: ImageProxy, flipHorizontal: Boolean): Bitmap {
    val nv21 = yuv420888ToNv21(proxy)
    val yuv = YuvImage(nv21, ImageFormat.NV21, proxy.width, proxy.height, null)
    val out = ByteArrayOutputStream()
    yuv.compressToJpeg(Rect(0, 0, proxy.width, proxy.height), 85, out)
    val bytes = out.toByteArray()
    val raw = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
    val matrix = Matrix().apply {
        postRotate(proxy.imageInfo.rotationDegrees.toFloat())
        if (flipHorizontal) postScale(-1f, 1f)
    }
    return Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, matrix, true)
}

private fun yuv420888ToNv21(image: ImageProxy): ByteArray {
    val yBuffer = image.planes[0].buffer
    val uBuffer = image.planes[1].buffer
    val vBuffer = image.planes[2].buffer
    val ySize = yBuffer.remaining()
    val uSize = uBuffer.remaining()
    val vSize = vBuffer.remaining()
    val nv21 = ByteArray(ySize + uSize + vSize)
    yBuffer.get(nv21, 0, ySize)
    vBuffer.get(nv21, ySize, vSize)
    uBuffer.get(nv21, ySize + vSize, uSize)
    return nv21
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
