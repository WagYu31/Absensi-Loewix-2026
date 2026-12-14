package com.gravittitech.absensiloewix.ui.theme

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Error
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.path
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.SubcomposeAsyncImage
import com.gravittitech.absensiloewix.R
import com.gravittitech.absensiloewix.core.FormatHelper

@Composable
fun LoewixWordmark(
    modifier: Modifier = Modifier,
    height: Dp = 24.dp,
    forceDarkBackground: Boolean = false
) {
    val c = DS.colors
    val res = if (forceDarkBackground || c.isDark) R.drawable.loewix_wordmark_dark else R.drawable.loewix_wordmark_light
    Image(
        painter = painterResource(id = res),
        contentDescription = "Loewix",
        modifier = modifier.height(height),
        contentScale = ContentScale.FillHeight
    )
}

@Composable
fun LoewixCard(
    modifier: Modifier = Modifier,
    padding: Dp = 16.dp,
    radius: Dp = 18.dp,
    backgroundColor: Color = DS.colors.surface,
    content: @Composable ColumnScope.() -> Unit
) {
    val c = DS.colors
    Surface(
        modifier = modifier
            .fillMaxWidth()
            .shadow(
                elevation = if (c.isDark) 0.dp else 6.dp,
                shape = RoundedCornerShape(radius),
                ambientColor = Color(0xFF1864C8),
                spotColor = Color(0xFF1864C8)
            ),
        shape = RoundedCornerShape(radius),
        color = backgroundColor,
        border = BorderStroke(0.8.dp, c.border)
    ) {
        Column(modifier = Modifier.padding(padding), content = content)
    }
}

@Composable
fun LoewixSectionHeader(
    title: String,
    dotColor: Color = DS.colors.cerulean,
    trailingText: String? = null,
    onTrailingClick: (() -> Unit)? = null
) {
    val c = DS.colors
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 2.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .width(4.dp)
                .height(14.dp)
                .clip(CircleShape)
                .background(dotColor)
        )
        Spacer(Modifier.width(7.dp))
        Text(
            text = title,
            fontSize = 15.sp,
            fontWeight = FontWeight.Bold,
            color = c.ink,
            modifier = Modifier.weight(1f)
        )
        if (trailingText != null) {
            if (onTrailingClick != null) {
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(8.dp))
                        .clickable { onTrailingClick() }
                        .padding(horizontal = 4.dp, vertical = 2.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = trailingText,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = c.cerulean
                    )
                    Icon(
                        imageVector = Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                        contentDescription = null,
                        tint = c.cerulean,
                        modifier = Modifier.size(16.dp)
                    )
                }
            } else {
                Text(
                    text = trailingText,
                    fontSize = 12.5.sp,
                    fontWeight = FontWeight.Medium,
                    color = c.inkSecondary
                )
            }
        }
    }
}

enum class NoticeTone { INFO, SUCCESS, WARNING, ERROR }

@Composable
fun InlineNotice(
    text: String,
    tone: NoticeTone = NoticeTone.INFO,
    modifier: Modifier = Modifier
) {
    val c = DS.colors
    val (accent, tintBg, icon) = when (tone) {
        NoticeTone.INFO -> Triple(c.cerulean, c.ceruleanTint, Icons.Rounded.Info)
        NoticeTone.SUCCESS -> Triple(c.emerald, c.emeraldTint, Icons.Rounded.CheckCircle)
        NoticeTone.WARNING -> Triple(c.warning, c.warningTint, Icons.Rounded.Warning)
        NoticeTone.ERROR -> Triple(c.danger, c.dangerTint, Icons.Rounded.Error)
    }
    Surface(
        modifier = modifier.fillMaxWidth(),
        shape = RoundedCornerShape(14.dp),
        color = tintBg,
        border = BorderStroke(0.8.dp, accent.copy(alpha = 0.28f))
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp),
            verticalAlignment = Alignment.Top,
            horizontalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = accent,
                modifier = Modifier
                    .padding(top = 1.dp)
                    .size(18.dp)
            )
            Text(
                text = text,
                fontSize = 13.5.sp,
                fontWeight = FontWeight.Medium,
                color = c.ink,
                lineHeight = 19.sp
            )
        }
    }
}

