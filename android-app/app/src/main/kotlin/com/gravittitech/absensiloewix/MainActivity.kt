package com.gravittitech.absensiloewix

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.TextButton
import androidx.compose.ui.platform.LocalContext
import com.gravittitech.absensiloewix.data.APIClient
import com.gravittitech.absensiloewix.models.AndroidUpdateInfo
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AccountCircle
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import com.gravittitech.absensiloewix.core.AppThemeMode
import com.gravittitech.absensiloewix.data.AuthStore
import com.gravittitech.absensiloewix.data.NetworkMonitor
import com.gravittitech.absensiloewix.ui.components.ChikaMascotDialog
import com.gravittitech.absensiloewix.ui.components.ChikaMode
import com.gravittitech.absensiloewix.ui.screens.AnnouncementsScreen
import com.gravittitech.absensiloewix.ui.screens.AttendanceScreen
import com.gravittitech.absensiloewix.ui.screens.BiometricLockScreen
import com.gravittitech.absensiloewix.ui.screens.CalendarWorkScreen
import com.gravittitech.absensiloewix.ui.screens.CashbonScreen
import com.gravittitech.absensiloewix.ui.screens.DashboardScreen
import com.gravittitech.absensiloewix.ui.screens.HistoryScreen
import com.gravittitech.absensiloewix.ui.screens.LeaveScreen
import com.gravittitech.absensiloewix.ui.screens.LoginScreen
import com.gravittitech.absensiloewix.ui.screens.MinimalSplashOverlay
import com.gravittitech.absensiloewix.ui.screens.PayslipScreen
import com.gravittitech.absensiloewix.ui.screens.PerformanceScreen
import com.gravittitech.absensiloewix.ui.screens.ProfileScreen
import com.gravittitech.absensiloewix.ui.screens.ServiceRoute
import com.gravittitech.absensiloewix.ui.screens.ServicesHubScreen
import com.gravittitech.absensiloewix.ui.theme.AbsensiLoewixTheme
import com.gravittitech.absensiloewix.ui.theme.DS
import com.gravittitech.absensiloewix.ui.theme.LoewixIcons
import kotlinx.coroutines.delay

class MainActivity : FragmentActivity() {

    private lateinit var authStore: AuthStore
    private lateinit var networkMonitor: NetworkMonitor

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()

        authStore = AuthStore(applicationContext)
        networkMonitor = NetworkMonitor(applicationContext)

