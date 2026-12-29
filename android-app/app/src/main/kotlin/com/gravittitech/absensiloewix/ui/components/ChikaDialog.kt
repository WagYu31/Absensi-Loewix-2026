package com.gravittitech.absensiloewix.ui.components

import android.graphics.drawable.ColorDrawable
import android.view.ViewGroup
import android.view.WindowManager
import androidx.activity.compose.BackHandler
import androidx.annotation.DrawableRes
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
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
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Alarm
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.TouchApp
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.DialogWindowProvider
import androidx.core.view.WindowCompat
import com.gravittitech.absensiloewix.R
import com.gravittitech.absensiloewix.ui.theme.DS
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin
import kotlin.random.Random

enum class ChikaMode(
    val roleTag: String,
    val headline: String,
    val message: String,
    val primaryButtonTitle: String,
    val secondaryButtonTitle: String,
    val badgeColor: Color,
    val badgeBg: Color,
    val shouldExitOnPrimary: Boolean
) {
    OFFLINE(
        roleTag = "DETEKTIF SINYAL LOEWIX",
        headline = "Upss! Sinyal kamu hilang nih, bestie~",
        message = "Aduh, internet lagi ngadat atau lemot banget! Jangan sampai absenmu ke-pending dong, cek Wi-Fi atau paket data dulu ya biar tetap slay!",
        primaryButtonTitle = "Coba Hubungkan Lagi",
        secondaryButtonTitle = "Tutup",
        badgeColor = Color(0xFFFF3860),
        badgeBg = Color(0xFFFFEDF1),
        shouldExitOnPrimary = false
    ),
    CHECKOUT_REMINDER(
        roleTag = "PENGINGAT PULANG",
        headline = "Bestie, jam kerja udah kelar nih~",
        message = "Jangan buru-buru pulang dulu ya! Yuk absen pulang sekarang sebelum lupa, biar gaji kamu aman sentosa dan dompet tetap aman~",
        primaryButtonTitle = "Absen Pulang Sekarang",
        secondaryButtonTitle = "Nanti Deh",
        badgeColor = Color(0xFFFF9500),
        badgeBg = Color(0xFFFFF5E5),
        shouldExitOnPrimary = true
    )
}

private enum class StagePhase {
    WALK_IN,
    PRESENTING,
    TURNING,
    WALK_OUT,
    DONE
}

private data class ChikaRigSpec(
    val nativeWidth: Float,
    val nativeHeight: Float,
    @param:DrawableRes val backThighRes: Int,
    @param:DrawableRes val backCalfRes: Int,
    @param:DrawableRes val frontThighRes: Int,
    @param:DrawableRes val frontCalfRes: Int,
    @param:DrawableRes val leftArmRes: Int,
    @param:DrawableRes val torsoRes: Int,
    @param:DrawableRes val headRes: Int,
    @param:DrawableRes val headBlinkRes: Int,
    @param:DrawableRes val hijabDrapeRes: Int,
    @param:DrawableRes val sunglassesRes: Int,
    @param:DrawableRes val bagRes: Int,
    val pelvisPivot: Offset,
    val waistPivot: Offset,
    val headPivot: Offset,
    val hijabPivot: Offset,
    val sunglassesPivot: Offset,
    val leftArmPivot: Offset,
    val bagPivot: Offset,
    val frontHipPivot: Offset,
    val backHipPivot: Offset,
    val frontKneePivot: Offset,
    val backKneePivot: Offset,
    val frontHipBias: Float,
    val backHipBias: Float
) {
    fun origin(pt: Offset): TransformOrigin =
        TransformOrigin(pt.x / nativeWidth, pt.y / nativeHeight)

    companion object {
        val REMINDER = ChikaRigSpec(
            nativeWidth = 270f,
            nativeHeight = 600f,
            backThighRes = R.drawable.chika_r_back_thigh,
            backCalfRes = R.drawable.chika_r_back_calf,
            frontThighRes = R.drawable.chika_r_front_thigh,
            frontCalfRes = R.drawable.chika_r_front_calf,
            leftArmRes = R.drawable.chika_r_left_arm,
            torsoRes = R.drawable.chika_r_torso,
            headRes = R.drawable.chika_r_head,
            headBlinkRes = R.drawable.chika_r_head_blink,
            hijabDrapeRes = R.drawable.chika_r_hijab_drape,
            sunglassesRes = R.drawable.chika_r_sunglasses,
            bagRes = R.drawable.chika_r_bag,
            pelvisPivot = Offset(122f, 344f),
            waistPivot = Offset(126f, 326f),
            headPivot = Offset(136f, 152f),
            hijabPivot = Offset(138f, 158f),
            sunglassesPivot = Offset(136f, 30f),
            leftArmPivot = Offset(74f, 206f),
            bagPivot = Offset(200f, 248f),
            frontHipPivot = Offset(136f, 344f),
            backHipPivot = Offset(104f, 346f),
            frontKneePivot = Offset(128f, 444f),
            backKneePivot = Offset(144f, 448f),
            frontHipBias = 2.0f,
            backHipBias = -3.0f
        )

        val OFFLINE = ChikaRigSpec(
            nativeWidth = 270f,
            nativeHeight = 600f,
            backThighRes = R.drawable.chika_o_back_thigh,
            backCalfRes = R.drawable.chika_o_back_calf,
            frontThighRes = R.drawable.chika_o_front_thigh,
            frontCalfRes = R.drawable.chika_o_front_calf,
            leftArmRes = R.drawable.chika_o_left_arm,
            torsoRes = R.drawable.chika_o_torso,
            headRes = R.drawable.chika_o_head,
            headBlinkRes = R.drawable.chika_o_head_blink,
            hijabDrapeRes = R.drawable.chika_o_hijab_drape,
            sunglassesRes = R.drawable.chika_o_sunglasses,
            bagRes = R.drawable.chika_o_bag,
            pelvisPivot = Offset(112f, 352f),
            waistPivot = Offset(114f, 334f),
            headPivot = Offset(126f, 154f),
            hijabPivot = Offset(128f, 162f),
            sunglassesPivot = Offset(126f, 30f),
            leftArmPivot = Offset(58f, 202f),
            bagPivot = Offset(208f, 268f),
            frontHipPivot = Offset(84f, 354f),
            backHipPivot = Offset(138f, 356f),
            frontKneePivot = Offset(92f, 460f),
            backKneePivot = Offset(172f, 464f),
            frontHipBias = 0.0f,
            backHipBias = 0.0f
        )
    }
}

