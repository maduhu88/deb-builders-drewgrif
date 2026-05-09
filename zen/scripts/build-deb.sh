#!/bin/bash
set -euo pipefail

_current_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
_root_dir="$(cd "$_current_dir/.." && pwd)"

UBUNTU_DIST="${2:-24.04}"
BUILD_VERSION="1"

if [ -z "${1:-}" ]; then
    echo "Fetching latest Zen Browser version from GitHub..."
    LATEST=$(curl -s https://api.github.com/repos/zen-browser/desktop/releases/latest | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/' || echo "1.19.12b")
    read -p "Enter Zen Browser version [${LATEST}]: " ZEN_VERSION
    ZEN_VERSION="${ZEN_VERSION:-$LATEST}"
else
    ZEN_VERSION="$1"
fi

echo "=========================================="
echo "  Zen Browser ${ZEN_VERSION} Package Builder"
echo "  Target: Ubuntu ${UBUNTU_DIST}"
echo "=========================================="
echo

if ! command -v docker &> /dev/null; then
    echo "Error: Docker is not installed."
    echo "  sudo apt install docker.io"
    echo "  sudo usermod -aG docker $USER"
    exit 1
fi

echo "Cleaning up old builds..."
find "$_root_dir" -maxdepth 1 -name "zen-browser_*.deb" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "zen-browser_*.buildinfo" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "zen-browser_*.changes" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "zen.linux-*.tar.xz" -type f -delete 2>/dev/null || true

echo "Building Docker image..."
docker build "$_root_dir" \
    -t "zen-builder-${UBUNTU_DIST}" \
    --build-arg ZEN_VERSION="$ZEN_VERSION" \
    --build-arg UBUNTU_DIST="$UBUNTU_DIST" \
    --build-arg BUILD_VERSION="$BUILD_VERSION"

echo ""
echo "Extracting .deb package..."
CONTAINER_ID=$(docker create "zen-builder-${UBUNTU_DIST}")
docker cp "$CONTAINER_ID:/zen.deb" "$_root_dir/zen-browser_${ZEN_VERSION}-${BUILD_VERSION}_amd64.deb"
docker cp "$CONTAINER_ID:/zen.buildinfo" "$_root_dir/zen-browser_${ZEN_VERSION}-${BUILD_VERSION}_amd64.buildinfo" 2>/dev/null || true
docker cp "$CONTAINER_ID:/zen.changes" "$_root_dir/zen-browser_${ZEN_VERSION}-${BUILD_VERSION}_amd64.changes" 2>/dev/null || true
docker rm "$CONTAINER_ID" >/dev/null

echo ""
echo "=========================================="
echo "  SUCCESS!"
echo "=========================================="
ls -lh "$_root_dir"/zen-browser_*.deb | tail -1

echo ""
echo "To install:"
echo "  sudo apt install $_root_dir/zen-browser_${ZEN_VERSION}-${BUILD_VERSION}_amd64.deb"
