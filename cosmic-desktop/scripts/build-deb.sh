#!/bin/bash
set -euo pipefail

_current_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
_root_dir="$(cd "$_current_dir/.." && pwd)"

# Configuration
RUST_VERSION="1.95.0"
DEBIAN_DIST="${2:-trixie}"
# Debian revision of the packaging (3rd arg, default 1). Pass a higher number
# for packaging-only rebuilds of an already-published upstream version, e.g.:
#   ./scripts/build-deb.sh 1.4.0 trixie 2
BUILD_VERSION="${3:-1}"

if [ -z "${1:-}" ]; then
    echo "Fetching latest cosmic-epoch version from GitHub..."
    LATEST=$(curl -s https://api.github.com/repos/pop-os/cosmic-epoch/tags \
        | grep '"name":' | head -1 \
        | sed -E 's/.*"epoch-([^"]+)".*/\1/' || echo "1.0.15")
    read -p "Enter COSMIC version [${LATEST}]: " COSMIC_VERSION
    COSMIC_VERSION="${COSMIC_VERSION:-$LATEST}"
else
    COSMIC_VERSION="${1#epoch-}"
fi

echo "=========================================="
echo "  COSMIC Desktop ${COSMIC_VERSION} Package Builder"
echo "  Target: Debian ${DEBIAN_DIST}"
echo "  Rust:   ${RUST_VERSION}"
echo "  NOTE: this is a LARGE, LONG build (full DE)."
echo "=========================================="
echo

if ! command -v docker &> /dev/null; then
    echo "Error: Docker is not installed."
    echo "  sudo apt install docker.io"
    echo "  sudo usermod -aG docker $USER"
    exit 1
fi

# Clean up old builds (all cosmic-* binary packages produced by this source)
echo "Cleaning up old builds..."
find "$_root_dir" -maxdepth 1 -name "cosmic-*.deb"       -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "cosmic-*.buildinfo" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "cosmic-*.changes"   -type f -delete 2>/dev/null || true

echo "Building Docker image (this will take a long time on first run)..."
docker build "$_root_dir" \
    --no-cache \
    -t "cosmic-desktop-builder-${DEBIAN_DIST}" \
    --build-arg COSMIC_VERSION="$COSMIC_VERSION" \
    --build-arg RUST_VERSION="$RUST_VERSION" \
    --build-arg DEBIAN_DIST="$DEBIAN_DIST" \
    --build-arg BUILD_VERSION="$BUILD_VERSION"

echo ""
echo "Extracting .deb packages..."
CONTAINER_ID=$(docker create "cosmic-desktop-builder-${DEBIAN_DIST}")
# Copy the whole /out directory contents (all binary packages + metadata).
docker cp "$CONTAINER_ID:/out/." "$_root_dir/"
docker rm "$CONTAINER_ID" >/dev/null

# Update local changelog to match what was built
printf 'cosmic-desktop (%s-%s) unstable; urgency=medium\n\n  * Built from upstream source release epoch-%s\n  * Backport cosmic-notifications 7837e494: delay popup creation until the\n    parent size is available. Fixes near-simultaneous notifications sending a\n    0x0 xdg_positioner anchor rect and crashing cosmic-panel and all applets.\n\n -- justaguylinux <jag@justaguylinux.com>  %s\n' \
    "${COSMIC_VERSION}" "${BUILD_VERSION}" "${COSMIC_VERSION}" "$(date -R)" \
    > "$_root_dir/debian/changelog"

echo ""
echo "=========================================="
echo "  SUCCESS!"
echo "=========================================="
ls -lh "$_root_dir"/cosmic-*.deb

echo ""
echo "To install the full desktop:"
echo "  sudo apt install $_root_dir/cosmic-desktop_${COSMIC_VERSION}-${BUILD_VERSION}_all.deb \\"
echo "                   $_root_dir/cosmic-*_${COSMIC_VERSION}-${BUILD_VERSION}_*.deb"
echo ""
echo "To add to your butterrepo:"
echo "  cp $_root_dir/cosmic-*.deb ~/ButterForge/butterrepo/pool/main/"
