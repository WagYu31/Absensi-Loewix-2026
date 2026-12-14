package com.gravittitech.absensiloewix.data

import android.content.Context
import android.content.SharedPreferences
import com.gravittitech.absensiloewix.core.AppThemeMode
import com.gravittitech.absensiloewix.models.Employee
import com.gravittitech.absensiloewix.models.LoginPayload
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

class AuthStore(private val context: Context) {
    private val appContext = context.applicationContext
    private val prefs: SharedPreferences =
        appContext.getSharedPreferences("loewix_auth_prefs", Context.MODE_PRIVATE)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    val api = APIClient(appContext)

    private val _token = MutableStateFlow<String?>(null)
    val token: StateFlow<String?> = _token.asStateFlow()

    private val _employee = MutableStateFlow<Employee?>(null)
    val employee: StateFlow<Employee?> = _employee.asStateFlow()

    private val _isCheckingSession = MutableStateFlow(true)
    val isCheckingSession: StateFlow<Boolean> = _isCheckingSession.asStateFlow()

    private val _isBiometricLocked = MutableStateFlow(false)
    val isBiometricLocked: StateFlow<Boolean> = _isBiometricLocked.asStateFlow()

    private val _biometricEnabled = MutableStateFlow(prefs.getBoolean(KEY_BIOMETRIC, false))
    val biometricEnabled: StateFlow<Boolean> = _biometricEnabled.asStateFlow()

    private val _themeMode = MutableStateFlow(AppThemeMode.fromRaw(prefs.getString(KEY_THEME, AppThemeMode.LIGHT.rawValue)))
    val themeMode: StateFlow<AppThemeMode> = _themeMode.asStateFlow()

    val isAuthenticated: Boolean
        get() = _token.value != null && _employee.value != null

    init {
        scope.launch {
            restoreSession()
        }
    }

    suspend fun restoreSession() {
        _isCheckingSession.value = true
        try {
            val savedToken = prefs.getString(KEY_TOKEN, null)?.trim().orEmpty()
            if (savedToken.isEmpty()) {
                _token.value = null
                _employee.value = null
                return
            }
            try {
                val emp = api.fetchMe(savedToken)
                _token.value = savedToken
                _employee.value = emp
                if (_biometricEnabled.value) {
                    _isBiometricLocked.value = true
                }
            } catch (e: APIException.Unauthorized) {
                logout()
            } catch (_: Exception) {
                _token.value = savedToken
            }
        } finally {
            _isCheckingSession.value = false
        }
    }

    suspend fun authenticate(username: String, password: String): LoginPayload =
        api.login(username, password)

    fun completeLogin(payload: LoginPayload) {
        prefs.edit().putString(KEY_TOKEN, payload.token).apply()
        _token.value = payload.token
        _employee.value = payload.employee
        _isBiometricLocked.value = false
    }

    fun updateEmployee(updated: Employee) {
        _employee.value = updated
    }

    fun logout() {
        prefs.edit().remove(KEY_TOKEN).apply()
        _token.value = null
        _employee.value = null
        _isBiometricLocked.value = false
    }

    fun handleUnauthorizedIfNeeded(err: Throwable) {
        if (err is APIException.Unauthorized) {
            logout()
        }
    }

    fun setBiometricEnabled(enabled: Boolean) {
        _biometricEnabled.value = enabled
        prefs.edit().putBoolean(KEY_BIOMETRIC, enabled).apply()
    }

    fun unlockBiometricsSuccess() {
        _isBiometricLocked.value = false
    }

    fun setThemeMode(mode: AppThemeMode) {
        _themeMode.value = mode
        prefs.edit().putString(KEY_THEME, mode.rawValue).apply()
    }

    fun getRememberedUsername(): String = prefs.getString(KEY_REMEMBER_USER, "").orEmpty()
    fun isRememberEnabled(): Boolean = prefs.getBoolean(KEY_REMEMBER_ENABLED, true)
    fun saveRememberSettings(enabled: Boolean, username: String) {
        prefs.edit()
            .putBoolean(KEY_REMEMBER_ENABLED, enabled)
            .putString(KEY_REMEMBER_USER, if (enabled) username else "")
            .apply()
    }

    companion object {
        private const val KEY_TOKEN = "loewix_jwt_token"
        private const val KEY_BIOMETRIC = "loewix_biometric_lock_enabled"
        private const val KEY_THEME = "loewix_app_theme_mode"
        private const val KEY_REMEMBER_USER = "loewix_remember_username"
        private const val KEY_REMEMBER_ENABLED = "loewix_remember_enabled"
    }
}
