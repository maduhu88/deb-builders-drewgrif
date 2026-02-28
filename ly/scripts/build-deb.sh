#!/bin/bash
set -euo pipefail

_current_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
_root_dir="$(cd "$_current_dir/.." && pwd)"

# Configuration
ZIG_VERSION="0.15.2"
DEBIAN_DIST="${2:-trixie}"
BUILD_VERSION="1"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

info()  { echo -e "${BLUE}::${NC} $*"; }
ok()    { echo -e "${GREEN}::${NC} $*"; }
warn()  { echo -e "${YELLOW}:: WARNING:${NC} $*"; }
err()   { echo -e "${RED}:: ERROR:${NC} $*" >&2; }

if [ -z "${1:-}" ]; then
    info "Fetching latest ly version from GitHub..."
    # ly uses tags without formal GitHub releases, so query the tags API
    LATEST=$(curl -s https://api.github.com/repos/fairyglade/ly/tags \
        | grep '"name"' | head -1 | sed -E 's/.*"v?([^"]+)".*/\1/' || echo "1.3.2")
    read -p "Enter ly version [${LATEST}]: " LY_VERSION
    LY_VERSION="${LY_VERSION:-$LATEST}"
else
    LY_VERSION="${1#v}"  # Strip leading 'v' if present
fi

echo -e "\n${BOLD}=========================================="
echo "  ly ${LY_VERSION} Package Builder"
echo "  Target: Debian ${DEBIAN_DIST}"
echo "  Zig: ${ZIG_VERSION}"
echo -e "==========================================${NC}\n"

# Check for Docker
if ! command -v docker &>/dev/null; then
    err "Docker is not installed."
    echo "  sudo apt install docker.io"
    echo "  sudo usermod -aG docker \$USER"
    exit 1
fi

# Clean up old builds
info "Cleaning up old builds..."
find "$_root_dir" -maxdepth 1 \( -name "ly_*.deb" -o -name "ly_*.buildinfo" -o -name "ly_*.changes" \) -type f -delete 2>/dev/null || true

# Build in Docker
echo ""
info "Building Docker image (this will take a while on first run)..."
docker build "$_root_dir" \
    -t "ly-builder-${DEBIAN_DIST}" \
    --build-arg LY_VERSION="$LY_VERSION" \
    --build-arg ZIG_VERSION="$ZIG_VERSION" \
    --build-arg DEBIAN_DIST="$DEBIAN_DIST" \
    --build-arg BUILD_VERSION="$BUILD_VERSION"

# Extract the .deb from the container
echo ""
info "Extracting .deb package..."
CONTAINER_ID=$(docker create "ly-builder-${DEBIAN_DIST}")
docker cp "$CONTAINER_ID:/ly.deb" "$_root_dir/ly_${LY_VERSION}-${BUILD_VERSION}_amd64.deb"
docker cp "$CONTAINER_ID:/ly.buildinfo" "$_root_dir/ly_${LY_VERSION}-${BUILD_VERSION}_amd64.buildinfo" 2>/dev/null || true
docker cp "$CONTAINER_ID:/ly.changes" "$_root_dir/ly_${LY_VERSION}-${BUILD_VERSION}_amd64.changes" 2>/dev/null || true
docker rm "$CONTAINER_ID" >/dev/null

DEB_FILE="ly_${LY_VERSION}-${BUILD_VERSION}_amd64.deb"

echo ""
echo -e "${GREEN}${BOLD}=========================================="
echo "  SUCCESS!"
echo -e "==========================================${NC}"
ls -lh "$_root_dir/$DEB_FILE"

echo ""
echo "To install:"
echo "  sudo apt install ./$DEB_FILE"
echo ""
echo -e "${YELLOW}Note:${NC} During install, you will be asked whether to make ly"
echo "the default display manager. If yes, any existing DM and getty@tty2"
echo "will be disabled automatically. Just reboot when ready."
echo ""
echo "To add to your butterrepo:"
echo "  cp $_root_dir/$DEB_FILE ~/Codeberg/butterrepo/pool/main/"