private object MotionCurve {
    fun smoothstep(t: Float): Float {
        val x = t.coerceIn(0f, 1f)
        return x * x * (3f - 2f * x)
    }

    fun easeInOutCubic(t: Float): Float {
        val x = t.coerceIn(0f, 1f)
        return if (x < 0.5f) 4f * x * x * x else 1f - (-2f * x + 2f).let { it * it * it } / 2f
    }

    fun blend(a: Float, b: Float, t: Float): Float = a + (b - a) * smoothstep(t)
}

private data class WalkCycleSample(
    val frontHipDeg: Float,
    val frontKneeDeg: Float,
    val frontLiftPx: Float,
    val backHipDeg: Float,
    val backKneeDeg: Float,
    val backLiftPx: Float,
    val bodyBobPx: Float,
    val hipCounterDeg: Float,
    val armSwingDeg: Float
) {
    val shoulderCounterDeg: Float get() = -hipCounterDeg

    companion object {
        private val ZERO = WalkCycleSample(0f, 0f, 0f, 0f, 0f, 0f, 0f, 0f, 0f)

        // 8 half-stride Richard Williams poses covering a complete left+right 2-step cycle [0..1)
        private val KEYFRAMES = listOf(
            WalkCycleSample(-15.5f, 4.0f, 0f, 15.5f, 14.0f, 0f, 5.0f, 4.0f, 11.0f),     // 0.000 Contact
            WalkCycleSample(-9.0f, 16.0f, 0f, 22.0f, 28.0f, -5f, 13.0f, 2.5f, 7.0f),     // 0.125 Down
            WalkCycleSample(0.5f, 5.0f, 0f, -3.0f, 44.0f, -14f, 2.0f, 0.0f, 0.0f),       // 0.250 Passing
            WalkCycleSample(10.5f, 3.0f, 0f, -13.0f, 22.0f, -6f, -8.0f, -2.5f, -7.0f),   // 0.375 Up
            WalkCycleSample(15.5f, 14.0f, 0f, -15.5f, 4.0f, 0f, 5.0f, -4.0f, -11.0f),    // 0.500 Opp Contact
            WalkCycleSample(22.0f, 28.0f, -5f, -9.0f, 16.0f, 0f, 13.0f, -2.5f, -7.0f),   // 0.625 Opp Down
            WalkCycleSample(-3.0f, 44.0f, -14f, 0.5f, 5.0f, 0f, 2.0f, 0.0f, 0.0f),       // 0.750 Opp Passing
            WalkCycleSample(-13.0f, 22.0f, -6f, 10.5f, 3.0f, 0f, -8.0f, 2.5f, 7.0f)      // 0.875 Opp Up
        )

        fun sample(cyclePhase: Float): WalkCycleSample {
            val wrapped = ((cyclePhase % 1f) + 1f) % 1f
            val scaled = wrapped * KEYFRAMES.size
            val idx0 = scaled.toInt().coerceIn(0, KEYFRAMES.lastIndex)
            val idx1 = (idx0 + 1) % KEYFRAMES.size
            val localT = scaled - idx0
            val a = KEYFRAMES[idx0]
            val b = KEYFRAMES[idx1]
            return WalkCycleSample(
                frontHipDeg = MotionCurve.blend(a.frontHipDeg, b.frontHipDeg, localT),
                frontKneeDeg = MotionCurve.blend(a.frontKneeDeg, b.frontKneeDeg, localT),
                frontLiftPx = MotionCurve.blend(a.frontLiftPx, b.frontLiftPx, localT),
                backHipDeg = MotionCurve.blend(a.backHipDeg, b.backHipDeg, localT),
                backKneeDeg = MotionCurve.blend(a.backKneeDeg, b.backKneeDeg, localT),
                backLiftPx = MotionCurve.blend(a.backLiftPx, b.backLiftPx, localT),
                bodyBobPx = MotionCurve.blend(a.bodyBobPx, b.bodyBobPx, localT),
                hipCounterDeg = MotionCurve.blend(a.hipCounterDeg, b.hipCounterDeg, localT),
                armSwingDeg = MotionCurve.blend(a.armSwingDeg, b.armSwingDeg, localT)
            )
        }

        fun zero(): WalkCycleSample = ZERO
    }
}