@Composable
fun EmptyStateView(
    icon: ImageVector,
    title: String,
    message: String,
    tint: Color = DS.colors.cerulean,
    modifier: Modifier = Modifier
) {
    val c = DS.colors
    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(vertical = 36.dp, horizontal = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Box(
            modifier = Modifier
                .size(58.dp)
                .clip(CircleShape)
                .background(tint.copy(alpha = 0.12f)),
            contentAlignment = Alignment.Center
        ) {
            Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(26.dp))
        }
        Text(title, fontSize = 16.sp, fontWeight = FontWeight.Bold, color = c.ink)
        Text(
            message,
            fontSize = 13.5.sp,
            color = c.inkSecondary,
            textAlign = TextAlign.Center
        )
    }
}

@Composable
fun EmployeeAvatar(
    photoUrl: String?,
    initials: String,
    size: Dp = 44.dp,
    ringColor: Color = DS.colors.cerulean
) {
    val c = DS.colors
    Box(
        modifier = Modifier
            .size(size)
            .clip(CircleShape)
            .background(c.ceruleanTint)
            .border(1.5.dp, ringColor.copy(alpha = 0.45f), CircleShape),
        contentAlignment = Alignment.Center
    ) {
        if (!photoUrl.isNullOrBlank()) {
            SubcomposeAsyncImage(
                model = photoUrl,
                contentDescription = initials,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
                loading = {
                    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        Text(initials, fontSize = (size.value * 0.34f).sp, fontWeight = FontWeight.Bold, color = c.cerulean)
                    }
                },
                error = {
                    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        Text(initials, fontSize = (size.value * 0.34f).sp, fontWeight = FontWeight.Bold, color = c.cerulean)
                    }
                }
            )
        } else {
            Text(
                text = initials,
                fontSize = (size.value * 0.34f).sp,
                fontWeight = FontWeight.Bold,
                color = c.cerulean
            )
        }
    }
}

@Composable
fun FaceThumbnail(
    urlString: String?,
    size: Dp = 46.dp,
    cornerRadius: Dp = 12.dp
) {
    val c = DS.colors
    Surface(
        modifier = Modifier.size(size),
        shape = RoundedCornerShape(cornerRadius),
        color = c.surfaceMuted,
        border = BorderStroke(0.8.dp, c.border)
    ) {
        if (!urlString.isNullOrBlank()) {
            SubcomposeAsyncImage(
                model = urlString,
                contentDescription = "Foto presensi",
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
                loading = {
                    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator(strokeWidth = 2.dp, modifier = Modifier.size(16.dp))
                    }
                },
                error = {
                    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        Icon(Icons.Rounded.Person, contentDescription = null, tint = c.inkTertiary, modifier = Modifier.size(size * 0.4f))
                    }
                }
            )
        } else {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Icon(Icons.Rounded.Schedule, contentDescription = null, tint = c.inkTertiary, modifier = Modifier.size(size * 0.42f))
            }
        }
    }
}

@Composable
fun StatusPill(
    text: String,
    textColor: Color,
    backgroundColor: Color
) {
    Surface(
        shape = CircleShape,
        color = backgroundColor
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 9.dp, vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(5.dp)
        ) {
            Box(
                modifier = Modifier
                    .size(5.5.dp)
                    .clip(CircleShape)
                    .background(textColor)
            )
            Text(
                text = text,
                fontSize = 11.sp,
                fontWeight = FontWeight.Bold,
                color = textColor,
                maxLines = 1
            )
        }
    }
}

