#!/usr/bin/env bash
# Builds dist/Foliage.html and dist/Foliage.exe. Needs Node and Go; works from any computer.
set -euo pipefail
cd "$(dirname "$0")"
node build.mjs
cp dist/Foliage.html desktop/
cd desktop
CGO_ENABLED=0 GOOS=windows GOARCH=amd64 go build -trimpath -ldflags "-H windowsgui -s -w" -o ../dist/Foliage.exe .
