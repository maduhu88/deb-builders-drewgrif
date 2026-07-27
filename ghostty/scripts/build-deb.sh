#!/bin/bash
set -euo pipefail

_current_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
_root_dir="$(cd "$_current_dir/.." && pwd)"

# Configuration
ZIG_VERSION="0.15.2"
DEBIAN_DIST="${2:-trixie}"
BUILD_VERSION="1"

if [ -z "${1:-}" ]; then
    echo "Fetching latest Ghostty version from GitHub..."
    LATEST=$(curl -s https://api.github.com/repos/ghostty-org/ghostty/releases/latest | grep '"tag_name":' | sed -E 's/.*"v?([^"]+)".*/\1/' || echo "1.2.3")
    read -p "Enter Ghostty version [${LATEST}]: " GHOSTTY_VERSION
    GHOSTTY_VERSION="${GHOSTTY_VERSION:-$LATEST}"
else
    GHOSTTY_VERSION="$1"
fi

echo "=========================================="
echo "  Ghostty ${GHOSTTY_VERSION} Package Builder"
echo "  Target: Debian ${DEBIAN_DIST}"
echo "  Zig: ${ZIG_VERSION}"
echo "=========================================="
echo

# Check for Docker
if ! command -v docker &> /dev/null; then
    echo "Error: Docker is not installed."
    echo "  sudo apt install docker.io"
    echo "  sudo usermod -aG docker $USER"
    exit 1
fi

# Clean up old builds
echo "Cleaning up old builds..."
find "$_root_dir" -maxdepth 1 -name "ghostty_*.deb" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "ghostty_*.buildinfo" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "ghostty_*.changes" -type f -delete 2>/dev/null || true

# Build in Docker
echo "Building Docker image (this will take a while on first run)..."
docker build "$_root_dir" \
    --no-cache \
    -t "ghostty-builder-${DEBIAN_DIST}" \
    --build-arg GHOSTTY_VERSION="$GHOSTTY_VERSION" \
    --build-arg ZIG_VERSION="$ZIG_VERSION" \
    --build-arg DEBIAN_DIST="$DEBIAN_DIST" \
    --build-arg BUILD_VERSION="$BUILD_VERSION"

# Extract the .deb from the container
echo ""
echo "Extracting .deb package..."
CONTAINER_ID=$(docker create "ghostty-builder-${DEBIAN_DIST}")
docker cp "$CONTAINER_ID:/ghostty.deb" "$_root_dir/ghostty_${GHOSTTY_VERSION}-${BUILD_VERSION}_amd64.deb"
docker cp "$CONTAINER_ID:/ghostty.buildinfo" "$_root_dir/ghostty_${GHOSTTY_VERSION}-${BUILD_VERSION}_amd64.buildinfo" 2>/dev/null || true
docker cp "$CONTAINER_ID:/ghostty.changes" "$_root_dir/ghostty_${GHOSTTY_VERSION}-${BUILD_VERSION}_amd64.changes" 2>/dev/null || true
docker rm "$CONTAINER_ID" >/dev/null

# Update local changelog to match what was built
printf 'ghostty (%s-%s) unstable; urgency=medium\n\n  * Built from upstream source release %s\n\n -- justaguylinux <jag@justaguylinux.com>  %s\n' \
    "${GHOSTTY_VERSION}" "${BUILD_VERSION}" "${GHOSTTY_VERSION}" "$(date -R)" \
    > "$_root_dir/debian/changelog"

echo ""
echo "=========================================="
echo "  SUCCESS!"
echo "=========================================="
ls -lh "$_root_dir"/ghostty_*.deb | tail -1

echo ""
echo "To install:"
echo "  sudo apt install $_root_dir/ghostty_${GHOSTTY_VERSION}-${BUILD_VERSION}_amd64.deb"
echo ""
echo "To add to your butterrepo:"
echo "  cp $_root_dir/ghostty_${GHOSTTY_VERSION}-${BUILD_VERSION}_amd64.deb ~/ButterForge/butterrepo/pool/main/"
