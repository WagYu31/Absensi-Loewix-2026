package face

import (
	"context"
	"io"
	"net/http"
	"strings"
	"testing"
)

type roundTripFunc func(*http.Request) (*http.Response, error)

func (f roundTripFunc) RoundTrip(req *http.Request) (*http.Response, error) {
	return f(req)
}

func TestClientDetectFrame(t *testing.T) {
	c := NewClient("http://face.local")
	c.httpClient.Transport = roundTripFunc(func(r *http.Request) (*http.Response, error) {
		if r.URL.Path != "/detect" {
			t.Fatalf("unexpected path: %s", r.URL.Path)
		}
		body := `{"ok":true,"has_face":true,"face_count":1,"det_score":0.92,"img_w":288,"img_h":384,"box":{"x":62,"y":78,"w":164,"h":212},"raw_yaw_deg":14.5,"pitch_ratio":0.54,"roll_deg":1.2}`
		return &http.Response{
			StatusCode: http.StatusOK,
			Header:     make(http.Header),
			Body:       io.NopCloser(strings.NewReader(body)),
		}, nil
	})

	res, err := c.DetectFrame(context.Background(), []byte("fake-jpeg"))
	if err != nil {
		t.Fatalf("DetectFrame failed: %v", err)
	}
	if !res.HasFace || res.Box == nil || res.Box.W != 164 || res.RawYawDeg != 14.5 {
		t.Fatalf("unexpected DetectFrameResult: %+v", res)
	}
}
