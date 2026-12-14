package com.gravittitech.absensiloewix.ui.screens

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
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
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Badge
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Fingerprint
import androidx.compose.material.icons.rounded.Key
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.focus.FocusDirection
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gravittitech.absensiloewix.BuildConfig
import com.gravittitech.absensiloewix.R
import com.gravittitech.absensiloewix.core.AppConfig
import com.gravittitech.absensiloewix.data.APIException
import com.gravittitech.absensiloewix.data.AuthStore
import com.gravittitech.absensiloewix.data.NetworkMonitor
import com.gravittitech.absensiloewix.ui.theme.DS
import com.gravittitech.absensiloewix.ui.theme.InlineNotice
import com.gravittitech.absensiloewix.ui.theme.LoewixCard
import com.gravittitech.absensiloewix.ui.theme.LoewixPrimaryButton
import com.gravittitech.absensiloewix.ui.theme.LoewixWordmark
import com.gravittitech.absensiloewix.ui.theme.NoticeTone
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@Composable
fun MinimalSplashOverlay(isExiting: Boolean) {
    var appeared by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { appeared = true }

    val logoScale by animateFloatAsState(
        targetValue = if (isExiting) 1.14f else if (appeared) 1f else 0.94f,
        animationSpec = spring(dampingRatio = 0.85f, stiffness = Spring.StiffnessMediumLow),
        label = "splashScale"
    )
    val overlayAlpha by animateFloatAsState(
        targetValue = if (isExiting) 0f else 1f,
        animationSpec = tween(durationMillis = 420),
        label = "splashAlpha"
    )

    Box(
        modifier = Modifier
            .fillMaxSize()
            .alpha(overlayAlpha)
            .background(Color.White),
        contentAlignment = Alignment.Center
    ) {
        Image(
            painter = painterResource(id = R.drawable.loewix_wordmark_light),
            contentDescription = "Loewix",
            modifier = Modifier
                .height(48.dp)
                .scale(logoScale),
            contentScale = ContentScale.FillHeight
        )
    }
}

