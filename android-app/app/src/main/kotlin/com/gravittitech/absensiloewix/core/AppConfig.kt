package com.gravittitech.absensiloewix.core

import android.content.Context
import android.content.SharedPreferences

enum class AppThemeMode(val rawValue: String, val title: String) {
    LIGHT("light", "Terang"),
    DARK("dark", "Gelap"),
    SYSTEM("system", "Otomatis");

    companion object {
        fun fromRaw(raw: String?): AppThemeMode = entries.firstOrNull { it.rawValue == raw } ?: LIGHT
    }
}

object AppConfig {
    const val DEFAULT_API_BASE_URL = "https://ssll.id-giti.com/api/v1"
    private const val PREF_NAME = "loewix_config_prefs"
    private const val KEY_SERVER_URL = "loewix_api_base_url"

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)

    fun getApiBaseUrl(context: Context): String {
        val stored = prefs(context).getString(KEY_SERVER_URL, "")?.trim().orEmpty()
        return if (stored.isEmpty()) DEFAULT_API_BASE_URL else stored.trimEnd('/')
    }

    fun getAppUpdateJsonUrl(context: Context): String {
        val base = getApiBaseUrl(context).removeSuffix("/api/v1").trimEnd('/')
        return "$base/app-android.php?format=json"
    }

    fun setApiBaseUrl(context: Context, value: String) {
        val cleaned = value.trim().trimEnd('/')
        prefs(context).edit().apply {
            if (cleaned.isEmpty()) remove(KEY_SERVER_URL) else putString(KEY_SERVER_URL, cleaned)
        }.apply()
    }
}