@Composable
fun VerificationBadge(verif: String) {
    val c = DS.colors
    when (verif.trim().lowercase()) {
        "yes" -> StatusPill("Terverifikasi", c.emerald, c.emeraldTint)
        "pending" -> StatusPill("Menunggu", c.warning, c.warningTint)
        "rejected", "no" -> StatusPill("Ditolak", c.danger, c.dangerTint)
        else -> StatusPill(verif.ifEmpty { "-" }, c.inkSecondary, c.surfaceMuted)
    }
}

@Composable
fun WorkflowStatusBadge(status: String) {
    val c = DS.colors
    when (status.trim().lowercase()) {
        "yes", "approved", "disetujui" -> StatusPill("Disetujui", c.emerald, c.emeraldTint)
        "pending", "waiting" -> StatusPill("Menunggu", c.warning, c.warningTint)
        "rejected", "ditolak", "no" -> StatusPill("Ditolak", c.danger, c.dangerTint)
        else -> StatusPill(status.ifEmpty { "-" }, c.inkSecondary, c.surfaceMuted)
    }
}

@Composable
fun LoewixPrimaryButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    isEmerald: Boolean = false,
    icon: ImageVector? = null
) {
    val c = DS.colors
    val colors = if (isEmerald) listOf(Color(0xFF19CD8E), c.emerald) else listOf(c.ceruleanBright, c.ceruleanDeep)
    Button(
        onClick = onClick,
        enabled = enabled,
        modifier = modifier
            .fillMaxWidth()
            .height(52.dp),
        shape = RoundedCornerShape(15.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = Color.Transparent,
            disabledContainerColor = c.surfaceMuted
        ),
        contentPadding = PaddingValues(0.dp)
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    brush = if (enabled) Brush.horizontalGradient(colors) else Brush.horizontalGradient(listOf(c.surfaceMuted, c.surfaceMuted)),
                    shape = RoundedCornerShape(15.dp)
                ),
            contentAlignment = Alignment.Center
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (icon != null) {
                    Icon(icon, contentDescription = null, tint = if (enabled) Color.White else c.inkTertiary, modifier = Modifier.size(19.dp))
                }
                Text(
                    text = text,
                    fontSize = 15.5.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (enabled) Color.White else c.inkTertiary
                )
            }
        }
    }
}

@Composable
fun LoewixProgressRing(
    progress: Double,
    color: Color,
    size: Dp = 86.dp,
    strokeWidth: Dp = 9.dp
) {
    val track = DS.colors.surfaceMuted
    val clamped = progress.coerceIn(0.0, 1.0).toFloat()
    val animated by animateFloatAsState(
        targetValue = clamped,
        animationSpec = spring(stiffness = Spring.StiffnessLow),
        label = "ringProgress"
    )
    Canvas(modifier = Modifier.size(size)) {
        val stroke = strokeWidth.toPx()
        val inset = stroke / 2f
        val arcSize = Size(this.size.width - stroke, this.size.height - stroke)
        drawArc(
            color = track,
            startAngle = -90f,
            sweepAngle = 360f,
            useCenter = false,
            topLeft = Offset(inset, inset),
            size = arcSize,
            style = Stroke(width = stroke, cap = StrokeCap.Round)
        )
        drawArc(
            color = color,
            startAngle = -90f,
            sweepAngle = 360f * animated,
            useCenter = false,
            topLeft = Offset(inset, inset),
            size = arcSize,
            style = Stroke(width = stroke, cap = StrokeCap.Round)
        )
    }
}

