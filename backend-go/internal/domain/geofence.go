package domain

import "math"

const earthRadiusMeters = 6371000.0

// HaversineMeters menghitung jarak dua titik koordinat dalam meter, identik dengan getDistanceBetweenPoints() di PHP.
func HaversineMeters(lat1, lon1, lat2, lon2 float64) float64 {
	latFrom := lat1 * math.Pi / 180.0
	lonFrom := lon1 * math.Pi / 180.0
	latTo := lat2 * math.Pi / 180.0
	lonTo := lon2 * math.Pi / 180.0

	latDelta := latTo - latFrom
	lonDelta := lonTo - lonFrom

	a := math.Pow(math.Sin(latDelta/2), 2) +
		math.Cos(latFrom)*math.Cos(latTo)*math.Pow(math.Sin(lonDelta/2), 2)
	angle := 2 * math.Asin(math.Sqrt(a))
	return angle * earthRadiusMeters
}

func IsValidCoordinates(lat, lon float64) bool {
	if math.IsNaN(lat) || math.IsNaN(lon) || math.IsInf(lat, 0) || math.IsInf(lon, 0) {
		return false
	}
	return lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180
}
