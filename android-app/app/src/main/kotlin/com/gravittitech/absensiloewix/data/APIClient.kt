package com.gravittitech.absensiloewix.data

import android.content.Context
import com.gravittitech.absensiloewix.core.AppConfig
import com.gravittitech.absensiloewix.models.APIEnvelope
import com.gravittitech.absensiloewix.models.AndroidUpdateInfo
import com.gravittitech.absensiloewix.models.AnnouncementItem
import com.gravittitech.absensiloewix.models.AnnouncementsData
import com.gravittitech.absensiloewix.models.CalendarData
import com.gravittitech.absensiloewix.models.CashbonData
import com.gravittitech.absensiloewix.models.DashboardData
import com.gravittitech.absensiloewix.models.Employee
import com.gravittitech.absensiloewix.models.FaceVerificationInfo
import com.gravittitech.absensiloewix.models.FaceVerifyResult
import com.gravittitech.absensiloewix.models.LeavesData
import com.gravittitech.absensiloewix.models.LoginPayload
import com.gravittitech.absensiloewix.models.MonthlyHistoryData
import com.gravittitech.absensiloewix.models.PayslipData
import com.gravittitech.absensiloewix.models.PerformanceData
import com.gravittitech.absensiloewix.models.SimpleStatusData
import com.gravittitech.absensiloewix.models.SubmitAttendanceData
import com.gravittitech.absensiloewix.models.TodayStatusData
import com.gravittitech.absensiloewix.models.UpdateProfilePayload
import java.io.IOException
import java.util.Locale
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.KSerializer
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.MultipartBody
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody

sealed class APIException(message: String) : Exception(message) {
    class InvalidUrl : APIException("URL server tidak valid.")
    class Unauthorized(msg: String) : APIException(msg)
    class Server(msg: String) : APIException(msg)
    class Network(msg: String) : APIException(msg)
    class Decoding(msg: String) : APIException(msg)
}

data class APIResult<T>(val data: T, val message: String)

class APIClient(private val context: Context) {

    private val json = Json {
        ignoreUnknownKeys = true
        isLenient = true
        coerceInputValues = true
    }

    private val client = OkHttpClient.Builder()
        .connectTimeout(20, TimeUnit.SECONDS)
        .readTimeout(45, TimeUnit.SECONDS)
        .writeTimeout(45, TimeUnit.SECONDS)
        .build()

    private fun buildUrl(path: String, query: Map<String, String> = emptyMap()): String {
        val base = AppConfig.getApiBaseUrl(context)
        if (!base.startsWith("http://") && !base.startsWith("https://")) {
            throw APIException.InvalidUrl()
        }
        val qs = if (query.isEmpty()) {
            ""
        } else {
            "?" + query.entries.joinToString("&") { (k, v) -> "$k=$v" }
        }
        return "$base$path$qs"
    }

    private suspend fun <T> execute(
        request: Request,
        serializer: KSerializer<T>
    ): APIResult<T> = withContext(Dispatchers.IO) {
        val response = try {
            client.newCall(request).execute()
        } catch (_: IOException) {
            throw APIException.Network("Tidak dapat terhubung ke server. Periksa koneksi internet Anda.")
        }

        response.use { res ->
            val rawBody = res.body?.string().orEmpty()
            val envelopeSerializer = APIEnvelope.serializer(serializer)
            val envelope = try {
                json.decodeFromString(envelopeSerializer, rawBody)
            } catch (_: Exception) {
                if (res.code == 401) {
                    throw APIException.Unauthorized("Sesi login berakhir. Silakan login kembali.")
                }
                if (res.code >= 500) {
                    throw APIException.Server("Server sedang bermasalah (HTTP ${res.code}).")
                }
                throw APIException.Decoding("Gagal membaca data dari server (HTTP ${res.code}).")
            }

            if (res.code == 401) {
                throw APIException.Unauthorized(envelope.message ?: "Sesi login berakhir. Silakan login kembali.")
            }
            if (!envelope.success || envelope.data == null) {
                throw APIException.Server(envelope.message ?: "Permintaan gagal diproses (HTTP ${res.code}).")
            }
            APIResult(envelope.data, envelope.message.orEmpty())
        }
    }