private class DampedSpring1D(
    private val stiffness: Float,
    private val damping: Float
) {
    var value: Float = 0f
        private set
    private var velocity: Float = 0f

    fun step(target: Float, dt: Float) {
        if (dt <= 0f) return
        val maxSubStep = 1f / 240f
        var remaining = dt.coerceAtMost(0.05f)
        while (remaining > 0f) {
            val stepDt = minOf(remaining, maxSubStep)
            val force = -stiffness * (value - target) - damping * velocity
            velocity += force * stepDt
            value += velocity * stepDt
            remaining -= stepDt
        }
    }
}

private class ChikaSecondaryEngine {
    private val bagAngle = DampedSpring1D(115f, 8.2f)
    private val hijabAngle = DampedSpring1D(155f, 11.0f)
    private val hijabOffsetX = DampedSpring1D(165f, 12.0f)
    private val glassesOffsetY = DampedSpring1D(235f, 12.8f)
    private val glassesAngle = DampedSpring1D(215f, 12.5f)

    private var blinkTimer = 0f
    private var nextBlinkInterval = Random.nextFloat() * 1.4f + 2.4f
    private var isBlinking = false
    private var blinkProgress = 0f

    var blinkAmount: Float = 0f
        private set

    val bagAngleDeg: Float get() = bagAngle.value
    val hijabAngleDeg: Float get() = hijabAngle.value
    val hijabShiftPx: Float get() = hijabOffsetX.value
    val glassesBobPx: Float get() = glassesOffsetY.value
    val glassesAngleDeg: Float get() = glassesAngle.value

    fun step(
        dt: Float,
        velX: Float,
        accelX: Float,
        bobVel: Float,
        breathWave: Float
    ) {
        val clampedDt = dt.coerceIn(0f, 0.05f)

        val targetBag = (-accelX * 0.055f + velX * 0.018f - bobVel * 0.012f + breathWave * 1.4f).coerceIn(-18f, 18f)
        val targetHijabDeg = (velX * 0.022f - accelX * 0.04f + breathWave * 1.8f).coerceIn(-14f, 14f)
        val targetHijabX = (velX * 0.012f).coerceIn(-8f, 8f)
        val targetGlassesY = (-bobVel * 0.014f + breathWave * 0.6f).coerceIn(-4.5f, 4.5f)
        val targetGlassesDeg = (-accelX * 0.025f).coerceIn(-5f, 5f)

        bagAngle.step(targetBag, clampedDt)
        hijabAngle.step(targetHijabDeg, clampedDt)
        hijabOffsetX.step(targetHijabX, clampedDt)
        glassesOffsetY.step(targetGlassesY, clampedDt)
        glassesAngle.step(targetGlassesDeg, clampedDt)

        blinkTimer += clampedDt
        if (!isBlinking && blinkTimer >= nextBlinkInterval) {
            isBlinking = true
            blinkProgress = 0f
            blinkTimer = 0f
            nextBlinkInterval = Random.nextFloat() * 2.0f + 3.0f
        }
        if (isBlinking) {
            val blinkDuration = 0.15f
            blinkProgress += clampedDt / blinkDuration
            if (blinkProgress >= 1f) {
                isBlinking = false
                blinkAmount = 0f
            } else {
                val tri = if (blinkProgress < 0.45f) blinkProgress / 0.45f else (1f - blinkProgress) / 0.55f
                blinkAmount = MotionCurve.smoothstep(tri)
            }
        }
    }
}

@Composable
fun ChikaMascotDialog(
    mode: ChikaMode,
    onPrimaryAction: () -> Unit,
    onDismiss: () -> Unit
) {
    Dialog(
        onDismissRequest = {},
        properties = DialogProperties(
            usePlatformDefaultWidth = false,
            decorFitsSystemWindows = false,
            dismissOnBackPress = false,
            dismissOnClickOutside = false
        )
    ) {
        val window = (LocalView.current.parent as? DialogWindowProvider)?.window
        LaunchedEffect(window) {
            window?.let {
                WindowCompat.setDecorFitsSystemWindows(it, false)
                it.setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
                it.clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
                it.setDimAmount(0f)
                it.setBackgroundDrawable(ColorDrawable(android.graphics.Color.TRANSPARENT))
            }
        }

        ChikaMascotOverlayContent(
            mode = mode,
            onPrimaryAction = onPrimaryAction,
            onDismiss = onDismiss
        )
    }
}

