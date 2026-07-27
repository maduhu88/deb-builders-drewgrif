#!/bin/bash
set -euo pipefail

_current_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
_root_dir="$(cd "$_current_dir/.." && pwd)"

# Configuration
DEBIAN_DIST="${2:-trixie}"
BUILD_VERSION="1"

if [ -z "${1:-}" ]; then
    echo "Fetching latest Quickshell version from git.outfoxxed.me..."
    LATEST=$(curl -s "https://git.outfoxxed.me/api/v1/repos/quickshell/quickshell/tags?limit=1" \
        | grep -o '"name":"[^"]*"' | head -1 \
        | sed -E 's/.*"v?([^"]+)".*/\1/' || echo "0.3.0")
    read -p "Enter Quickshell version [${LATEST}]: " QUICKSHELL_VERSION
    QUICKSHELL_VERSION="${QUICKSHELL_VERSION:-$LATEST}"
else
    QUICKSHELL_VERSION="${1#v}"
fi

echo "=========================================="
echo "  Quickshell ${QUICKSHELL_VERSION} Package Builder"
echo "  Target: Debian ${DEBIAN_DIST}"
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
find "$_root_dir" -maxdepth 1 -name "quickshell_*.deb"       -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "quickshell_*.buildinfo" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "quickshell_*.changes"   -type f -delete 2>/dev/null || true

# Build in Docker
echo "Building Docker image (this will take a while on first run)..."
docker build "$_root_dir" \
    --no-cache \
    -t "quickshell-builder-${DEBIAN_DIST}" \
    --build-arg QUICKSHELL_VERSION="$QUICKSHELL_VERSION" \
    --build-arg DEBIAN_DIST="$DEBIAN_DIST" \
    --build-arg BUILD_VERSION="$BUILD_VERSION"

# Extract the .deb from the container
echo ""
echo "Extracting .deb package..."
CONTAINER_ID=$(docker create "quickshell-builder-${DEBIAN_DIST}")
docker cp "$CONTAINER_ID:/quickshell.deb" "$_root_dir/quickshell_${QUICKSHELL_VERSION}-${BUILD_VERSION}_amd64.deb"
docker cp "$CONTAINER_ID:/quickshell.buildinfo" "$_root_dir/quickshell_${QUICKSHELL_VERSION}-${BUILD_VERSION}_amd64.buildinfo" 2>/dev/null || true
docker cp "$CONTAINER_ID:/quickshell.changes" "$_root_dir/quickshell_${QUICKSHELL_VERSION}-${BUILD_VERSION}_amd64.changes" 2>/dev/null || true
docker rm "$CONTAINER_ID" >/dev/null

# Update local changelog to match what was built
printf 'quickshell (%s-%s) unstable; urgency=medium\n\n  * Built from upstream source release v%s\n\n -- justaguylinux <jag@justaguylinux.com>  %s\n' \
    "${QUICKSHELL_VERSION}" "${BUILD_VERSION}" "${QUICKSHELL_VERSION}" "$(date -R)" \
    > "$_root_dir/debian/changelog"

echo ""
echo "=========================================="
echo "  SUCCESS!"
echo "=========================================="
ls -lh "$_root_dir"/quickshell_*.deb | tail -1

echo ""
echo "To install:"
echo "  sudo apt install $_root_dir/quickshell_${QUICKSHELL_VERSION}-${BUILD_VERSION}_amd64.deb"
echo ""
echo "To add to your butterrepo:"
echo "  cp $_root_dir/quickshell_${QUICKSHELL_VERSION}-${BUILD_VERSION}_amd64.deb ~/ButterForge/butterrepo/pool/main/"