@Composable
fun ShiftTimelineBar(
    schedule: String,
    masukJam: String?,
    pulangJam: String?
) {
    val c = DS.colors
    val hasMasuk = !masukJam.isNullOrBlank()
    val hasPulang = !pulangJam.isNullOrBlank()
    val (startLabel, endLabel) = FormatHelper.shiftEndpoints(schedule)
    val fraction = FormatHelper.shiftTimelineFraction(schedule, masukJam, hasPulang)

    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(14.dp),
            contentAlignment = Alignment.CenterStart
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(7.dp)
                    .clip(CircleShape)
                    .background(c.surfaceMuted)
            )
            if (fraction > 0f) {
                val fillColors = if (hasMasuk && hasPulang) {
                    listOf(Color(0xFF26E2A3), c.emerald)
                } else {
                    listOf(c.ceruleanBright, c.cerulean)
                }
                Box(
                    modifier = Modifier
                        .fillMaxWidth(fraction)
                        .height(7.dp)
                        .clip(CircleShape)
                        .background(Brush.horizontalGradient(fillColors))
                )
            }
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Box(
                    modifier = Modifier
                        .size(13.dp)
                        .clip(CircleShape)
                        .background(if (hasMasuk) (if (hasPulang) c.emerald else c.cerulean) else c.surface)
                        .border(2.dp, if (hasMasuk) c.surface else c.border, CircleShape)
                )
                Box(
                    modifier = Modifier
                        .size(13.dp)
                        .clip(CircleShape)
                        .background(if (hasPulang) c.emerald else c.surface)
                        .border(2.dp, if (hasPulang) c.surface else c.border, CircleShape)
                )
            }
        }

        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(
                text = if (hasMasuk) "Masuk ${FormatHelper.shortTime(masukJam)}" else "Jadwal $startLabel",
                fontSize = 11.5.sp,
                fontWeight = if (hasMasuk) FontWeight.SemiBold else FontWeight.Normal,
                color = if (hasMasuk) c.ink else c.inkTertiary
            )
            Text(
                text = if (hasPulang) "Pulang ${FormatHelper.shortTime(pulangJam)}" else "Target $endLabel",
                fontSize = 11.5.sp,
                fontWeight = if (hasPulang) FontWeight.SemiBold else FontWeight.Normal,
                color = if (hasPulang) c.ink else c.inkTertiary
            )
        }
    }
}

@Composable
fun FintechBrandGlyph() {
    Box(
        modifier = Modifier
            .size(width = 30.dp, height = 25.dp)
            .shadow(2.dp, RoundedCornerShape(8.dp), ambientColor = Color(0xFF047857), spotColor = Color(0xFF047857))
            .clip(RoundedCornerShape(8.dp))
            .background(
                Brush.linearGradient(
                    listOf(Color(0xFFF6FFFC), Color(0xFFD2FAEE), Color(0xFFB8F0FF))
                )
            ),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text = "L",
            fontSize = 14.5.sp,
            fontWeight = FontWeight.Black,
            color = Color(0xFF047857)
        )
    }
}

@Composable
fun EMVSmartChip() {
    Surface(
        modifier = Modifier
            .size(width = 42.dp, height = 30.dp)
            .shadow(2.dp, RoundedCornerShape(7.dp), ambientColor = Color(0xFF065F46), spotColor = Color(0xFF065F46)),
        shape = RoundedCornerShape(7.dp),
        color = Color.Transparent,
        border = BorderStroke(0.75.dp, Color.White.copy(alpha = 0.78f))
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.linearGradient(
                        listOf(Color(0xFFF5F8FC), Color(0xFFD6E1EE), Color(0xFFEFF4FA))
                    )
                )
        ) {
            Canvas(modifier = Modifier.fillMaxSize()) {
                val lineColor = Color(0xFF64748B).copy(alpha = 0.44f)
                drawLine(lineColor, Offset(0f, size.height * 0.34f), Offset(size.width * 0.34f, size.height * 0.34f), 1.4f)
                drawLine(lineColor, Offset(0f, size.height * 0.66f), Offset(size.width * 0.34f, size.height * 0.66f), 1.4f)
                drawLine(lineColor, Offset(size.width * 0.66f, size.height * 0.34f), Offset(size.width, size.height * 0.34f), 1.4f)
                drawLine(lineColor, Offset(size.width * 0.66f, size.height * 0.66f), Offset(size.width, size.height * 0.66f), 1.4f)
                drawLine(lineColor, Offset(size.width * 0.5f, 0f), Offset(size.width * 0.5f, size.height * 0.25f), 1.4f)
                drawLine(lineColor, Offset(size.width * 0.5f, size.height * 0.75f), Offset(size.width * 0.5f, size.height), 1.4f)
                drawRoundRect(
                    color = lineColor,
                    topLeft = Offset(size.width * 0.34f, size.height * 0.25f),
                    size = Size(size.width * 0.32f, size.height * 0.50f),
                    cornerRadius = CornerRadius(4f, 4f),
                    style = Stroke(width = 1.4f)
                )
            }
        }
    }
}