        setContent {
            val themeMode by authStore.themeMode.collectAsState()
            val token by authStore.token.collectAsState()
            val employee by authStore.employee.collectAsState()
            val isChecking by authStore.isCheckingSession.collectAsState()
            val isBioLocked by authStore.isBiometricLocked.collectAsState()
            val showOfflineMascot by networkMonitor.showOfflineMascot.collectAsState()
            val isConnected by networkMonitor.isConnected.collectAsState()

            var showSplash by remember { mutableStateOf(true) }
            var splashExiting by remember { mutableStateOf(false) }
            var splashRunKey by remember { mutableIntStateOf(0) }
            var bioUnlockFailed by remember { mutableStateOf(false) }
            var showCheckoutMascot by remember { mutableStateOf(false) }
            var availableUpdate by remember { mutableStateOf<AndroidUpdateInfo?>(null) }

            LaunchedEffect(Unit) {
                val info = APIClient(applicationContext).fetchAndroidUpdateInfo()
                if (info != null && info.fileAvailable && info.versionCode > BuildConfig.VERSION_CODE) {
                    availableUpdate = info
                }
            }

            LaunchedEffect(splashRunKey) {
                splashExiting = false
                showSplash = true
                delay(760L)
                while (authStore.isCheckingSession.value) {
                    delay(40L)
                }
                splashExiting = true
                delay(420L)
                showSplash = false
            }

            val effectiveTheme = if (showSplash) AppThemeMode.LIGHT else themeMode

            AbsensiLoewixTheme(themeMode = effectiveTheme) {
                Box(modifier = Modifier.fillMaxSize()) {
                    if (!isChecking) {
                        val isAuth = token != null && employee != null
                        when {
                            !isAuth -> LoginScreen(authStore = authStore, networkMonitor = networkMonitor)
                            isBioLocked -> BiometricLockScreen(
                                onRequestBiometrics = {
                                    promptDeviceBiometrics { ok ->
                                        if (ok) {
                                            bioUnlockFailed = false
                                            authStore.unlockBiometricsSuccess()
                                        } else {
                                            bioUnlockFailed = true
                                        }
                                    }
                                },
                                unlockFailed = bioUnlockFailed
                            )
                            else -> MainAppScaffold(
                                authStore = authStore,
                                networkMonitor = networkMonitor,
                                onPreviewSplash = { splashRunKey++ },
                                showCheckoutMascot = showCheckoutMascot,
                                onPreviewCheckoutMascot = { showCheckoutMascot = true },
                                onDismissCheckoutMascot = { showCheckoutMascot = false }
                            )
                        }
                    }

                    AnimatedVisibility(
                        visible = showSplash,
                        enter = fadeIn(tween(100)),
                        exit = fadeOut(tween(240))
                    ) {
                        MinimalSplashOverlay(isExiting = splashExiting)
                    }

                    if (!showSplash && showOfflineMascot) {
                        ChikaMascotDialog(
                            mode = ChikaMode.OFFLINE,
                            onPrimaryAction = {
                                val ok = networkMonitor.recheckConnection()
                                if (ok && isConnected) networkMonitor.dismissOfflineMascot()
                            },
                            onDismiss = { networkMonitor.dismissOfflineMascot() }
                        )
                    }

                    val pendingUpdate = availableUpdate
                    if (!showSplash && !showOfflineMascot && pendingUpdate != null) {
                        val ctx = LocalContext.current
                        val isForce = BuildConfig.VERSION_CODE < pendingUpdate.minRequiredCode
                        AlertDialog(
                            onDismissRequest = { if (!isForce) availableUpdate = null },
                            title = {
                                Text(
                                    text = "Pembaruan Tersedia (v${pendingUpdate.versionName})",
                                    fontWeight = FontWeight.Bold
                                )
                            },
                            text = {
                                Text(
                                    text = pendingUpdate.changelog.ifBlank {
                                        "Versi terbaru Absensi Loewix sudah tersedia di server. Silakan unduh dan install agar tetap lancar."
                                    }
                                )
                            },
                            confirmButton = {
                                Button(onClick = {
                                    val targetUrl = pendingUpdate.landingUrl.ifBlank { pendingUpdate.apkUrl }
                                    if (targetUrl.isNotBlank()) {
                                        runCatching {
                                            ctx.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(targetUrl)))
                                        }
                                    }
                                    if (!isForce) availableUpdate = null
                                }) {
                                    Text("Download Update")
                                }
                            },
                            dismissButton = if (isForce) null else {
                                {
                                    TextButton(onClick = { availableUpdate = null }) {
                                        Text("Nanti")
                                    }
                                }
                            }
                        )
                    }
                }
            }
        }
    }

    private fun promptDeviceBiometrics(onResult: (Boolean) -> Unit) {
        val manager = BiometricManager.from(this)
        val authenticators = BiometricManager.Authenticators.BIOMETRIC_WEAK or BiometricManager.Authenticators.DEVICE_CREDENTIAL
        if (manager.canAuthenticate(authenticators) != BiometricManager.BIOMETRIC_SUCCESS) {
            onResult(true)
            return
        }
        val executor = ContextCompat.getMainExecutor(this)
        val prompt = BiometricPrompt(
            this,
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                    onResult(true)
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    onResult(false)
                }

                override fun onAuthenticationFailed() {
                    // user can retry inside prompt
                }
            }
        )
        val info = BiometricPrompt.PromptInfo.Builder()
            .setTitle("Buka Kunci Absensi Loewix")
            .setSubtitle("Verifikasi identitas Anda untuk melanjutkan")
            .setAllowedAuthenticators(authenticators)
            .build()
        prompt.authenticate(info)
    }
}

private enum class MainTab(val label: String, val icon: ImageVector) {
    DASHBOARD("Beranda", Icons.Rounded.Home),
    ATTENDANCE("Presensi", LoewixIcons.CameraViewfinder),
    SERVICES("Layanan", Icons.Rounded.GridView),
    HISTORY("Riwayat", LoewixIcons.CalendarClock),
    PROFILE("Profil", Icons.Rounded.AccountCircle)
}

