package face

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math"
	"net/http"
	"strings"
	"time"
)

var (
	ErrServiceUnavailable = errors.New("layanan pengenalan wajah sedang tidak tersedia")
)

type FaceValidationError struct {
	Code    string
	Message string
}

func (e *FaceValidationError) Error() string {
	if e.Message != "" {
		return e.Message
	}
	return "Verifikasi wajah gagal (" + e.Code + ")."
}

type EmbedResult struct {
	Embedding     []float64 `json:"embedding"`
	DetScore      float64   `json:"det_score"`
	FaceAreaRatio float64   `json:"face_area_ratio"`
	Sharpness     float64   `json:"sharpness"`
	FaceCount     int       `json:"face_count"`
}

type FaceBox struct {
	X float64 `json:"x"`
	Y float64 `json:"y"`
	W float64 `json:"w"`
	H float64 `json:"h"`
}

type DetectFrameResult struct {
	HasFace    bool     `json:"has_face"`
	FaceCount  int      `json:"face_count"`
	DetScore   float64  `json:"det_score,omitempty"`
	ImgW       int      `json:"img_w"`
	ImgH       int      `json:"img_h"`
	Box        *FaceBox `json:"box,omitempty"`
	RawYawDeg  float64  `json:"raw_yaw_deg"`
	PitchRatio float64  `json:"pitch_ratio"`
	RollDeg    float64  `json:"roll_deg"`
}

type detectFrameResponse struct {
	OK         bool     `json:"ok"`
	Code       string   `json:"code"`
	Message    string   `json:"message"`
	HasFace    bool     `json:"has_face"`
	FaceCount  int      `json:"face_count"`
	DetScore   float64  `json:"det_score"`
	ImgW       int      `json:"img_w"`
	ImgH       int      `json:"img_h"`
	Box        *FaceBox `json:"box"`
	RawYawDeg  float64  `json:"raw_yaw_deg"`
	PitchRatio float64  `json:"pitch_ratio"`
	RollDeg    float64  `json:"roll_deg"`
}

type embedResponse struct {
	OK            bool      `json:"ok"`
	Code          string    `json:"code"`
	Message       string    `json:"message"`
	Embedding     []float64 `json:"embedding"`
	DetScore      float64   `json:"det_score"`
	FaceAreaRatio float64   `json:"face_area_ratio"`
	Sharpness     float64   `json:"sharpness"`
	FaceCount     int       `json:"face_count"`
}

type Client struct {
	baseURL    string
	httpClient *http.Client
}

func NewClient(baseURL string) *Client {
	return &Client{
		baseURL: strings.TrimRight(baseURL, "/"),
		httpClient: &http.Client{
			Timeout: 8 * time.Second,
		},
	}
}

func (c *Client) Health(ctx context.Context) bool {
	if c == nil || c.baseURL == "" {
		return false
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, c.baseURL+"/health", nil)
	if err != nil {
		return false
	}
	resp, err := c.httpClient.Do(req)
	if err != nil {
		return false
	}
	defer resp.Body.Close()
	return resp.StatusCode == http.StatusOK
}

func (c *Client) DetectFrame(ctx context.Context, imageBytes []byte) (*DetectFrameResult, error) {
	if c == nil || c.baseURL == "" {
		return nil, ErrServiceUnavailable
	}

	payload := map[string]string{
		"image_base64": base64.StdEncoding.EncodeToString(imageBytes),
	}
	bodyBytes, err := json.Marshal(payload)
	if err != nil {
		return nil, err
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, c.baseURL+"/detect", bytes.NewReader(bodyBytes))
	if err != nil {
		return nil, err
	}
	req.Header.Set("Content-Type", "application/json")

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return nil, fmt.Errorf("%w: %v", ErrServiceUnavailable, err)
	}
	defer resp.Body.Close()

	raw, err := io.ReadAll(io.LimitReader(resp.Body, 512<<10))
	if err != nil {
		return nil, fmt.Errorf("%w: %v", ErrServiceUnavailable, err)
	}
	if resp.StatusCode >= 500 {
		return nil, ErrServiceUnavailable
	}

	var parsed detectFrameResponse
	if err := json.Unmarshal(raw, &parsed); err != nil {
		return nil, fmt.Errorf("%w: respons tidak valid", ErrServiceUnavailable)
	}
	if !parsed.OK {
		return nil, &FaceValidationError{
			Code:    parsed.Code,
			Message: parsed.Message,
		}
	}

	return &DetectFrameResult{
		HasFace:    parsed.HasFace,
		FaceCount:  parsed.FaceCount,
		DetScore:   parsed.DetScore,
		ImgW:       parsed.ImgW,
		ImgH:       parsed.ImgH,
		Box:        parsed.Box,
		RawYawDeg:  parsed.RawYawDeg,
		PitchRatio: parsed.PitchRatio,
		RollDeg:    parsed.RollDeg,
	}, nil
}

