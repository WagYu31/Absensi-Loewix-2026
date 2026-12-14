package com.gravittitech.absensiloewix.core

import java.text.NumberFormat
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.roundToLong
import kotlin.math.sin
import kotlin.math.sqrt

object FormatHelper {
    val wibZone: ZoneId = ZoneId.of("Asia/Jakarta")
    private val localeID = Locale("id", "ID")

    val monthsID = listOf(
        "Januari", "Februari", "Maret", "April", "Mei", "Juni",
        "Juli", "Agustus", "September", "Oktober", "November", "Desember"
    )

    private val shortMonthsID = listOf(
        "Jan", "Feb", "Mar", "Apr", "Mei", "Jun",
        "Jul", "Agu", "Sep", "Okt", "Nov", "Des"
    )

    fun monthName(month: Int): String = monthsID.getOrElse(month - 1) { "" }

    fun shortMonthName(month: Int): String = shortMonthsID.getOrElse(month - 1) { "" }

    fun rupiah(value: Double): String {
        val nf = NumberFormat.getNumberInstance(Locale("de", "DE")).apply {
            maximumFractionDigits = 0
        }
        val formatted = nf.format(abs(value).roundToLong())
        return if (value < 0) "-Rp $formatted" else "Rp $formatted"
    }

    fun shortTime(jam: String?): String {
        if (jam.isNullOrBlank()) return "--:--"
        val parts = jam.split(":")
        return if (parts.size >= 2) "${parts[0]}:${parts[1]}" else jam
    }

    fun greetingNow(): String {
        val hour = ZonedDateTime.now(wibZone).hour
        return when (hour) {
            in 4..10 -> "Selamat Pagi"
            in 11..14 -> "Selamat Siang"
            in 15..17 -> "Selamat Sore"
            else -> "Selamat Malam"
        }
    }

    fun nowClockWib(): String =
        ZonedDateTime.now(wibZone).format(DateTimeFormatter.ofPattern("HH:mm:ss"))

    fun nowDateLabelWib(): String =
        ZonedDateTime.now(wibZone).format(DateTimeFormatter.ofPattern("EEEE, dd MMMM yyyy", localeID))

    fun todayYmdWib(): String =
        LocalDate.now(wibZone).format(DateTimeFormatter.ISO_LOCAL_DATE)

    fun formatDateId(date: LocalDate): String =
        "${date.dayOfMonth} ${shortMonthName(date.monthValue)} ${date.year}"

    fun compactIndonesianDate(raw: String): String {
        var res = raw
        monthsID.forEachIndexed { idx, full ->
            res = res.replace(full, shortMonthsID[idx])
        }
        return res.ifBlank { "-" }
    }

    fun shiftDisplayName(codeRaw: String): String {
        val code = codeRaw.trim().uppercase()
        return when (code) {
            "P" -> "Pagi"
            "P8" -> "Pagi 08"
            "M" -> "Tengah"
            "N", "S" -> "Siang"
            "T" -> "Harco"
            "TEST" -> "Testing"
            "" -> "Reguler"
            else -> code
        }
    }

    fun formatJoinDate(raw: String): String {
        val cleaned = raw.trim()
        if (cleaned.isEmpty() || cleaned == "0000-00-00") return ""
        val parts = cleaned.take(10).split("-")
        if (parts.size == 3) {
            val year = parts[0].toIntOrNull()
            val month = parts[1].toIntOrNull()
            if (year != null && month != null && month in 1..12) {
                return "${shortMonthName(month)} $year"
            }
        }
        return cleaned
    }

    fun distanceMeters(lat1: Double, lon1: Double, lat2: Double, lon2: Double): Double {
        val r = 6_371_000.0
        val dLat = Math.toRadians(lat2 - lat1)
        val dLon = Math.toRadians(lon2 - lon1)
        val a = sin(dLat / 2).pow(2.0) +
            cos(Math.toRadians(lat1)) * cos(Math.toRadians(lat2)) * sin(dLon / 2).pow(2.0)
        val c = 2 * atan2(sqrt(a), sqrt(1 - a))
        return r * c
    }

    fun formatDistance(distMeters: Double?): String? {
        distMeters ?: return null
        return if (distMeters >= 1000.0) {
            val km = distMeters / 1000.0
            if (km >= 100.0) {
                val nf = NumberFormat.getNumberInstance(Locale("de", "DE"))
                "${nf.format(km.roundToInt())} km"
            } else {
                String.format(Locale.US, "%.1f km", km).replace('.', ',')
            }
        } else {
            "${distMeters.roundToInt()} m"
        }
    }

    fun parseWibSeconds(jam: String?): Int? {
        if (jam.isNullOrBlank()) return null
        val p = jam.trim().split(":")
        if (p.size < 2) return null
        val h = p[0].toIntOrNull() ?: return null
        val m = p[1].toIntOrNull() ?: return null
        val s = p.getOrNull(2)?.toIntOrNull() ?: 0
        return h * 3600 + m * 60 + s
    }

    fun shiftEndpoints(schedule: String): Pair<String, String> {
        val parts = schedule.split("-").map { it.trim().replace(".", ":") }
        val start = parts.getOrNull(0)?.takeIf { it.contains(":") } ?: "09:00"
        val end = parts.getOrNull(1)?.takeIf { it.contains(":") } ?: "18:00"
        return start to end
    }

    fun shiftTimelineFraction(schedule: String, masukJam: String?, hasPulang: Boolean): Float {
        if (hasPulang) return 1f
        if (masukJam.isNullOrBlank()) return 0f
        val (startLabel, endLabel) = shiftEndpoints(schedule)
        val startSec = parseWibSeconds(startLabel) ?: (9 * 3600)
        val endSec = parseWibSeconds(endLabel) ?: (18 * 3600)
        val span = (endSec - startSec).coerceAtLeast(3600)
        val now = LocalTime.now(wibZone)
        val nowSec = now.hour * 3600 + now.minute * 60 + now.second
        val raw = ((nowSec - startSec).toFloat() / span.toFloat()).coerceIn(0.08f, 0.94f)
        return raw
    }
}
