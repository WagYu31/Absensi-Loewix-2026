package com.gravittitech.absensiloewix.ui.theme

import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

@Immutable
data class LoewixColors(
    val isDark: Boolean,
    val canvas: Color,
    val canvasPure: Color,
    val surface: Color,
    val surfaceMuted: Color,
    val border: Color,
    val ink: Color,
    val inkSecondary: Color,
    val inkTertiary: Color,
    val cerulean: Color,
    val ceruleanBright: Color,
    val ceruleanDeep: Color,
    val ceruleanTint: Color,
    val emerald: Color,
    val emeraldCardTop: Color,
    val emeraldCardBottom: Color,
    val emeraldTint: Color,
    val champagne: Color,
    val indigo: Color,
    val indigoTint: Color,
    val warning: Color,
    val warningTint: Color,
    val danger: Color,
    val dangerTint: Color
)

val LightLoewixColors = LoewixColors(
    isDark = false,
    canvas = Color(0xFFF7FAFF),
    canvasPure = Color(0xFFFFFFFF),
    surface = Color(0xFFFFFFFF),
    surfaceMuted = Color(0xFFF1F6FD),
    border = Color(0xFFE3ECF8),
    ink = Color(0xFF0B1B33),
    inkSecondary = Color(0xFF51647E),
    inkTertiary = Color(0xFF8C9CB3),
    cerulean = Color(0xFF1882F5),
    ceruleanBright = Color(0xFF35A7FF),
    ceruleanDeep = Color(0xFF0E67D8),
    ceruleanTint = Color(0xFFEBF5FF),
    emerald = Color(0xFF0FB87E),
    emeraldCardTop = Color(0xFF26E2A3),
    emeraldCardBottom = Color(0xFF09B382),
    emeraldTint = Color(0xFFE8FBF4),
    champagne = Color(0xFFE6FFF5),
    indigo = Color(0xFF4F6BFF),
    indigoTint = Color(0xFFEEF2FF),
    warning = Color(0xFFF59E0B),
    warningTint = Color(0xFFFFFBEB),
    danger = Color(0xFFF43F5E),
    dangerTint = Color(0xFFFFF1F2)
)

val DarkLoewixColors = LoewixColors(
    isDark = true,
    canvas = Color(0xFF0C121D),
    canvasPure = Color(0xFF0C121D),
    surface = Color(0xFF151E2D),
    surfaceMuted = Color(0xFF1E293B),
    border = Color(0xFF263449),
    ink = Color(0xFFF8FAFC),
    inkSecondary = Color(0xFF9FB0C8),
    inkTertiary = Color(0xFF64748B),
    cerulean = Color(0xFF4EA7FF),
    ceruleanBright = Color(0xFF35A7FF),
    ceruleanDeep = Color(0xFF0E67D8),
    ceruleanTint = Color(0xFF142A45),
    emerald = Color(0xFF34D399),
    emeraldCardTop = Color(0xFF26E2A3),
    emeraldCardBottom = Color(0xFF09B382),
    emeraldTint = Color(0xFF0F2D24),
    champagne = Color(0xFFE6FFF5),
    indigo = Color(0xFF818CF8),
    indigoTint = Color(0xFF1D2240),
    warning = Color(0xFFFBBF24),
    warningTint = Color(0xFF2F2411),
    danger = Color(0xFFFB7185),
    dangerTint = Color(0xFF311820)
)

val LocalLoewixColors = staticCompositionLocalOf { LightLoewixColors }
