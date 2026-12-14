package com.gravittitech.absensiloewix.ui.theme

import androidx.compose.material3.Typography
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.sp

private fun cleanSans(
    weight: FontWeight = FontWeight.Normal,
    size: TextUnit = 14.sp
) = TextStyle(
    fontFamily = FontFamily.SansSerif,
    fontWeight = weight,
    fontSize = size,
    lineHeight = TextUnit.Unspecified,
    letterSpacing = 0.sp,
    platformStyle = PlatformTextStyle(includeFontPadding = false)
)

// Crisp Apple/SF-like sans-serif typography without bloated M3 24.sp lineHeight inheritance
val Typography = Typography(
    displayLarge = cleanSans(FontWeight.Bold, 34.sp),
    headlineMedium = cleanSans(FontWeight.Bold, 26.sp),
    titleLarge = cleanSans(FontWeight.Bold, 20.sp),
    titleMedium = cleanSans(FontWeight.SemiBold, 16.sp),
    bodyLarge = cleanSans(FontWeight.Normal, 15.sp),
    bodyMedium = cleanSans(FontWeight.Normal, 13.sp),
    bodySmall = cleanSans(FontWeight.Normal, 11.5.sp),
    labelLarge = cleanSans(FontWeight.SemiBold, 14.sp),
    labelMedium = cleanSans(FontWeight.SemiBold, 12.sp),
    labelSmall = cleanSans(FontWeight.Bold, 10.sp)
)
