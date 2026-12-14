package com.gravittitech.absensiloewix.ui.theme

import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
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
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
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
        modifier = modifier.fillMaxWidth(),
        shape = RoundedCornerShape(radius),
        color = backgroundColor,
        border = BorderStroke(0.8.dp, c.border),
        shadowElevation = if (c.isDark) 0.dp else 1.dp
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
                Icon(Icons.Rounded.Person, contentDescription = null, tint = c.inkTertiary, modifier = Modifier.size(size * 0.4f))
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
            .size(width = 28.dp, height = 24.dp)
            .clip(RoundedCornerShape(6.dp))
            .background(
                Brush.linearGradient(
                    listOf(Color(0xE0D4FBF0), Color(0xEBB8F0FF))
                )
            ),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text = "L",
            fontSize = 14.sp,
            fontWeight = FontWeight.Black,
            color = Color(0xFF047857)
        )
    }
}

@Composable
fun EMVSmartChip() {
    Surface(
        modifier = Modifier.size(width = 36.dp, height = 26.dp),
        shape = RoundedCornerShape(6.dp),
        color = Color.Transparent,
        border = BorderStroke(0.75.dp, Color.White.copy(alpha = 0.72f))
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.linearGradient(
                        listOf(Color(0xFFF3F6FA), Color(0xFFD6E0EC), Color(0xFFEDF2F8))
                    )
                )
        ) {
            Canvas(modifier = Modifier.fillMaxSize()) {
                val lineColor = Color(0xFF64748B).copy(alpha = 0.42f)
                drawLine(lineColor, Offset(0f, size.height * 0.34f), Offset(size.width * 0.35f, size.height * 0.34f), 1.4f)
                drawLine(lineColor, Offset(0f, size.height * 0.66f), Offset(size.width * 0.35f, size.height * 0.66f), 1.4f)
                drawLine(lineColor, Offset(size.width * 0.65f, size.height * 0.34f), Offset(size.width, size.height * 0.34f), 1.4f)
                drawLine(lineColor, Offset(size.width * 0.65f, size.height * 0.66f), Offset(size.width, size.height * 0.66f), 1.4f)
                drawLine(lineColor, Offset(size.width * 0.35f, 0f), Offset(size.width * 0.35f, size.height), 1.4f)
                drawLine(lineColor, Offset(size.width * 0.65f, 0f), Offset(size.width * 0.65f, size.height), 1.4f)
            }
        }
    }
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
    LoewixCard(padding = 10.dp, radius = 22.dp) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Box(
                modifier = Modifier
                    .size(38.dp)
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
                    fontSize = 16.sp,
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
                    .size(38.dp)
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
