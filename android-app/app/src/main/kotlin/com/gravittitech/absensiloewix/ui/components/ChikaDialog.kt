package com.gravittitech.absensiloewix.ui.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.gravittitech.absensiloewix.R
import com.gravittitech.absensiloewix.ui.theme.DS
import com.gravittitech.absensiloewix.ui.theme.LoewixPrimaryButton

enum class ChikaMode {
    OFFLINE,
    CHECKOUT_REMINDER
}

@Composable
fun ChikaMascotDialog(
    mode: ChikaMode,
    onPrimaryAction: () -> Unit,
    onDismiss: () -> Unit
) {
    val c = DS.colors
    val isOffline = mode == ChikaMode.OFFLINE
    val badgeColor = if (isOffline) c.danger else c.cerulean
    val badgeBg = if (isOffline) c.dangerTint else c.ceruleanTint
    val tag = if (isOffline) "PERINGATAN JARINGAN" else "PENGINGAT PRESENSI"
    val headline = if (isOffline) "Eits, Sinyalnya Lagi Ngambek Nih!" else "Hayo, Jangan Kabur Dulu Bestie!"
    val message = if (isOffline) {
        "Internet kamu lagi putus atau kurang stabil nih. Cek Wi-Fi atau paket data dulu ya biar presensi kamu aman dan nggak gagal kebaca."
    } else {
        "Udah waktunya pulang nih, tapi kamu belum Absen Pulang lho. Yuk absen dulu sebelum cabut biar kehadiran hari ini lengkap~"
    }
    val primaryText = if (isOffline) "Coba Hubungkan Lagi" else "Absen Pulang Sekarang"
    val secondaryText = if (isOffline) "Tutup" else "Ingatkan Nanti"
    val drawable = if (isOffline) R.drawable.chika_offline else R.drawable.chika_reminder

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Surface(
            modifier = Modifier
                .padding(horizontal = 24.dp)
                .widthIn(max = 360.dp)
                .fillMaxWidth(),
            shape = RoundedCornerShape(26.dp),
            color = c.surface,
            border = BorderStroke(1.dp, c.border),
            shadowElevation = 18.dp
        ) {
            Column(
                modifier = Modifier.padding(22.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Surface(shape = CircleShape, color = badgeBg) {
                    Row(
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 5.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Box(
                            modifier = Modifier
                                .size(6.dp)
                                .clip(CircleShape)
                                .background(badgeColor)
                        )
                        Text(tag, fontSize = 10.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.sp, color = badgeColor)
                    }
                }

                Image(
                    painter = painterResource(drawable),
                    contentDescription = "Asisten Loewix",
                    modifier = Modifier
                        .size(132.dp)
                        .clip(RoundedCornerShape(20.dp))
                        .background(badgeBg.copy(alpha = 0.55f)),
                    contentScale = ContentScale.Fit
                )

                Text(
                    text = headline,
                    fontSize = 18.5.sp,
                    fontWeight = FontWeight.Bold,
                    color = c.ink,
                    textAlign = TextAlign.Center
                )
                Text(
                    text = message,
                    fontSize = 13.5.sp,
                    color = c.inkSecondary,
                    textAlign = TextAlign.Center,
                    lineHeight = 19.sp
                )

                Spacer(Modifier.height(2.dp))

                LoewixPrimaryButton(
                    text = primaryText,
                    onClick = onPrimaryAction,
                    icon = if (isOffline) Icons.Rounded.WifiOff else Icons.Rounded.CameraAlt
                )

                OutlinedButton(
                    onClick = onDismiss,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(46.dp),
                    shape = RoundedCornerShape(14.dp),
                    border = BorderStroke(1.dp, c.border)
                ) {
                    Text(secondaryText, fontWeight = FontWeight.SemiBold, color = c.inkSecondary)
                }
            }
        }
    }
}