@Composable
private fun ChikaMascotOverlayContent(
    mode: ChikaMode,
    onPrimaryAction: () -> Unit,
    onDismiss: () -> Unit
) {
    val haptic = LocalHapticFeedback.current
    val spec = if (mode == ChikaMode.CHECKOUT_REMINDER) ChikaRigSpec.REMINDER else ChikaRigSpec.OFFLINE

    var stagePhase by remember { mutableStateOf(StagePhase.WALK_IN) }
    var invokePrimaryAfterExit by remember { mutableStateOf(false) }

    var backdropOpacity by remember { mutableFloatStateOf(0f) }
    var bubbleVisible by remember { mutableStateOf(false) }
    var charX by remember { mutableFloatStateOf(0f) }
    var facingScaleX by remember { mutableFloatStateOf(1f) }
    var pivotHopDp by remember { mutableFloatStateOf(0f) }
    var walkCycle by remember { mutableFloatStateOf(0f) }
    var walkBlend by remember { mutableFloatStateOf(1f) }
    var totalElapsed by remember { mutableFloatStateOf(0f) }

    val secondary = remember { ChikaSecondaryEngine() }
    // Frame tick state so Compose re-reads spring values smoothly each vsync
    var frameTick by remember { mutableFloatStateOf(0f) }

    val density = LocalDensity.current
    val displayHeightDp = 274.dp
    val displayHeightPx = with(density) { displayHeightDp.toPx() }
    val scaleFactor = displayHeightPx / spec.nativeHeight
    val legLengthPx = (576f - 348f) * scaleFactor
    val stepDistancePx = 2f * legLengthPx * sin(Math.toRadians(15.5)).toFloat()

    val triggerDismiss: (Boolean) -> Unit = { invokePrimary ->
        if (stagePhase == StagePhase.PRESENTING) {
            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
            bubbleVisible = false
            invokePrimaryAfterExit = invokePrimary
            stagePhase = StagePhase.TURNING
        }
    }

    BackHandler(enabled = true) {
        if (stagePhase == StagePhase.PRESENTING) {
            triggerDismiss(false)
        }
    }

    BoxWithConstraints(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFF0A1533).copy(alpha = backdropOpacity * 0.48f))
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null
            ) {
                if (stagePhase == StagePhase.PRESENTING) triggerDismiss(false)
            }
    ) {
        val screenWidthPx = with(density) { maxWidth.toPx() }
        val offscreenRightPx = screenWidthPx * 0.72f

        LaunchedEffect(mode, offscreenRightPx) {
            stagePhase = StagePhase.WALK_IN
            charX = offscreenRightPx
            facingScaleX = 1f
            pivotHopDp = 0f
            walkCycle = 0f
            walkBlend = 1f
            bubbleVisible = false
            backdropOpacity = 0f

            var lastNanos = 0L
            var phaseElapsed = 0f
            var prevX = offscreenRightPx
            var prevVelX = 0f
            var prevBob = 0f

            val walkInDuration = 2.05f
            val turnDuration = 0.34f
            val walkOutDuration = 1.65f

            while (stagePhase != StagePhase.DONE) {
                withFrameNanos { nanos ->
                    val dt = if (lastNanos == 0L) 1f / 60f else ((nanos - lastNanos) / 1_000_000_000f).coerceIn(0f, 0.05f)
                    lastNanos = nanos
                    totalElapsed += dt

                    val phaseBefore = stagePhase
                    when (stagePhase) {
                        StagePhase.WALK_IN -> {
                            phaseElapsed += dt
                            backdropOpacity = (totalElapsed / 0.35f).coerceIn(0f, 1f)
                            val p = (phaseElapsed / walkInDuration).coerceIn(0f, 1f)
                            val eased = MotionCurve.easeInOutCubic(p)
                            val newX = offscreenRightPx * (1f - eased)
                            val deltaX = abs(newX - prevX)

                            charX = newX
                            walkCycle += deltaX / maxOf(stepDistancePx * 2f, 1f)
                            walkBlend = if (p > 0.80f) {
                                1f - MotionCurve.smoothstep((p - 0.80f) / 0.20f)
                            } else {
                                1f
                            }

                            if (p >= 1f) {
                                charX = 0f
                                walkBlend = 0f
                                stagePhase = StagePhase.PRESENTING
                                phaseElapsed = 0f
                                bubbleVisible = true
                                haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            }
                        }

                        StagePhase.PRESENTING -> {
                            phaseElapsed = 0f
                            backdropOpacity = 1f
                            charX = 0f
                            walkBlend = 0f
                            facingScaleX = 1f
                            pivotHopDp = 0f
                        }

                        StagePhase.TURNING -> {
                            phaseElapsed += dt
                            val p = (phaseElapsed / turnDuration).coerceIn(0f, 1f)
                            val smooth = MotionCurve.smoothstep(p)
                            facingScaleX = cos(smooth * PI.toFloat())
                            pivotHopDp = -sin(smooth * PI.toFloat()) * 8f
                            walkBlend = smooth * 0.45f

                            if (p >= 1f) {
                                facingScaleX = -1f
                                pivotHopDp = 0f
                                stagePhase = StagePhase.WALK_OUT
                                phaseElapsed = 0f
                            }
                        }

                        StagePhase.WALK_OUT -> {
                            phaseElapsed += dt
                            val p = (phaseElapsed / walkOutDuration).coerceIn(0f, 1f)
                            val eased = MotionCurve.easeInOutCubic(p)
                            val newX = offscreenRightPx * eased
                            val deltaX = abs(newX - prevX)

                            charX = newX
                            walkCycle += deltaX / maxOf(stepDistancePx * 2f, 1f)
                            walkBlend = MotionCurve.smoothstep((p / 0.16f).coerceIn(0f, 1f))
                            backdropOpacity = 1f - MotionCurve.smoothstep(((p - 0.35f) / 0.65f).coerceIn(0f, 1f))

                            if (p >= 1f) {
                                stagePhase = StagePhase.DONE
                            }
                        }

                        StagePhase.DONE -> Unit
                    }

                    if (stagePhase != phaseBefore && stagePhase == StagePhase.TURNING) {
                        phaseElapsed = 0f
                    }

                    val velX = if (dt > 0f) (charX - prevX) / dt else 0f
                    val accelX = if (dt > 0f) (velX - prevVelX) / dt else 0f
                    val sample = if (walkBlend > 0.001f) WalkCycleSample.sample(walkCycle) else WalkCycleSample.zero()
                    val currentBob = sample.bodyBobPx * walkBlend
                    val bobVel = if (dt > 0f) (currentBob - prevBob) / dt else 0f
                    val breathWave = ((sin(totalElapsed * (2f * PI.toFloat() / 3.6f)) + 1f) * 0.5f).let {
                        MotionCurve.smoothstep(it)
                    }

                    secondary.step(
                        dt = dt,
                        velX = velX,
                        accelX = accelX,
                        bobVel = bobVel,
                        breathWave = breathWave
                    )

                    prevX = charX
                    prevVelX = velX
                    prevBob = currentBob
                    frameTick = totalElapsed
                }
            }

            if (invokePrimaryAfterExit) {
                onPrimaryAction()
            } else {
                onDismiss()
            }
        }

        // Read frameTick so animation values update synchronously at display refresh rate
        val tNow = frameTick
        val walkSample = if (walkBlend > 0.001f) WalkCycleSample.sample(walkCycle) else WalkCycleSample.zero()
        val idleBlend = 1f - walkBlend
        val breathWave = MotionCurve.smoothstep((sin(tNow * (2f * PI.toFloat() / 3.6f)) + 1f) * 0.5f)
        val idleHeadRot = sin(tNow * 1.15f) * 1.7f * idleBlend
        val idleHeadShiftPx = sin(tNow * 0.9f) * 0.9f * idleBlend
        val hipCounterDeg = walkSample.hipCounterDeg * walkBlend
        val shoulderCounterDeg = walkSample.shoulderCounterDeg * walkBlend

        val bubbleAlpha by animateFloatAsState(
            targetValue = if (bubbleVisible) 1f else 0f,
            animationSpec = tween(durationMillis = if (bubbleVisible) 320 else 180),
            label = "bubbleAlpha"
        )
        val bubbleScale by animateFloatAsState(
            targetValue = if (bubbleVisible) 1f else 0.93f,
            animationSpec = tween(durationMillis = if (bubbleVisible) 340 else 180),
            label = "bubbleScale"
        )
        val bubbleOffsetY by animateFloatAsState(
            targetValue = if (bubbleVisible) 0f else 18f,
            animationSpec = tween(durationMillis = if (bubbleVisible) 340 else 180),
            label = "bubbleOffsetY"
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding(),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Bottom
        ) {
            Spacer(Modifier.weight(1f))

            // 1. Speech bubble card + triangle tail above Chika
            if (bubbleAlpha > 0.01f) {
                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    modifier = Modifier
                        .padding(horizontal = 20.dp)
                        .graphicsLayer {
                            alpha = bubbleAlpha
                            scaleX = bubbleScale
                            scaleY = bubbleScale
                            translationY = with(density) { bubbleOffsetY.dp.toPx() }
                        }
                        .clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = null
                        ) { /* absorb clicks on card */ }
                ) {
                    ChikaSpeechBubbleCard(
                        mode = mode,
                        onPrimaryClick = {
                            if (mode.shouldExitOnPrimary) {
                                triggerDismiss(true)
                            } else {
                                haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                onPrimaryAction()
                            }
                        },
                        onCloseClick = { triggerDismiss(false) }
                    )

                    SpeechTailTriangle(
                        color = DS.colors.surface,
                        modifier = Modifier
                            .offset(x = 14.dp, y = (-1).dp)
                            .size(width = 22.dp, height = 12.dp)
                    )
                }

                Spacer(Modifier.height(2.dp))
            }

            // 2. Live2D Mascot Stage
            ChikaStageBox(
                mode = mode,
                spec = spec,
                displayHeightDp = displayHeightDp,
                charXPx = charX,
                facingScaleX = facingScaleX,
                pivotHopDp = pivotHopDp,
                stagePhase = stagePhase,
                walkSample = walkSample,
                walkBlend = walkBlend,
                breathWave = breathWave,
                hipCounterDeg = hipCounterDeg,
                shoulderCounterDeg = shoulderCounterDeg,
                headRotDeg = idleHeadRot,
                idleHeadShiftPx = idleHeadShiftPx,
                secondary = secondary,
                totalElapsed = tNow,
                onTapCharacter = { triggerDismiss(mode.shouldExitOnPrimary) }
            )

            Spacer(Modifier.height(10.dp))
        }
    }
}