@Composable
fun OpticalRingsPattern(
    color: Color = Color.White,
    alpha: Float = 0.12f,
    modifier: Modifier = Modifier
) {
    Canvas(modifier = modifier) {
        val center = Offset(size.width * 0.88f, size.height * 0.22f)
        listOf(0.28f, 0.46f, 0.66f, 0.88f).forEachIndexed { i, factor ->
            drawCircle(
                color = color.copy(alpha = (alpha * (1f - i * 0.16f)).coerceAtLeast(0.02f)),
                radius = size.maxDimension * factor,
                center = center,
                style = Stroke(width = 1.6f)
            )
        }
    }
}

@Composable
fun BrightFintechCardSurface(
    modifier: Modifier = Modifier,
    cornerRadius: Dp = 24.dp,
    content: @Composable BoxScope.() -> Unit
) {
    val c = DS.colors
    val shape = RoundedCornerShape(cornerRadius)
    Surface(
        modifier = modifier
            .fillMaxWidth()
            .shadow(
                elevation = if (c.isDark) 6.dp else 14.dp,
                shape = shape,
                ambientColor = Color(0xFF10C990),
                spotColor = Color(0xFF10C990)
            ),
        shape = shape,
        color = Color.Transparent,
        border = BorderStroke(
            width = 1.dp,
            brush = Brush.linearGradient(listOf(Color.White.copy(alpha = 0.55f), Color.White.copy(alpha = 0.16f)))
        )
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .background(
                    Brush.linearGradient(
                        listOf(Color(0xFF2FE4AC), Color(0xFF14CC94), Color(0xFF09AA7E)),
                        start = Offset(0f, 0f),
                        end = Offset(920f, 620f)
                    )
                )
        ) {
            Box(
                modifier = Modifier
                    .matchParentSize()
                    .background(
                        Brush.radialGradient(
                            colors = listOf(Color(0xFFA8FFE6).copy(alpha = 0.44f), Color.Transparent),
                            center = Offset(780f, 90f),
                            radius = 650f
                        )
                    )
            )
            Box(
                modifier = Modifier
                    .matchParentSize()
                    .background(
                        Brush.radialGradient(
                            colors = listOf(Color(0xFF35D8FA).copy(alpha = 0.24f), Color.Transparent),
                            center = Offset(860f, 520f),
                            radius = 520f
                        )
                    )
            )
            Box(
                modifier = Modifier
                    .matchParentSize()
                    .background(
                        Brush.radialGradient(
                            colors = listOf(Color.White.copy(alpha = 0.16f), Color.Transparent),
                            center = Offset(100f, 60f),
                            radius = 420f
                        )
                    )
            )
            content()
        }
    }
}

@Composable
fun SkeletonBlock(
    modifier: Modifier = Modifier,
    cornerRadius: Dp = 14.dp
) {
    val c = DS.colors
    val pulse = rememberInfiniteTransition(label = "skeleton")
    val alpha by pulse.animateFloat(
        initialValue = 0.45f,
        targetValue = 0.85f,
        animationSpec = infiniteRepeatable(tween(800), RepeatMode.Reverse),
        label = "alpha"
    )
    Box(
        modifier = modifier
            .clip(RoundedCornerShape(cornerRadius))
            .background(c.surfaceMuted.copy(alpha = alpha))
    )
}