    private fun getRequest(path: String, token: String, query: Map<String, String> = emptyMap()): Request =
        Request.Builder()
            .url(buildUrl(path, query))
            .addHeader("Authorization", "Bearer $token")
            .get()
            .build()

    suspend fun login(username: String, password: String): LoginPayload {
        val bodyJson = buildJsonObject {
            put("username", username)
            put("password", password)
        }.toString()
        val req = Request.Builder()
            .url(buildUrl("/auth/login"))
            .post(bodyJson.toRequestBody("application/json; charset=utf-8".toMediaType()))
            .build()
        return execute(req, LoginPayload.serializer()).data
    }

    suspend fun fetchMe(token: String): Employee =
        execute(getRequest("/auth/me", token), Employee.serializer()).data

    suspend fun fetchDashboard(token: String): DashboardData =
        execute(getRequest("/dashboard", token), DashboardData.serializer()).data

    suspend fun fetchTodayAttendance(token: String): TodayStatusData =
        execute(getRequest("/attendance/today", token), TodayStatusData.serializer()).data

    suspend fun fetchHistory(token: String, month: Int, year: Int): MonthlyHistoryData =
        execute(
            getRequest("/attendance/history", token, mapOf("bulan" to "$month", "tahun" to "$year")),
            MonthlyHistoryData.serializer()
        ).data

    suspend fun submitAttendance(
        token: String,
        type: String,
        imageBytes: ByteArray,
        latitude: Double?,
        longitude: Double?,
        locationAddress: String,
        deviceName: String,
        livenessPassed: Boolean? = null
    ): APIResult<SubmitAttendanceData> {
        val builder = MultipartBody.Builder()
            .setType(MultipartBody.FORM)
            .addFormDataPart("tipe_absen", type)
            .addFormDataPart("lokasi_absen", locationAddress)
            .addFormDataPart("device_name", deviceName)

        if (latitude != null) {
            builder.addFormDataPart("latitude", String.format(Locale.US, "%.7f", latitude))
        }
        if (longitude != null) {
            builder.addFormDataPart("longitude", String.format(Locale.US, "%.7f", longitude))
        }
        if (livenessPassed != null) {
            builder.addFormDataPart("liveness_passed", if (livenessPassed) "1" else "0")
        }
        builder.addFormDataPart(
            "photo",
            "selfie.jpg",
            imageBytes.toRequestBody("image/jpeg".toMediaType())
        )

        val req = Request.Builder()
            .url(buildUrl("/attendance/submit"))
            .addHeader("Authorization", "Bearer $token")
            .post(builder.build())
            .build()
        return execute(req, SubmitAttendanceData.serializer())
    }

    suspend fun updateProfile(token: String, payload: UpdateProfilePayload): APIResult<Employee> {
        val bodyStr = json.encodeToString(UpdateProfilePayload.serializer(), payload)
        val req = Request.Builder()
            .url(buildUrl("/profile"))
            .addHeader("Authorization", "Bearer $token")
            .put(bodyStr.toRequestBody("application/json; charset=utf-8".toMediaType()))
            .build()
        return execute(req, Employee.serializer())
    }

    suspend fun fetchPayslip(token: String, month: Int, year: Int): PayslipData =
        execute(
            getRequest("/payroll/slip", token, mapOf("bulan" to "$month", "tahun" to "$year")),
            PayslipData.serializer()
        ).data

    suspend fun fetchLeaves(token: String, year: Int): LeavesData =
        execute(
            getRequest("/leaves", token, mapOf("tahun" to "$year")),
            LeavesData.serializer()
        ).data

    suspend fun createLeave(
        token: String,
        tglMulai: String,
        tglSelesai: String,
        jenis: String,
        keterangan: String,
        buktiBytes: ByteArray?
    ): String {
        val builder = MultipartBody.Builder()
            .setType(MultipartBody.FORM)
            .addFormDataPart("tgl_mulai", tglMulai)
            .addFormDataPart("tgl_selesai", tglSelesai)
            .addFormDataPart("jenis", jenis)
            .addFormDataPart("keterangan", keterangan)

        if (buktiBytes != null) {
            builder.addFormDataPart(
                "bukti",
                "bukti_cuti.jpg",
                buktiBytes.toRequestBody("image/jpeg".toMediaType())
            )
        }

        val req = Request.Builder()
            .url(buildUrl("/leaves"))
            .addHeader("Authorization", "Bearer $token")
            .post(builder.build())
            .build()
        val res = execute(req, SimpleStatusData.serializer())
        return res.message.ifEmpty { "Pengajuan cuti berhasil dikirim." }
    }

