package com.gravittitech.absensiloewix.ui.theme

import android.app.Activity
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.SideEffect
import androidx.compose.ui.platform.LocalView
import androidx.core.view.WindowCompat
import com.gravittitech.absensiloewix.core.AppThemeMode

object DS {
    val colors: LoewixColors
        @Composable get() = LocalLoewixColors.current
}

@Composable
fun AbsensiLoewixTheme(
    themeMode: AppThemeMode = AppThemeMode.LIGHT,
    content: @Composable () -> Unit
) {
    val darkTheme = when (themeMode) {
        AppThemeMode.LIGHT -> false
        AppThemeMode.DARK -> true
        AppThemeMode.SYSTEM -> isSystemInDarkTheme()
    }
    val loewixColors = if (darkTheme) DarkLoewixColors else LightLoewixColors
    val m3Scheme = if (darkTheme) {
        darkColorScheme(
            primary = loewixColors.cerulean,
            secondary = loewixColors.emerald,
            background = loewixColors.canvas,
            surface = loewixColors.surface,
            onPrimary = loewixColors.ink,
            onBackground = loewixColors.ink,
            onSurface = loewixColors.ink,
            outline = loewixColors.border,
            error = loewixColors.danger
        )
    } else {
        lightColorScheme(
            primary = loewixColors.cerulean,
            secondary = loewixColors.emerald,
            background = loewixColors.canvas,
            surface = loewixColors.surface,
            onPrimary = loewixColors.canvasPure,
            onBackground = loewixColors.ink,
            onSurface = loewixColors.ink,
            outline = loewixColors.border,
            error = loewixColors.danger
        )
    }

    val view = LocalView.current
    if (!view.isInEditMode) {
        SideEffect {
            val window = (view.context as? Activity)?.window
            if (window != null) {
                WindowCompat.getInsetsController(window, view).apply {
                    isAppearanceLightStatusBars = !darkTheme
                    isAppearanceLightNavigationBars = !darkTheme
                }
            }
        }
    }

    CompositionLocalProvider(LocalLoewixColors provides loewixColors) {
        MaterialTheme(
            colorScheme = m3Scheme,
            typography = Typography,
            content = content
        )
    }
}