@Composable
fun DualCircleCardMark(size: Dp = 25.dp) {
    Row(horizontalArrangement = Arrangement.spacedBy((-size * 0.36f))) {
        Box(
            modifier = Modifier
                .size(size)
                .clip(CircleShape)
                .background(Color(0xFFFF3B30))
        )
        Box(
            modifier = Modifier
                .size(size)
                .clip(CircleShape)
                .background(Color(0xE6FFAC00))
        )
    }
}

@Composable
fun StepperBarCard(
    title: String,
    subtitle: String? = null,
    accentColor: Color = DS.colors.cerulean,
    tintColor: Color = DS.colors.ceruleanTint,
    onPrevious: () -> Unit,
    onNext: () -> Unit
) {
    val c = DS.colors
    LoewixCard(padding = 8.dp, radius = 22.dp) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Box(
                modifier = Modifier
                    .size(36.dp)
                    .clip(CircleShape)
                    .background(tintColor)
                    .clickable { onPrevious() },
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.AutoMirrored.Rounded.KeyboardArrowLeft, contentDescription = "Sebelumnya", tint = accentColor)
            }
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text(
                    text = title,
                    fontSize = 15.5.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.ink,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                if (!subtitle.isNullOrBlank()) {
                    Text(
                        text = subtitle,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Medium,
                        color = c.inkTertiary
                    )
                }
            }
            Box(
                modifier = Modifier
                    .size(36.dp)
                    .clip(CircleShape)
                    .background(tintColor)
                    .clickable { onNext() },
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = "Berikutnya", tint = accentColor)
            }
        }
    }
}

object LoewixIcons {
    private val black = SolidColor(Color.Black)

    val CameraViewfinder: ImageVector by lazy {
        ImageVector.Builder("CameraViewfinder", 24.dp, 24.dp, 24f, 24f).apply {
            // 4 rounded corner brackets
            path(stroke = black, strokeLineWidth = 1.9f, strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round) {
                moveTo(3.5f, 7.5f); lineTo(3.5f, 5.2f); quadTo(3.5f, 3.5f, 5.2f, 3.5f); lineTo(7.5f, 3.5f)
                moveTo(16.5f, 3.5f); lineTo(18.8f, 3.5f); quadTo(20.5f, 3.5f, 20.5f, 5.2f); lineTo(20.5f, 7.5f)
                moveTo(20.5f, 16.5f); lineTo(20.5f, 18.8f); quadTo(20.5f, 20.5f, 18.8f, 20.5f); lineTo(16.5f, 20.5f)
                moveTo(7.5f, 20.5f); lineTo(5.2f, 20.5f); quadTo(3.5f, 20.5f, 3.5f, 18.8f); lineTo(3.5f, 16.5f)
            }
            // Camera silhouette with circular lens cutout
            path(fill = black, pathFillType = PathFillType.EvenOdd) {
                moveTo(9.4f, 7.3f)
                lineTo(14.6f, 7.3f)
                lineTo(15.6f, 8.8f)
                lineTo(17.1f, 8.8f)
                quadTo(18.4f, 8.8f, 18.4f, 10.1f)
                lineTo(18.4f, 15.6f)
                quadTo(18.4f, 16.9f, 17.1f, 16.9f)
                lineTo(6.9f, 16.9f)
                quadTo(5.6f, 16.9f, 5.6f, 15.6f)
                lineTo(5.6f, 10.1f)
                quadTo(5.6f, 8.8f, 6.9f, 8.8f)
                lineTo(8.4f, 8.8f)
                close()
                // Center circular lens cutout
                moveTo(12f, 10.3f)
                arcTo(2.4f, 2.4f, 0f, isMoreThanHalf = true, isPositiveArc = false, 12f, 15.1f)
                arcTo(2.4f, 2.4f, 0f, isMoreThanHalf = true, isPositiveArc = false, 12f, 10.3f)
                close()
            }
        }.build()
    }