@Composable
private fun ChikaSpeechBubbleCard(
    mode: ChikaMode,
    onPrimaryClick: () -> Unit,
    onCloseClick: () -> Unit
) {
    val c = DS.colors
    val isOffline = mode == ChikaMode.OFFLINE
    val ctaColors = if (isOffline) {
        listOf(Color(0xFFFF3860), Color(0xFFD91E48))
    } else {
        listOf(Color(0xFF0A84FF), Color(0xFF0055D4))
    }

    Surface(
        modifier = Modifier
            .widthIn(max = 340.dp)
            .fillMaxWidth()
            .shadow(20.dp, RoundedCornerShape(24.dp), spotColor = Color.Black.copy(alpha = 0.22f)),
        shape = RoundedCornerShape(24.dp),
        color = c.surface,
        border = androidx.compose.foundation.BorderStroke(
            0.8.dp,
            if (c.isDark) c.border else Color.White.copy(alpha = 0.55f)
        )
    ) {
        Column(
            modifier = Modifier.padding(horizontal = 18.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(mode.badgeBg)
                        .border(0.8.dp, mode.badgeColor.copy(alpha = 0.24f), RoundedCornerShape(999.dp))
                        .padding(horizontal = 10.dp, vertical = 4.dp)
                ) {
                    Text(
                        text = mode.roleTag,
                        fontSize = 10.sp,
                        fontWeight = FontWeight.Bold,
                        letterSpacing = 0.8.sp,
                        color = mode.badgeColor
                    )
                }

                Box(
                    modifier = Modifier
                        .size(28.dp)
                        .clip(CircleShape)
                        .background(c.surfaceMuted)
                        .clickable(onClick = onCloseClick),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Close,
                        contentDescription = "Tutup",
                        tint = c.inkSecondary,
                        modifier = Modifier.size(16.dp)
                    )
                }
            }

            Text(
                text = mode.headline,
                fontSize = 17.sp,
                fontWeight = FontWeight.Bold,
                lineHeight = 22.sp,
                letterSpacing = (-0.25).sp,
                color = c.ink
            )

            Text(
                text = mode.message,
                fontSize = 13.5.sp,
                lineHeight = 19.sp,
                color = c.inkSecondary
            )

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 2.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                Button(
                    onClick = onPrimaryClick,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(48.dp)
                        .shadow(10.dp, RoundedCornerShape(24.dp), spotColor = ctaColors.first().copy(alpha = 0.42f)),
                    shape = RoundedCornerShape(24.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = Color.Transparent),
                    contentPadding = PaddingValues()
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .background(Brush.horizontalGradient(ctaColors)),
                        contentAlignment = Alignment.Center
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Icon(
                                imageVector = if (isOffline) Icons.Rounded.Refresh else Icons.Rounded.TouchApp,
                                contentDescription = null,
                                tint = Color.White,
                                modifier = Modifier.size(17.dp)
                            )
                            Text(
                                text = mode.primaryButtonTitle,
                                fontSize = 14.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = Color.White
                            )
                        }
                    }
                }

                TextButton(
                    onClick = onCloseClick,
                    modifier = Modifier.height(34.dp),
                    contentPadding = PaddingValues(horizontal = 16.dp, vertical = 2.dp)
                ) {
                    Text(
                        text = mode.secondaryButtonTitle,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = c.inkSecondary
                    )
                }
            }
        }
    }
}