func (c *Client) ExtractEmbedding(ctx context.Context, imageBytes []byte) (*EmbedResult, error) {
	if c == nil || c.baseURL == "" {
		return nil, ErrServiceUnavailable
	}

	payload := map[string]string{
		"image_base64": base64.StdEncoding.EncodeToString(imageBytes),
	}
	bodyBytes, err := json.Marshal(payload)
	if err != nil {
		return nil, err
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, c.baseURL+"/embed", bytes.NewReader(bodyBytes))
	if err != nil {
		return nil, err
	}
	req.Header.Set("Content-Type", "application/json")

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return nil, fmt.Errorf("%w: %v", ErrServiceUnavailable, err)
	}
	defer resp.Body.Close()

	raw, err := io.ReadAll(io.LimitReader(resp.Body, 2<<20))
	if err != nil {
		return nil, fmt.Errorf("%w: %v", ErrServiceUnavailable, err)
	}

	if resp.StatusCode >= 500 {
		return nil, ErrServiceUnavailable
	}

	var parsed embedResponse
	if err := json.Unmarshal(raw, &parsed); err != nil {
		return nil, fmt.Errorf("%w: respons tidak valid", ErrServiceUnavailable)
	}

	if !parsed.OK {
		return nil, &FaceValidationError{
			Code:    parsed.Code,
			Message: parsed.Message,
		}
	}

	if len(parsed.Embedding) == 0 {
		return nil, &FaceValidationError{
			Code:    "empty_embedding",
			Message: "Gagal mengekstrak fitur wajah dari foto.",
		}
	}

	return &EmbedResult{
		Embedding:     parsed.Embedding,
		DetScore:      parsed.DetScore,
		FaceAreaRatio: parsed.FaceAreaRatio,
		Sharpness:     parsed.Sharpness,
		FaceCount:     parsed.FaceCount,
	}, nil
}

func CosineSimilarity(a, b []float64) float64 {
	if len(a) == 0 || len(a) != len(b) {
		return 0
	}
	var dot, na, nb float64
	for i := range a {
		dot += a[i] * b[i]
		na += a[i] * a[i]
		nb += b[i] * b[i]
	}
	denom := math.Sqrt(na) * math.Sqrt(nb)
	if denom == 0 || math.IsNaN(denom) {
		return 0
	}
	return dot / denom
}

func BestCosine(probe []float64, refs [][]float64) float64 {
	best := -1.0
	for _, ref := range refs {
		if len(ref) != len(probe) {
			continue
		}
		sim := CosineSimilarity(probe, ref)
		if sim > best {
			best = sim
		}
	}
	if best < -0.99 {
		return 0
	}
	return best
}

// CosineToPercent maps SFace cosine similarity to an intuitive 0-99.5% score (threshold => 75.0%).
func CosineToPercent(cosVal, threshold float64) float64 {
	if threshold <= 0.01 {
		threshold = 0.38
	}
	if cosVal <= 0 {
		return 0
	}
	var pct float64
	if cosVal < threshold {
		pct = (cosVal / threshold) * 75.0
	} else {
		top := 0.72
		span := math.Max(top-threshold, 0.05)
		frac := math.Min(math.Max((cosVal-threshold)/span, 0), 1)
		pct = 75.0 + frac*24.5
	}
	pct = math.Min(math.Max(pct, 0), 99.5)
	return math.Round(pct*100) / 100
}