    val CalendarClock: ImageVector by lazy {
        ImageVector.Builder("CalendarClock", 24.dp, 24.dp, 24f, 24f).apply {
            // Top rings
            path(stroke = black, strokeLineWidth = 2.0f, strokeLineCap = StrokeCap.Round) {
                moveTo(7.5f, 2.8f); lineTo(7.5f, 5.2f)
                moveTo(15.5f, 2.8f); lineTo(15.5f, 5.2f)
            }
            // Calendar rounded card with header band & date grid cutouts
            path(fill = black, pathFillType = PathFillType.EvenOdd) {
                moveTo(4.2f, 4.6f)
                lineTo(18.8f, 4.6f)
                quadTo(20.6f, 4.6f, 20.6f, 6.4f)
                lineTo(20.6f, 12.6f)
                arcTo(5.3f, 5.3f, 0f, isMoreThanHalf = false, isPositiveArc = false, 12.2f, 19.6f)
                lineTo(4.2f, 19.6f)
                quadTo(2.4f, 19.6f, 2.4f, 17.8f)
                lineTo(2.4f, 6.4f)
                quadTo(2.4f, 4.6f, 4.2f, 4.6f)
                close()
                // Clear inner dots representing date grid
                moveTo(6.2f, 10.0f); arcTo(1.1f, 1.1f, 0f, true, false, 6.2f, 12.2f); arcTo(1.1f, 1.1f, 0f, true, false, 6.2f, 10.0f); close()
                moveTo(10.6f, 10.0f); arcTo(1.1f, 1.1f, 0f, true, false, 10.6f, 12.2f); arcTo(1.1f, 1.1f, 0f, true, false, 10.6f, 10.0f); close()
                moveTo(6.2f, 14.3f); arcTo(1.1f, 1.1f, 0f, true, false, 6.2f, 16.5f); arcTo(1.1f, 1.1f, 0f, true, false, 6.2f, 14.3f); close()
                moveTo(10.6f, 14.3f); arcTo(1.1f, 1.1f, 0f, true, false, 10.6f, 16.5f); arcTo(1.1f, 1.1f, 0f, true, false, 10.6f, 14.3f); close()
            }
            // Clock badge ring
            path(fill = black, pathFillType = PathFillType.EvenOdd) {
                moveTo(17.5f, 13.0f)
                arcTo(4.5f, 4.5f, 0f, true, true, 17.49f, 13.0f)
                close()
                moveTo(17.5f, 14.5f)
                arcTo(3.0f, 3.0f, 0f, true, false, 17.51f, 14.5f)
                close()
            }
            path(stroke = black, strokeLineWidth = 1.6f, strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round) {
                moveTo(17.5f, 15.6f); lineTo(17.5f, 17.6f); lineTo(19.0f, 18.4f)
            }
        }.build()
    }