@Composable
private fun SpeechTailTriangle(
    color: Color,
    modifier: Modifier = Modifier
) {
    Canvas(modifier = modifier) {
        val path = Path().apply {
            moveTo(0f, 0f)
            lineTo(size.width, 0f)
            lineTo(size.width * 0.5f, size.height)
            close()
        }
        drawPath(path = path, color = color)
    }
}

@Composable
private fun ChikaStageBox(
    mode: ChikaMode,
    spec: ChikaRigSpec,
    displayHeightDp: Dp,
    charXPx: Float,
    facingScaleX: Float,
    pivotHopDp: Float,
    stagePhase: StagePhase,
    walkSample: WalkCycleSample,
    walkBlend: Float,
    breathWave: Float,
    hipCounterDeg: Float,
    shoulderCounterDeg: Float,
    headRotDeg: Float,
    idleHeadShiftPx: Float,
    secondary: ChikaSecondaryEngine,
    totalElapsed: Float,
    onTapCharacter: () -> Unit
) {
    val density = LocalDensity.current
    val scale = with(density) { displayHeightDp.toPx() } / spec.nativeHeight
    val displayWidthDp = displayHeightDp * (spec.nativeWidth / spec.nativeHeight)

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(displayHeightDp + 16.dp),
        contentAlignment = Alignment.BottomCenter
    ) {
        // Ground contact shadow aligned underneath Chika's heels
        val bobNorm = (walkSample.bodyBobPx * walkBlend).coerceIn(-12f, 16f)
        val shadowScale = (1f - abs(bobNorm) * 0.008f).coerceIn(0.84f, 1f)
        Canvas(
            modifier = Modifier
                .size(width = 122.dp, height = 18.dp)
                .graphicsLayer {
                    translationX = charXPx
                    scaleX = shadowScale
                    scaleY = shadowScale
                }
        ) {
            drawOval(
                brush = Brush.radialGradient(
                    colors = listOf(Color.Black.copy(alpha = 0.34f), Color.Transparent),
                    center = Offset(size.width * 0.5f, size.height * 0.5f),
                    radius = size.width * 0.5f
                )
            )
        }

        // Trailing stride sparkles while walking in / walking out
        if (stagePhase == StagePhase.WALK_IN || stagePhase == StagePhase.WALK_OUT) {
            val sparklePulse = ((sin(totalElapsed * 7.5f) + 1f) * 0.5f)
            Icon(
                imageVector = Icons.Rounded.AutoAwesome,
                contentDescription = null,
                tint = Color(0xFFFFD84D).copy(alpha = 0.55f + sparklePulse * 0.45f),
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(bottom = 26.dp)
                    .size(18.dp)
                    .graphicsLayer {
                        translationX = charXPx + with(density) { (44.dp * facingScaleX).toPx() }
                        rotationZ = totalElapsed * 90f
                    }
            )
        }

        // Articulated 2D puppet + floating status badge
        Box(
            modifier = Modifier
                .padding(bottom = 6.dp)
                .graphicsLayer {
                    translationX = charXPx
                    translationY = with(density) { pivotHopDp.dp.toPx() }
                }
                .clickable(
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null,
                    onClick = onTapCharacter
                ),
            contentAlignment = Alignment.Center
        ) {
            Box(
                modifier = Modifier.graphicsLayer {
                    scaleX = facingScaleX
                }
            ) {
                ChikaLive2DPuppet(
                    spec = spec,
                    displayWidthDp = displayWidthDp,
                    displayHeightDp = displayHeightDp,
                    scale = scale,
                    walkSample = walkSample,
                    walkBlend = walkBlend,
                    breathWave = breathWave,
                    hipCounterDeg = hipCounterDeg,
                    shoulderCounterDeg = shoulderCounterDeg,
                    headRotDeg = headRotDeg,
                    idleHeadShiftPx = idleHeadShiftPx,
                    secondary = secondary
                )
            }

            if (stagePhase == StagePhase.PRESENTING) {
                val badgeBob = sin(totalElapsed * 2.6f) * 4.dp.value
                val isOffline = mode == ChikaMode.OFFLINE
                Box(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .offset(x = 12.dp, y = (16f + badgeBob).dp)
                ) {
                    Box(
                        modifier = Modifier
                            .size(40.dp)
                            .shadow(8.dp, CircleShape, spotColor = mode.badgeColor.copy(alpha = 0.3f))
                            .clip(CircleShape)
                            .background(mode.badgeBg)
                            .border(1.2.dp, mode.badgeColor.copy(alpha = 0.4f), CircleShape),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(
                            imageVector = if (isOffline) Icons.Rounded.WifiOff else Icons.Rounded.Alarm,
                            contentDescription = null,
                            tint = mode.badgeColor,
                            modifier = Modifier.size(20.dp)
                        )
                    }
                    Icon(
                        imageVector = Icons.Rounded.AutoAwesome,
                        contentDescription = null,
                        tint = Color(0xFFFFD84D),
                        modifier = Modifier
                            .align(Alignment.TopEnd)
                            .offset(x = 6.dp, y = (-6).dp)
                            .size(15.dp)
                    )
                }
            }
        }
    }
}

