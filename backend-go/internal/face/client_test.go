package face

import (
	"math"
	"testing"
)

func TestCosineSimilarity(t *testing.T) {
	a := []float64{1, 0, 0}
	b := []float64{1, 0, 0}
	c := []float64{0, 1, 0}

	if got := CosineSimilarity(a, b); math.Abs(got-1.0) > 1e-6 {
		t.Fatalf("expected 1.0, got %f", got)
	}
	if got := CosineSimilarity(a, c); math.Abs(got-0.0) > 1e-6 {
		t.Fatalf("expected 0.0, got %f", got)
	}
}

func TestCosineToPercent(t *testing.T) {
	if got := CosineToPercent(0.38, 0.38); got != 75.0 {
		t.Fatalf("expected threshold to map to 75.0, got %f", got)
	}
	if got := CosineToPercent(0.19, 0.38); got != 37.5 {
		t.Fatalf("expected half-threshold to map to 37.5, got %f", got)
	}
	if got := CosineToPercent(0.75, 0.38); got != 99.5 {
		t.Fatalf("expected high similarity to cap at 99.5, got %f", got)
	}
	if got := CosineToPercent(-0.2, 0.38); got != 0 {
		t.Fatalf("expected negative similarity to clamp to 0, got %f", got)
	}
}