    suspend fun fetchCashbon(token: String): CashbonData =
        execute(getRequest("/cashbon", token), CashbonData.serializer()).data

    suspend fun createCashbon(token: String, jumlah: Int, cicil: Int, keterangan: String): String {
        val bodyStr = buildJsonObject {
            put("jumlah", jumlah)
            put("cicil", cicil)
            put("keterangan", keterangan)
        }.toString()
        val req = Request.Builder()
            .url(buildUrl("/cashbon"))
            .addHeader("Authorization", "Bearer $token")
            .post(bodyStr.toRequestBody("application/json; charset=utf-8".toMediaType()))
            .build()
        val res = execute(req, SimpleStatusData.serializer())
        return res.message.ifEmpty { "Pengajuan cashbon berhasil dikirim." }
    }

    suspend fun fetchAnnouncements(token: String): List<AnnouncementItem> =
        execute(getRequest("/announcements", token), AnnouncementsData.serializer()).data.items

    suspend fun fetchCalendar(token: String, month: Int, year: Int): CalendarData =
        execute(
            getRequest("/calendar", token, mapOf("bulan" to "$month", "tahun" to "$year")),
            CalendarData.serializer()
        ).data

    suspend fun fetchPerformance(token: String, type: String, month: Int, year: Int): PerformanceData =
        execute(
            getRequest("/performance", token, mapOf("type" to type, "bulan" to "$month", "tahun" to "$year")),
            PerformanceData.serializer()
        ).data

    suspend fun fetchFaceStatus(token: String): FaceVerificationInfo =
        execute(getRequest("/face/status", token), FaceVerificationInfo.serializer()).data

    suspend fun enrollFace(
        token: String,
        frontBytes: ByteArray,
        leftBytes: ByteArray?,
        rightBytes: ByteArray?
    ): APIResult<FaceVerificationInfo> {
        val builder = MultipartBody.Builder()
            .setType(MultipartBody.FORM)
            .addFormDataPart("photo_front", "face_front.jpg", frontBytes.toRequestBody("image/jpeg".toMediaType()))
        if (leftBytes != null) {
            builder.addFormDataPart("photo_left", "face_left.jpg", leftBytes.toRequestBody("image/jpeg".toMediaType()))
        }
        if (rightBytes != null) {
            builder.addFormDataPart("photo_right", "face_right.jpg", rightBytes.toRequestBody("image/jpeg".toMediaType()))
        }
        val req = Request.Builder()
            .url(buildUrl("/face/enroll"))
            .addHeader("Authorization", "Bearer $token")
            .post(builder.build())
            .build()
        return execute(req, FaceVerificationInfo.serializer())
    }

    suspend fun verifyFaceIdentity(
        token: String,
        imageBytes: ByteArray,
        livenessPassed: Boolean
    ): APIResult<FaceVerifyResult> {
        val body = MultipartBody.Builder()
            .setType(MultipartBody.FORM)
            .addFormDataPart("liveness_passed", if (livenessPassed) "1" else "0")
            .addFormDataPart("photo", "face_verify.jpg", imageBytes.toRequestBody("image/jpeg".toMediaType()))
            .build()
        val req = Request.Builder()
            .url(buildUrl("/face/verify"))
            .addHeader("Authorization", "Bearer $token")
            .post(body)
            .build()
        return execute(req, FaceVerifyResult.serializer())
    }

    suspend fun fetchAndroidUpdateInfo(): AndroidUpdateInfo? = withContext(Dispatchers.IO) {
        try {
            val req = Request.Builder()
                .url(AppConfig.getAppUpdateJsonUrl(context))
                .get()
                .build()
            client.newCall(req).execute().use { res ->
                if (!res.isSuccessful) return@withContext null
                val raw = res.body?.string().orEmpty()
                if (raw.isEmpty()) return@withContext null
                json.decodeFromString(AndroidUpdateInfo.serializer(), raw)
            }
        } catch (_: Exception) {
            null
        }
    }
}