@Composable
private fun ChikaLive2DPuppet(
    spec: ChikaRigSpec,
    displayWidthDp: Dp,
    displayHeightDp: Dp,
    scale: Float,
    walkSample: WalkCycleSample,
    walkBlend: Float,
    breathWave: Float,
    hipCounterDeg: Float,
    shoulderCounterDeg: Float,
    headRotDeg: Float,
    idleHeadShiftPx: Float,
    secondary: ChikaSecondaryEngine
) {
    val density = LocalDensity.current.density
    val idleBlend = 1f - walkBlend

    val walkBobPx = (walkSample.bodyBobPx * walkBlend) * scale
    val breathLiftPx = (-breathWave * 3.0f * idleBlend) * scale
    val upperBodyY = walkBobPx + breathLiftPx

    val breathScaleY = 1f + breathWave * 0.016f * idleBlend
    val breathScaleX = 1f + breathWave * 0.006f * idleBlend

    val frontHipDeg = (walkSample.frontHipDeg + spec.frontHipBias) * walkBlend
    val frontKneeDeg = walkSample.frontKneeDeg * walkBlend
    val frontLiftPx = (walkSample.frontLiftPx * walkBlend) * scale

    val backHipDeg = (walkSample.backHipDeg + spec.backHipBias) * walkBlend
    val backKneeDeg = walkSample.backKneeDeg * walkBlend
    val backLiftPx = (walkSample.backLiftPx * walkBlend) * scale

    val armDeg = (walkSample.armSwingDeg * walkBlend) + (-breathWave * 1.4f * idleBlend)

    val puppetCamDistance = 12f * density

    Box(modifier = Modifier.size(displayWidthDp, displayHeightDp)) {
        // 1. LOWER BODY ASSEMBLY: ±4° counter-rotating pelvis
        Box(
            modifier = Modifier
                .fillMaxSize()
                .graphicsLayer {
                    transformOrigin = spec.origin(spec.pelvisPivot)
                    rotationZ = hipCounterDeg
                    rotationY = hipCounterDeg * 1.4f
                    cameraDistance = puppetCamDistance
                    translationY = walkBobPx * 0.45f
                }
        ) {
            // Back leg (thigh + calf)
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .graphicsLayer {
                        transformOrigin = spec.origin(spec.backHipPivot)
                        rotationZ = backHipDeg
                        translationY = backLiftPx
                    }
            ) {
                PuppetLayer(spec.backThighRes, displayWidthDp, displayHeightDp)
                PuppetLayer(
                    spec.backCalfRes,
                    displayWidthDp,
                    displayHeightDp,
                    modifier = Modifier.graphicsLayer {
                        transformOrigin = spec.origin(spec.backKneePivot)
                        rotationZ = backKneeDeg
                    }
                )
            }

            // Front leg (thigh + calf)
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .graphicsLayer {
                        transformOrigin = spec.origin(spec.frontHipPivot)
                        rotationZ = frontHipDeg
                        translationY = frontLiftPx
                    }
            ) {
                PuppetLayer(spec.frontThighRes, displayWidthDp, displayHeightDp)
                PuppetLayer(
                    spec.frontCalfRes,
                    displayWidthDp,
                    displayHeightDp,
                    modifier = Modifier.graphicsLayer {
                        transformOrigin = spec.origin(spec.frontKneePivot)
                        rotationZ = frontKneeDeg
                    }
                )
            }
        }

        // 2. UPPER BODY ASSEMBLY: ∓4° counter-rotating shoulders + breathing + spring accessories
        Box(
            modifier = Modifier
                .fillMaxSize()
                .graphicsLayer {
                    transformOrigin = spec.origin(spec.waistPivot)
                    rotationZ = shoulderCounterDeg
                    rotationY = shoulderCounterDeg * 1.4f
                    cameraDistance = puppetCamDistance
                    translationY = upperBodyY
                }
        ) {
            // Leading arm
            PuppetLayer(
                spec.leftArmRes,
                displayWidthDp,
                displayHeightDp,
                modifier = Modifier.graphicsLayer {
                    transformOrigin = spec.origin(spec.leftArmPivot)
                    rotationZ = armDeg
                }
            )

            // Torso with gentle breathing expansion
            PuppetLayer(
                spec.torsoRes,
                displayWidthDp,
                displayHeightDp,
                modifier = Modifier.graphicsLayer {
                    transformOrigin = spec.origin(spec.waistPivot)
                    scaleX = breathScaleX
                    scaleY = breathScaleY
                }
            )

            // Head assembly (Face + blink + spring hijab drape + spring designer sunglasses)
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .graphicsLayer {
                        transformOrigin = spec.origin(spec.headPivot)
                        rotationZ = headRotDeg
                        translationX = idleHeadShiftPx * scale
                        translationY = breathLiftPx * 0.4f
                    }
            ) {
                PuppetLayer(spec.headRes, displayWidthDp, displayHeightDp)

                if (secondary.blinkAmount > 0.01f) {
                    PuppetLayer(
                        spec.headBlinkRes,
                        displayWidthDp,
                        displayHeightDp,
                        modifier = Modifier.graphicsLayer {
                            alpha = secondary.blinkAmount
                        }
                    )
                }

                PuppetLayer(
                    spec.hijabDrapeRes,
                    displayWidthDp,
                    displayHeightDp,
                    modifier = Modifier.graphicsLayer {
                        transformOrigin = spec.origin(spec.hijabPivot)
                        rotationZ = secondary.hijabAngleDeg
                        translationX = secondary.hijabShiftPx * scale
                    }
                )

                PuppetLayer(
                    spec.sunglassesRes,
                    displayWidthDp,
                    displayHeightDp,
                    modifier = Modifier.graphicsLayer {
                        transformOrigin = spec.origin(spec.sunglassesPivot)
                        rotationZ = secondary.glassesAngleDeg
                        translationY = secondary.glassesBobPx * scale
                    }
                )
            }

            // Gucci luxury bag swinging via damped 1D pendulum spring
            PuppetLayer(
                spec.bagRes,
                displayWidthDp,
                displayHeightDp,
                modifier = Modifier.graphicsLayer {
                    transformOrigin = spec.origin(spec.bagPivot)
                    rotationZ = secondary.bagAngleDeg
                }
            )
        }
    }
}

@Composable
private fun PuppetLayer(
    @DrawableRes resId: Int,
    width: Dp,
    height: Dp,
    modifier: Modifier = Modifier
) {
    Image(
        painter = painterResource(resId),
        contentDescription = null,
        contentScale = ContentScale.FillBounds,
        modifier = modifier.size(width, height)
    )
}
