package com.gravittitech.absensiloewix.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class FormatHelperTest {
    @Test
    fun rupiahFormattingMatchesIndonesianSeparators() {
        assertEquals("Rp 5.450.000", FormatHelper.rupiah(5_450_000.0))
        assertEquals("-Rp 25.000", FormatHelper.rupiah(-25_000.0))
    }

    @Test
    fun haversineDistanceInsideAndOutsideOfficeRadius() {
        val officeLat = -6.130189784035325
        val officeLon = 106.75142085117402
        val samePoint = FormatHelper.distanceMeters(officeLat, officeLon, officeLat, officeLon)
        assertTrue(samePoint < 0.1)

        val nearby = FormatHelper.distanceMeters(officeLat + 0.0005, officeLon, officeLat, officeLon)
        assertTrue(nearby in 40.0..70.0)
    }

    @Test
    fun shiftEndpointsAndDisplayNamesAreAccurate() {
        assertEquals("Siang", FormatHelper.shiftDisplayName("N"))
        assertEquals("09:00" to "18:00", FormatHelper.shiftEndpoints("09.00 - 18.00"))
    }
}