private sealed interface LoginSubmitState {
    data object Idle : LoginSubmitState
    data object Authenticating : LoginSubmitState
    data class Succeeded(val firstName: String) : LoginSubmitState
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LoginScreen(
    authStore: AuthStore,
    networkMonitor: NetworkMonitor
) {
    val context = LocalContext.current
    val focusManager = LocalFocusManager.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    val c = DS.colors

    var rememberMe by remember { mutableStateOf(authStore.isRememberEnabled()) }
    var username by remember {
        mutableStateOf(if (authStore.isRememberEnabled()) authStore.getRememberedUsername() else "")
    }
    var password by remember { mutableStateOf("") }
    var passwordVisible by remember { mutableStateOf(false) }
    var submitState by remember { mutableStateOf<LoginSubmitState>(LoginSubmitState.Idle) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var showForgotSheet by remember { mutableStateOf(false) }
    var showServerDialog by remember { mutableStateOf(false) }
    var serverInput by remember { mutableStateOf(AppConfig.getApiBaseUrl(context)) }

    val royalBlue = Color(0xFF1D5CE5)
    val royalBlueDeep = Color(0xFF1644B8)
    val successEmerald = Color(0xFF0EA56B)
    val isSubmitting = submitState != LoginSubmitState.Idle

    fun performLogin() {
        val trimmedUser = username.trim()
        if (trimmedUser.isEmpty() || password.isEmpty()) {
            haptics.performHapticFeedback(HapticFeedbackType.LongPress)
            errorMessage = "Mohon masukkan NIP/Email dan kata sandi Anda."
            return
        }
        focusManager.clearFocus()
        authStore.saveRememberSettings(rememberMe, trimmedUser)
        errorMessage = null
        submitState = LoginSubmitState.Authenticating

        scope.launch {
            val startMs = System.currentTimeMillis()
            try {
                val payload = authStore.authenticate(trimmedUser, password)
                val elapsed = System.currentTimeMillis() - startMs
                if (elapsed < 350L) delay(350L - elapsed)
                submitState = LoginSubmitState.Succeeded(payload.employee.firstName)
                delay(650L)
                authStore.completeLogin(payload)
            } catch (err: Throwable) {
                submitState = LoginSubmitState.Idle
                if (err is APIException.Network) {
                    networkMonitor.reportUnstableConnection()
                } else {
                    errorMessage = err.message ?: "Gagal masuk ke server."
                }
            }
        }
    }

    BoxWithConstraints(
        modifier = Modifier
            .fillMaxSize()
            .background(c.canvasPure)
    ) {
        val totalHeight = maxHeight
        val heroHeight = (maxHeight * 0.39f).coerceIn(250.dp, 350.dp)

        // Full-bleed daylight hero illustration
        Image(
            painter = painterResource(id = R.drawable.login_hero),
            contentDescription = null,
            contentScale = ContentScale.Crop,
            modifier = Modifier
                .fillMaxWidth()
                .height(heroHeight + 32.dp)
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
        ) {
            Spacer(modifier = Modifier.height(heroHeight - 28.dp))

            Surface(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = (totalHeight - heroHeight + 28.dp).coerceAtLeast(480.dp)),
                shape = RoundedCornerShape(topStart = 32.dp, topEnd = 32.dp),
                color = c.canvasPure,
                shadowElevation = 10.dp
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 24.dp)
                        .navigationBarsPadding(),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Spacer(Modifier.height(26.dp))
                    Text(
                        text = "Selamat Datang",
                        fontSize = 25.sp,
                        fontWeight = FontWeight.Bold,
                        color = c.ink
                    )
                    Spacer(Modifier.height(6.dp))
                    Text(
                        text = "Kelola presensi, jadwal kerja, dan slip gaji Anda",
                        fontSize = 13.5.sp,
                        color = c.inkSecondary,
                        textAlign = TextAlign.Center
                    )
                    Spacer(Modifier.height(20.dp))

                    if (errorMessage != null) {
                        InlineNotice(text = errorMessage!!, tone = NoticeTone.ERROR)
                        Spacer(Modifier.height(14.dp))
                    }

                    // Pill Username Input
                    OutlinedTextField(
                        value = username,
                        onValueChange = { username = it },
                        enabled = !isSubmitting,
                        singleLine = true,
                        placeholder = { Text("NIP, username, atau email", fontSize = 14.5.sp, color = c.inkTertiary) },
                        leadingIcon = {
                            Icon(Icons.Rounded.Person, contentDescription = null, tint = c.inkTertiary, modifier = Modifier.size(20.dp))
                        },
                        shape = CircleShape,
                        colors = OutlinedTextFieldDefaults.colors(
                            focusedBorderColor = royalBlue,
                            unfocusedBorderColor = c.border,
                            focusedContainerColor = c.canvasPure,
                            unfocusedContainerColor = c.surfaceMuted,
                            focusedTextColor = c.ink,
                            unfocusedTextColor = c.ink
                        ),
                        keyboardOptions = KeyboardOptions(
                            imeAction = ImeAction.Next,
                            keyboardType = KeyboardType.Email
                        ),
                        keyboardActions = KeyboardActions(onNext = { focusManager.moveFocus(FocusDirection.Down) }),
                        modifier = Modifier.fillMaxWidth()
                    )

                    Spacer(Modifier.height(13.dp))

                    // Pill Password Input
                    OutlinedTextField(
                        value = password,
                        onValueChange = { password = it },
                        enabled = !isSubmitting,
                        singleLine = true,
                        placeholder = { Text("Kata Sandi", fontSize = 14.5.sp, color = c.inkTertiary) },
                        leadingIcon = {
                            Icon(Icons.Rounded.Lock, contentDescription = null, tint = c.inkTertiary, modifier = Modifier.size(20.dp))
                        },
                        trailingIcon = {
                            IconButton(onClick = { passwordVisible = !passwordVisible }) {
                                Icon(
                                    imageVector = if (passwordVisible) Icons.Rounded.VisibilityOff else Icons.Rounded.Visibility,
                                    contentDescription = "Lihat kata sandi",
                                    tint = c.inkTertiary,
                                    modifier = Modifier.size(20.dp)
                                )
                            }
                        },
                        visualTransformation = if (passwordVisible) VisualTransformation.None else PasswordVisualTransformation(),
                        shape = CircleShape,
                        colors = OutlinedTextFieldDefaults.colors(
                            focusedBorderColor = royalBlue,
                            unfocusedBorderColor = c.border,
                            focusedContainerColor = c.canvasPure,
                            unfocusedContainerColor = c.surfaceMuted,
                            focusedTextColor = c.ink,
                            unfocusedTextColor = c.ink
                        ),
                        keyboardOptions = KeyboardOptions(
                            imeAction = ImeAction.Go,
                            keyboardType = KeyboardType.Password
                        ),
                        keyboardActions = KeyboardActions(onGo = { performLogin() }),
                        modifier = Modifier.fillMaxWidth()
                    )

                    Spacer(Modifier.height(14.dp))

                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 4.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .clickable(enabled = !isSubmitting) { rememberMe = !rememberMe }
                                .padding(vertical = 2.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(20.dp)
                                    .clip(RoundedCornerShape(6.dp))
                                    .background(if (rememberMe) royalBlue else c.surfaceMuted)
                                    .border(1.dp, if (rememberMe) royalBlue else c.border, RoundedCornerShape(6.dp)),
                                contentAlignment = Alignment.Center
                            ) {
                                if (rememberMe) {
                                    Icon(Icons.Rounded.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(13.dp))
                                }
                            }
                            Text("Ingat Akun", fontSize = 13.sp, fontWeight = FontWeight.Medium, color = c.inkSecondary)
                        }

                        Text(
                            text = "Lupa Kata Sandi?",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = royalBlue,
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .clickable(enabled = !isSubmitting) { showForgotSheet = true }
                                .padding(horizontal = 4.dp, vertical = 2.dp)
                        )
                    }

                    Spacer(Modifier.height(18.dp))

                    // Inline Morphing Apple-Style Pill Button (idle -> 54dp spinner circle -> emerald welcome pill)
                    BoxWithConstraints(modifier = Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                        val targetWidth = when (submitState) {
                            LoginSubmitState.Authenticating -> 54.dp
                            else -> maxWidth
                        }
                        val animatedWidth by animateDpAsState(
                            targetValue = targetWidth,
                            animationSpec = spring(dampingRatio = 0.82f, stiffness = Spring.StiffnessMediumLow),
                            label = "loginMorphWidth"
                        )
                        val isSucceeded = submitState is LoginSubmitState.Succeeded
                        val bgBrush = if (isSucceeded) {
                            Brush.verticalGradient(listOf(successEmerald, Color(0xFF059669)))
                        } else {
                            Brush.verticalGradient(listOf(royalBlue, royalBlueDeep))
                        }

                        Surface(
                            modifier = Modifier
                                .width(animatedWidth)
                                .height(54.dp)
                                .clip(CircleShape)
                                .clickable(enabled = !isSubmitting) { performLogin() },
                            shape = CircleShape,
                            color = Color.Transparent,
                            shadowElevation = 6.dp
                        ) {
                            Box(
                                modifier = Modifier
                                    .fillMaxSize()
                                    .background(bgBrush, CircleShape),
                                contentAlignment = Alignment.Center
                            ) {
                                AnimatedContent(
                                    targetState = submitState,
                                    transitionSpec = {
                                        (fadeIn(tween(220)) + scaleIn(initialScale = 0.90f)) togetherWith fadeOut(tween(180))
                                    },
                                    label = "loginCtaContent"
                                ) { state ->
                                    when (state) {
                                        LoginSubmitState.Idle -> {
                                            Text(
                                                "Masuk",
                                                fontSize = 16.5.sp,
                                                fontWeight = FontWeight.SemiBold,
                                                color = Color.White
                                            )
                                        }
                                        LoginSubmitState.Authenticating -> {
                                            CircularProgressIndicator(
                                                color = Color.White,
                                                strokeWidth = 2.6.dp,
                                                modifier = Modifier.size(22.dp)
                                            )
                                        }
                                        is LoginSubmitState.Succeeded -> {
                                            Row(
                                                modifier = Modifier.padding(horizontal = 16.dp),
                                                verticalAlignment = Alignment.CenterVertically,
                                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                                            ) {
                                                Icon(Icons.Rounded.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(18.dp))
                                                Text(
                                                    text = "Selamat datang, ${state.firstName}",
                                                    fontSize = 15.5.sp,
                                                    fontWeight = FontWeight.SemiBold,
                                                    color = Color.White,
                                                    maxLines = 1,
                                                    overflow = TextOverflow.Ellipsis
                                                )
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Spacer(Modifier.height(22.dp))

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        HorizontalDivider(modifier = Modifier.weight(1f), color = c.border)
                        Text(
                            text = "PORTAL KARYAWAN RESMI",
                            fontSize = 10.sp,
                            fontWeight = FontWeight.Bold,
                            letterSpacing = 1.4.sp,
                            color = c.inkTertiary
                        )
                        HorizontalDivider(modifier = Modifier.weight(1f), color = c.border)
                    }

                    Spacer(Modifier.height(14.dp))
                    LoewixWordmark(height = 22.dp)
                    Spacer(Modifier.height(6.dp))
                    Text("© 2026 Gravitti Technology", fontSize = 12.sp, color = c.inkTertiary)

                    if (BuildConfig.DEBUG) {
                        Spacer(Modifier.height(6.dp))
                        TextButton(onClick = {
                            serverInput = AppConfig.getApiBaseUrl(context)
                            showServerDialog = true
                        }) {
                            Text("Pengaturan Server", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = royalBlue)
                        }
                    }

                    Spacer(Modifier.height(24.dp))
                }
            }
        }
    }

    if (showForgotSheet) {
        ModalBottomSheet(
            onDismissRequest = { showForgotSheet = false },
            containerColor = c.surface
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 22.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(54.dp)
                        .clip(CircleShape)
                        .background(c.ceruleanTint),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Key, contentDescription = null, tint = c.cerulean, modifier = Modifier.size(26.dp))
                }
                Text("Pemulihan Akses Akun", fontSize = 20.sp, fontWeight = FontWeight.Bold, color = c.ink)
                Text(
                    "Demi keamanan data kepegawaian dan penggajian, pengaturan ulang kata sandi dilakukan langsung oleh tim HR atau Administrator Loewix.",
                    fontSize = 14.sp,
                    color = c.inkSecondary,
                    lineHeight = 20.sp
                )
                LoewixCard(padding = 14.dp) {
                    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = c.cerulean, modifier = Modifier.size(18.dp))
                            Text("Hubungi tim HR atau Administrator sistem", fontSize = 13.5.sp, fontWeight = FontWeight.Medium, color = c.ink)
                        }
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            Icon(Icons.Rounded.Badge, contentDescription = null, tint = c.cerulean, modifier = Modifier.size(18.dp))
                            Text("Sertakan nama lengkap serta NIP atau NIK Anda", fontSize = 13.5.sp, fontWeight = FontWeight.Medium, color = c.ink)
                        }
                    }
                }
                LoewixPrimaryButton(text = "Tutup", onClick = { showForgotSheet = false })
            }
        }
    }

    if (showServerDialog) {
        AlertDialog(
            onDismissRequest = { showServerDialog = false },
            title = { Text("Pengaturan Server", fontWeight = FontWeight.Bold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedTextField(
                        value = serverInput,
                        onValueChange = { serverInput = it },
                        label = { Text("Endpoint API") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    TextButton(onClick = {
                        AppConfig.setApiBaseUrl(context, "")
                        serverInput = AppConfig.DEFAULT_API_BASE_URL
                        showServerDialog = false
                    }) {
                        Text("Reset ke Server Produksi")
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    AppConfig.setApiBaseUrl(context, serverInput)
                    showServerDialog = false
                }) {
                    Text("Simpan", fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showServerDialog = false }) { Text("Batal") }
            }
        )
    }
}

@Composable
fun BiometricLockScreen(
    onRequestBiometrics: () -> Unit,
    unlockFailed: Boolean
) {
    val c = DS.colors
    LaunchedEffect(Unit) { onRequestBiometrics() }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(c.canvasPure)
            .padding(horizontal = 32.dp),
        contentAlignment = Alignment.Center
    ) {
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(18.dp)
        ) {
            LoewixWordmark(height = 34.dp)
            Spacer(Modifier.height(4.dp))
            Box(
                modifier = Modifier
                    .size(82.dp)
                    .clip(CircleShape)
                    .background(c.ceruleanTint),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Rounded.Fingerprint, contentDescription = null, tint = c.cerulean, modifier = Modifier.size(40.dp))
            }
            Text("Akses Dilindungi", fontSize = 21.sp, fontWeight = FontWeight.Bold, color = c.ink)
            Text(
                "Verifikasi identitas dengan biometrik perangkat untuk melanjutkan.",
                fontSize = 14.sp,
                color = c.inkSecondary,
                textAlign = TextAlign.Center
            )
            if (unlockFailed) {
                InlineNotice(text = "Autentikasi dibatalkan. Ketuk tombol di bawah untuk mencoba kembali.", tone = NoticeTone.WARNING)
            }
            LoewixPrimaryButton(
                text = "Verifikasi Biometrik",
                onClick = onRequestBiometrics,
                icon = Icons.Rounded.Fingerprint
            )
        }
    }
}