    val CalendarPlus: ImageVector by lazy {
        ImageVector.Builder("CalendarPlus", 24.dp, 24.dp, 24f, 24f).apply {
            path(stroke = black, strokeLineWidth = 1.9f, strokeLineCap = StrokeCap.Round) {
                moveTo(7.5f, 2.8f); lineTo(7.5f, 5.2f)
                moveTo(15.5f, 2.8f); lineTo(15.5f, 5.2f)
            }
            path(fill = black, pathFillType = PathFillType.EvenOdd) {
                moveTo(4.2f, 4.6f)
                lineTo(18.8f, 4.6f)
                quadTo(20.6f, 4.6f, 20.6f, 6.4f)
                lineTo(20.6f, 12.6f)
                arcTo(5.3f, 5.3f, 0f, false, false, 12.2f, 19.6f)
                lineTo(4.2f, 19.6f)
                quadTo(2.4f, 19.6f, 2.4f, 17.8f)
                lineTo(2.4f, 6.4f)
                quadTo(2.4f, 4.6f, 4.2f, 4.6f)
                close()
                moveTo(5.0f, 9.2f)
                lineTo(18.0f, 9.2f)
                lineTo(18.0f, 17.4f)
                lineTo(5.0f, 17.4f)
                close()
            }
            // Grid squares inside calendar
            path(fill = black) {
                moveTo(6.6f, 11.0f); lineTo(9.0f, 11.0f); lineTo(9.0f, 13.0f); lineTo(6.6f, 13.0f); close()
                moveTo(10.5f, 11.0f); lineTo(12.9f, 11.0f); lineTo(12.9f, 13.0f); lineTo(10.5f, 13.0f); close()
                moveTo(6.6f, 14.3f); lineTo(9.0f, 14.3f); lineTo(9.0f, 16.3f); lineTo(6.6f, 16.3f); close()
            }
            // Plus badge at bottom-right
            path(stroke = black, strokeLineWidth = 2.0f, strokeLineCap = StrokeCap.Round) {
                moveTo(17.5f, 14.4f); lineTo(17.5f, 20.2f)
                moveTo(14.6f, 17.3f); lineTo(20.4f, 17.3f)
            }
        }.build()
    }

    val Banknote: ImageVector by lazy {
        ImageVector.Builder("Banknote", 24.dp, 24.dp, 24f, 24f).apply {
            path(fill = black, pathFillType = PathFillType.EvenOdd) {
                moveTo(4.0f, 5.8f)
                lineTo(20.0f, 5.8f)
                quadTo(22.0f, 5.8f, 22.0f, 7.8f)
                lineTo(22.0f, 16.2f)
                quadTo(22.0f, 18.2f, 20.0f, 18.2f)
                lineTo(4.0f, 18.2f)
                quadTo(2.0f, 18.2f, 2.0f, 16.2f)
                lineTo(2.0f, 7.8f)
                quadTo(2.0f, 5.8f, 4.0f, 5.8f)
                close()
                // Inner rectangular frame cutout
                moveTo(4.4f, 7.8f)
                lineTo(19.6f, 7.8f)
                quadTo(20.1f, 7.8f, 20.1f, 8.3f)
                lineTo(20.1f, 15.7f)
                quadTo(20.1f, 16.2f, 19.6f, 16.2f)
                lineTo(4.4f, 16.2f)
                quadTo(3.9f, 16.2f, 3.9f, 15.7f)
                lineTo(3.9f, 8.3f)
                quadTo(3.9f, 7.8f, 4.4f, 7.8f)
                close()
            }
            // Center oval coin + flanking corner dots
            path(fill = black) {
                moveTo(12f, 9.4f); arcTo(2.6f, 2.6f, 0f, true, false, 12f, 14.6f); arcTo(2.6f, 2.6f, 0f, true, false, 12f, 9.4f); close()
                moveTo(6.2f, 11.2f); arcTo(0.85f, 0.85f, 0f, true, false, 6.2f, 12.9f); arcTo(0.85f, 0.85f, 0f, true, false, 6.2f, 11.2f); close()
                moveTo(17.8f, 11.2f); arcTo(0.85f, 0.85f, 0f, true, false, 17.8f, 12.9f); arcTo(0.85f, 0.85f, 0f, true, false, 17.8f, 11.2f); close()
            }
        }.build()
    }

    val ContactlessWave: ImageVector by lazy {
        ImageVector.Builder("ContactlessWave", 24.dp, 24.dp, 24f, 24f).apply {
            path(stroke = black, strokeLineWidth = 2.0f, strokeLineCap = StrokeCap.Round) {
                moveTo(6.8f, 9.2f); quadTo(9.2f, 12.0f, 6.8f, 14.8f)
                moveTo(10.6f, 6.8f); quadTo(14.0f, 12.0f, 10.6f, 17.2f)
                moveTo(14.4f, 4.5f); quadTo(18.8f, 12.0f, 14.4f, 19.5f)
            }
        }.build()
    }
}