@Composable
private fun MainAppScaffold(
    authStore: AuthStore,
    networkMonitor: NetworkMonitor,
    onPreviewSplash: () -> Unit,
    showCheckoutMascot: Boolean,
    onPreviewCheckoutMascot: () -> Unit,
    onDismissCheckoutMascot: () -> Unit
) {
    val c = DS.colors
    var selectedTab by remember { mutableStateOf(MainTab.DASHBOARD) }
    var activeServiceRoute by remember { mutableStateOf<ServiceRoute?>(null) }

    BackHandler(enabled = activeServiceRoute != null || selectedTab != MainTab.DASHBOARD) {
        if (activeServiceRoute != null) {
            activeServiceRoute = null
        } else {
            selectedTab = MainTab.DASHBOARD
        }
    }

    Crossfade(
        targetState = activeServiceRoute,
        animationSpec = tween(220),
        label = "serviceNavFade"
    ) { route ->
        if (route != null) {
            when (route) {
                ServiceRoute.PAYSLIP -> PayslipScreen(authStore) { activeServiceRoute = null }
                ServiceRoute.LEAVE -> LeaveScreen(authStore) { activeServiceRoute = null }
                ServiceRoute.CASHBON -> CashbonScreen(authStore) { activeServiceRoute = null }
                ServiceRoute.CALENDAR -> CalendarWorkScreen(authStore) { activeServiceRoute = null }
                ServiceRoute.PERFORMANCE -> PerformanceScreen(authStore) { activeServiceRoute = null }
                ServiceRoute.ANNOUNCEMENTS -> AnnouncementsScreen(authStore) { activeServiceRoute = null }
            }
        } else {
            Box(modifier = Modifier.fillMaxSize()) {
                Box(modifier = Modifier.fillMaxSize()) {
                    Crossfade(
                        targetState = selectedTab,
                        animationSpec = tween(180),
                        label = "tabFade"
                    ) { tab ->
                        when (tab) {
                            MainTab.DASHBOARD -> DashboardScreen(
                                authStore = authStore,
                                networkMonitor = networkMonitor,
                                onOpenAttendance = { selectedTab = MainTab.ATTENDANCE },
                                onNavigateService = { activeServiceRoute = it }
                            )
                            MainTab.ATTENDANCE -> AttendanceScreen(authStore, networkMonitor)
                            MainTab.SERVICES -> ServicesHubScreen { activeServiceRoute = it }
                            MainTab.HISTORY -> HistoryScreen(authStore)
                            MainTab.PROFILE -> ProfileScreen(
                                authStore = authStore,
                                networkMonitor = networkMonitor,
                                onPreviewSplash = onPreviewSplash,
                                onPreviewCheckoutMascot = onPreviewCheckoutMascot
                            )
                        }
                    }
                }

                // Floating Glass Capsule Bottom Bar with spring-sliding active pill matching iOS
                val inactiveTabColor = if (c.isDark) c.inkSecondary else Color(0xFF181C24)
                val activePillColor = if (c.isDark) c.ceruleanTint.copy(alpha = 0.94f) else Color(0xFFE9EEF5)
                Surface(
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .navigationBarsPadding()
                        .padding(horizontal = 14.dp, vertical = 10.dp)
                        .fillMaxWidth()
                        .shadow(
                            elevation = if (c.isDark) 8.dp else 14.dp,
                            shape = RoundedCornerShape(32.dp),
                            ambientColor = Color(0xFF0E3A78),
                            spotColor = Color(0xFF0E3A78)
                        ),
                    shape = RoundedCornerShape(32.dp),
                    color = c.surface.copy(alpha = if (c.isDark) 0.94f else 0.96f),
                    border = BorderStroke(0.85.dp, if (c.isDark) c.border else Color.White)
                ) {
                    BoxWithConstraints(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 5.dp, vertical = 4.dp)
                    ) {
                        val tabs = MainTab.entries
                        val slotWidth = maxWidth / tabs.size
                        val pillOffset by animateDpAsState(
                            targetValue = slotWidth * selectedTab.ordinal,
                            animationSpec = spring(dampingRatio = 0.80f, stiffness = Spring.StiffnessMediumLow),
                            label = "tabIndicatorSlide"
                        )
                        Surface(
                            modifier = Modifier
                                .offset(x = pillOffset)
                                .width(slotWidth)
                                .height(48.dp),
                            shape = RoundedCornerShape(24.dp),
                            color = activePillColor
                        ) {}

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            tabs.forEach { tab ->
                                val active = selectedTab == tab
                                Column(
                                    modifier = Modifier
                                        .weight(1f)
                                        .height(48.dp)
                                        .clip(RoundedCornerShape(24.dp))
                                        .clickable { selectedTab = tab },
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.Center
                                ) {
                                    Icon(
                                        imageVector = tab.icon,
                                        contentDescription = tab.label,
                                        tint = if (active) c.cerulean else inactiveTabColor,
                                        modifier = Modifier.size(21.dp)
                                    )
                                    Text(
                                        text = tab.label,
                                        fontSize = 10.sp,
                                        fontWeight = if (active) FontWeight.SemiBold else FontWeight.Medium,
                                        color = if (active) c.cerulean else inactiveTabColor,
                                        maxLines = 1
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showCheckoutMascot) {
        ChikaMascotDialog(
            mode = ChikaMode.CHECKOUT_REMINDER,
            onPrimaryAction = {
                onDismissCheckoutMascot()
                activeServiceRoute = null
                selectedTab = MainTab.ATTENDANCE
            },
            onDismiss = onDismissCheckoutMascot
        )
    }
}
