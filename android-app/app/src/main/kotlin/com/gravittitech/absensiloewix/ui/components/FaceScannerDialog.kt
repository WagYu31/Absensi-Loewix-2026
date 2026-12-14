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
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Face
import androidx.compose.material.icons.rounded.PhotoLibrary
import androidx.compose.material3.Button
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
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetectorOptions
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
    FRONT(0, "1 / 3 · Wajah Lurus", "Arahkan wajah ke tengah lingkaran"),
    SIDE_ONE(1, "2 / 3 · Toleh Sedikit", "Putar kepala perlahan ke kiri atau kanan (~15°)"),
    SIDE_TWO(2, "3 / 3 · Toleh Arah Sebaliknya", "Putar kepala perlahan ke sisi sebaliknya")
}

private enum class VerifyStep(val title: String, val subtitle: String) {
    CENTER("Posisikan Wajah", "Arahkan wajah ke tengah lingkaran"),
    LIVENESS("Kedipkan Mata / Toleh", "Kedipkan mata sekali atau gerakkan kepala sedikit")
}

@Composable
fun CameraSelfieOrFaceDialog(
    mode: CameraCaptureMode,
    onDismiss: () -> Unit,
    onSelfieCaptured: (jpegBytes: ByteArray, livenessPassed: Boolean) -> Unit = { _, _ -> },
    onEnrollCaptured: (FaceEnrollResult) -> Unit = {}
) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current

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
    var ringProgress by remember { mutableDoubleStateOf(0.0) }
    var isAligned by remember { mutableStateOf(false) }

    var frontBytes by remember { mutableStateOf<ByteArray?>(null) }
    var leftBytes by remember { mutableStateOf<ByteArray?>(null) }
    var firstYawSign by remember { mutableIntStateOf(0) }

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
            .setMinFaceSize(0.22f)
            .build()
        FaceDetection.getClient(opts)
    }

    DisposableEffect(Unit) {
        onDispose {
            runCatching { ProcessCameraProvider.getInstance(context).get().unbindAll() }
            detector.close()
            executor.shutdown()
        }
    }

    var holdMs by remember { mutableStateOf(0L) }
    var lastTickMs by remember { mutableStateOf(0L) }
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
                        if (capturedLock) {
                            proxy.close()
                            return@setAnalyzer
                        }
                        val mediaImg = proxy.image
                        if (mediaImg == null) {
                            proxy.close()
                            return@setAnalyzer
                        }
                        val rot = proxy.imageInfo.rotationDegrees
                        val input = InputImage.fromMediaImage(mediaImg, rot)
                        detector.process(input)
                            .addOnSuccessListener { faces ->
                                val face = faces.maxByOrNull { it.boundingBox.width() * it.boundingBox.height() }
                                val now = System.currentTimeMillis()
                                val dt = if (lastTickMs == 0L) 80L else (now - lastTickMs).coerceIn(16L, 250L)
                                lastTickMs = now

                                if (face == null) {
                                    isAligned = false
                                    holdMs = 0L
                                    ringProgress = when (mode) {
                                        CameraCaptureMode.EnrollFace -> enrollStep.index / 3.0
                                        is CameraCaptureMode.VerifyFace -> if (verifyStep == VerifyStep.CENTER) 0.0 else 0.42
                                        else -> 0.0
                                    }
                                    proxy.close()
                                    return@addOnSuccessListener
                                }

                                val yaw = face.headEulerAngleY // negative/positive side turn
                                val pitch = face.headEulerAngleX
                                val centered = abs(pitch) < 20f
                                val leftOpen = face.leftEyeOpenProbability ?: 1f
                                val rightOpen = face.rightEyeOpenProbability ?: 1f

                                when (mode) {
                                    is CameraCaptureMode.VerifyFace -> {
                                        if (verifyStep == VerifyStep.CENTER) {
                                            val straight = centered && abs(yaw) < 14f
                                            isAligned = straight
                                            if (straight) holdMs += dt else holdMs = 0L
                                            ringProgress = (holdMs / 750.0).coerceIn(0.0, 0.42)
                                            if (holdMs >= 750L) {
                                                verifyStep = VerifyStep.LIVENESS
                                                holdMs = 0L
                                                sawEyeClose = false
                                            }
                                        } else {
                                            isAligned = true
                                            val blinked = leftOpen < 0.35f && rightOpen < 0.35f
                                            val turned = abs(yaw) > 13f
                                            if (blinked) sawEyeClose = true
                                            if ((sawEyeClose && leftOpen > 0.6f) || turned) {
                                                capturedLock = true
                                                ringProgress = 1.0
                                                val bmp = imageProxyToBitmap(proxy, flipHorizontal = useFrontCamera)
                                                val bytes = compressBitmapJpeg(bmp)
                                                onSelfieCaptured(bytes, true)
                                            } else {
                                                ringProgress = if (sawEyeClose) 0.78 else 0.56
                                            }
                                        }
                                    }

                                    CameraCaptureMode.EnrollFace -> {
                                        when (enrollStep) {
                                            EnrollStep.FRONT -> {
                                                val ok = centered && abs(yaw) < 12f
                                                isAligned = ok
                                                if (ok) holdMs += dt else holdMs = 0L
                                                ringProgress = (holdMs / 750.0 * 0.33).coerceIn(0.0, 0.33)
                                                if (holdMs >= 750L) {
                                                    val bmp = imageProxyToBitmap(proxy, flipHorizontal = useFrontCamera)
                                                    frontBytes = compressBitmapJpeg(bmp)
                                                    holdMs = 0L
                                                    enrollStep = EnrollStep.SIDE_ONE
                                                    ringProgress = 0.33
                                                }
                                            }

                                            EnrollStep.SIDE_ONE -> {
                                                val turned = centered && abs(yaw) in 12f..45f
                                                isAligned = turned
                                                if (turned) holdMs += dt else holdMs = 0L
                                                ringProgress = 0.33 + (holdMs / 650.0 * 0.33).coerceIn(0.0, 0.33)
                                                if (holdMs >= 650L) {
                                                    val bmp = imageProxyToBitmap(proxy, flipHorizontal = useFrontCamera)
                                                    leftBytes = compressBitmapJpeg(bmp)
                                                    firstYawSign = if (yaw >= 0f) 1 else -1
                                                    holdMs = 0L
                                                    enrollStep = EnrollStep.SIDE_TWO
                                                    ringProgress = 0.66
                                                }
                                            }

                                            EnrollStep.SIDE_TWO -> {
                                                val oppTurned = centered && (yaw * firstYawSign) < -10f
                                                isAligned = oppTurned
                                                if (oppTurned) holdMs += dt else holdMs = 0L
                                                ringProgress = 0.66 + (holdMs / 650.0 * 0.34).coerceIn(0.0, 0.34)
                                                if (holdMs >= 650L) {
                                                    capturedLock = true
                                                    ringProgress = 1.0
                                                    val bmp = imageProxyToBitmap(proxy, flipHorizontal = useFrontCamera)
                                                    val rightB = compressBitmapJpeg(bmp)
                                                    val fB = frontBytes ?: rightB
                                                    onEnrollCaptured(FaceEnrollResult(fB, leftBytes, rightB))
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
            } catch (e: Exception) {
                cameraError = "Kamera tidak tersedia pada perangkat/emulator ini."
            }
        }, ContextCompat.getMainExecutor(context))
    }

    val animatedProgress by animateFloatAsState(targetValue = ringProgress.toFloat(), label = "scanRing")

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(Color(0xFF060A12))
        ) {
            if (hasPermission && cameraError == null) {
                AndroidView(
                    factory = { previewView },
                    modifier = Modifier.fillMaxSize()
                )
            }

            // Dark scrim + circular guide overlay
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .statusBarsPadding()
                    .navigationBarsPadding()
                    .padding(20.dp),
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
                            .background(Color.Black.copy(alpha = 0.45f))
                    ) {
                        Icon(Icons.Rounded.Close, contentDescription = "Tutup", tint = Color.White)
                    }

                    Surface(shape = CircleShape, color = Color.Black.copy(alpha = 0.48f)) {
                        val headerText = when (mode) {
                            CameraCaptureMode.SelfieOnly -> "Foto Selfie Presensi"
                            is CameraCaptureMode.VerifyFace -> mode.punchLabel
                            CameraCaptureMode.EnrollFace -> "Daftarkan Wajah"
                        }
                        Text(
                            text = headerText,
                            color = Color.White,
                            fontSize = 13.5.sp,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier.padding(horizontal = 14.dp, vertical = 7.dp)
                        )
                    }

                    IconButton(
                        onClick = { galleryFallback.launch("image/*") },
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .background(Color.Black.copy(alpha = 0.45f))
                    ) {
                        Icon(Icons.Rounded.PhotoLibrary, contentDescription = "Pilih Galeri", tint = Color.White)
                    }
                }

                Spacer(Modifier.weight(0.6f))

                if (!hasPermission || cameraError != null) {
                    Surface(
                        shape = RoundedCornerShape(22.dp),
                        color = Color(0xFF151E2D),
                        modifier = Modifier.padding(16.dp)
                    ) {
                        Column(
                            modifier = Modifier.padding(22.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            Icon(Icons.Rounded.Face, contentDescription = null, tint = Color(0xFF4EA7FF), modifier = Modifier.size(44.dp))
                            Text(
                                text = cameraError ?: "Izin Kamera Dibutuhkan",
                                color = Color.White,
                                fontSize = 16.sp,
                                fontWeight = FontWeight.Bold,
                                textAlign = TextAlign.Center
                            )
                            Text(
                                text = "Gunakan kamera atau pilih foto dari galeri perangkat Anda.",
                                color = Color(0xFF9FB0C8),
                                fontSize = 13.sp,
                                textAlign = TextAlign.Center
                            )
                            Button(onClick = {
                                if (!hasPermission) permissionLauncher.launch(Manifest.permission.CAMERA)
                                else galleryFallback.launch("image/*")
                            }) {
                                Text(if (!hasPermission) "Izinkan Kamera" else "Pilih dari Galeri")
                            }
                        }
                    }
                } else {
                    // Circular viewfinder progress ring
                    Box(modifier = Modifier.size(258.dp), contentAlignment = Alignment.Center) {
                        Canvas(modifier = Modifier.fillMaxSize()) {
                            val stroke = 6.dp.toPx()
                            val inset = stroke / 2f
                            val arcSize = Size(size.width - stroke, size.height - stroke)
                            drawArc(
                                color = Color.White.copy(alpha = 0.25f),
                                startAngle = 0f,
                                sweepAngle = 360f,
                                useCenter = false,
                                topLeft = Offset(inset, inset),
                                size = arcSize,
                                style = Stroke(width = stroke)
                            )
                            if (mode != CameraCaptureMode.SelfieOnly) {
                                drawArc(
                                    color = if (isAligned) Color(0xFF10B981) else Color(0xFF35A7FF),
                                    startAngle = -90f,
                                    sweepAngle = 360f * animatedProgress,
                                    useCenter = false,
                                    topLeft = Offset(inset, inset),
                                    size = arcSize,
                                    style = Stroke(width = stroke, cap = StrokeCap.Round)
                                )
                            }
                        }
                    }

                    Spacer(Modifier.height(22.dp))

                    val (promptTitle, promptSubtitle) = when (mode) {
                        CameraCaptureMode.SelfieOnly -> "Ambil Foto Selfie" to "Pastikan wajah terlihat jelas sebelum mengirim presensi"
                        is CameraCaptureMode.VerifyFace -> verifyStep.title to verifyStep.subtitle
                        CameraCaptureMode.EnrollFace -> enrollStep.title to enrollStep.subtitle
                    }

                    Surface(shape = RoundedCornerShape(18.dp), color = Color.Black.copy(alpha = 0.56f)) {
                        Column(
                            modifier = Modifier.padding(horizontal = 18.dp, vertical = 12.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Text(promptTitle, color = Color.White, fontSize = 16.sp, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
                            Text(promptSubtitle, color = Color.White.copy(alpha = 0.82f), fontSize = 12.5.sp, textAlign = TextAlign.Center)
                        }
                    }
                }

                Spacer(Modifier.weight(1f))

                // Bottom manual shutter (always works for SelfieOnly and manual override in Verify/Enroll)
                if (hasPermission && cameraError == null) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(24.dp)
                    ) {
                        Box(
                            modifier = Modifier
                                .size(74.dp)
                                .clip(CircleShape)
                                .background(Color.White.copy(alpha = 0.25f))
                                .padding(6.dp)
                                .clip(CircleShape)
                                .background(if (isTakingPhoto) Color.Gray else Color.White)
                                .clickable(enabled = !isTakingPhoto) {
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
                                                                onEnrollCaptured(FaceEnrollResult(fB, leftBytes, bytes))
                                                            }
                                                        }
                                                    }
                                                    is CameraCaptureMode.VerifyFace -> onSelfieCaptured(bytes, true)
                                                    CameraCaptureMode.SelfieOnly -> onSelfieCaptured(bytes, false)
                                                }
                                            }

                                            override fun onError(exception: ImageCaptureException) {
                                                isTakingPhoto = false
                                            }
                                        }
                                    )
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = if (mode == CameraCaptureMode.SelfieOnly) Icons.Rounded.CameraAlt else Icons.Rounded.Check,
                                contentDescription = "Ambil Foto",
                                tint = Color(0xFF0B1B33),
                                modifier = Modifier.size(28.dp)
                            )
                        }
                    }
                    Spacer(Modifier.height(10.dp))
                }
            }
        }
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
