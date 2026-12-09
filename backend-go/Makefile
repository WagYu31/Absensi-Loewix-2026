.PHONY: test run build-mac build-linux

# macOS 15+/26 memerlukan external linker untuk Go 1.22 agar binary memiliki LC_UUID
MAC_LDFLAGS := -ldflags="-linkmode=external"

test:
	go test -v $(MAC_LDFLAGS) ./...

run:
	go run $(MAC_LDFLAGS) ./cmd/server

build-mac:
	go build $(MAC_LDFLAGS) -o bin/absensi-api-mac ./cmd/server

build-linux:
	CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags="-s -w" -o bin/absensi-api-linux-amd64 ./cmd/server
