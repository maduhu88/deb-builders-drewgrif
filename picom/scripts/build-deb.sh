#!/bin/bash
set -euo pipefail

_current_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
_root_dir="$(cd "$_current_dir/.." && pwd)"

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

# Detect architecture
ARCH="$(dpkg --print-architecture)"

# Version selection
if [ -z "${1:-}" ]; then
    info "Fetching latest picom version from GitHub..."
    LATEST=$(curl -s https://api.github.com/repos/yshui/picom/releases/latest \
        | grep '"tag_name":' | sed -E 's/.*"v?([^"]+)".*/\1/' || echo "13")
    read -p "Enter picom version [${LATEST}]: " PICOM_VERSION
    PICOM_VERSION="${PICOM_VERSION:-$LATEST}"
else
    PICOM_VERSION="${1#v}"  # Strip leading 'v' if present
fi

BUILD_VERSION="1"

echo -e "\n${BOLD}=========================================="
echo "  picom ${PICOM_VERSION} Package Builder"
echo "  Arch: ${ARCH}"
echo "  Deb version: ${PICOM_VERSION}-${BUILD_VERSION}"
echo -e "==========================================${NC}\n"

# Dependency checking
check_dependencies() {
    local missing=()

    # Build tools (check by command)
    local -A commands=(
        [dpkg-buildpackage]="build-essential debhelper devscripts"
        [meson]="meson"
        [ninja]="ninja-build"
    )

    for cmd in "${!commands[@]}"; do
        command -v "$cmd" &>/dev/null || missing+=("${commands[$cmd]}")
    done

    # Header-only libs (no pkg-config)
    [ -f /usr/include/uthash.h ] || missing+=("uthash-dev")
    [ -f /usr/include/ev.h ] || missing+=("libev-dev")

    # Libraries (check by pkg-config name)
    local -A libs=(
        [libconfig]="libconfig-dev"
        [dbus-1]="libdbus-1-dev"
        [egl]="libegl-dev"
        [gl]="libgl-dev"
        [epoxy]="libepoxy-dev"
        [libpcre2-8]="libpcre2-dev"
        [pixman-1]="libpixman-1-dev"
        [x11-xcb]="libx11-xcb-dev"
        [xcb]="libxcb1-dev"
        [xcb-composite]="libxcb-composite0-dev"
        [xcb-damage]="libxcb-damage0-dev"
        [xcb-dpms]="libxcb-dpms0-dev"
        [xcb-glx]="libxcb-glx0-dev"
        [xcb-image]="libxcb-image0-dev"
        [xcb-present]="libxcb-present-dev"
        [xcb-randr]="libxcb-randr0-dev"
        [xcb-render]="libxcb-render0-dev"
        [xcb-renderutil]="libxcb-render-util0-dev"
        [xcb-shape]="libxcb-shape0-dev"
        [xcb-util]="libxcb-util-dev"
        [xcb-xfixes]="libxcb-xfixes0-dev"
        [xext]="libxext-dev"
    )

    for lib in "${!libs[@]}"; do
        pkg-config --exists "$lib" 2>/dev/null || missing+=("${libs[$lib]}")
    done

    if [ ${#missing[@]} -gt 0 ]; then
        err "Missing build dependencies:"
        echo "  sudo apt install ${missing[*]}"
        exit 1
    fi
}

info "Checking dependencies..."
check_dependencies
ok "All dependencies found"

# Clean up old builds
info "Cleaning old build artifacts..."
find "$_root_dir" -maxdepth 1 \( -name "picom_*.deb" -o -name "picom_*.buildinfo" -o -name "picom_*.changes" \) -type f -delete 2>/dev/null || true
rm -rf "$_root_dir/staging" 2>/dev/null || true

# Download source tarball if not present
TARBALL="picom-${PICOM_VERSION}.tar.gz"
TARBALL_URL="https://github.com/yshui/picom/archive/refs/tags/v${PICOM_VERSION}.tar.gz"

if [ ! -f "$_root_dir/$TARBALL" ]; then
    info "Downloading picom ${PICOM_VERSION} source..."
    wget -q --show-progress -O "$_root_dir/$TARBALL" "$TARBALL_URL" || {
        err "Failed to download picom source tarball"
        exit 1
    }
else
    ok "Using existing $TARBALL"
fi

# Create temporary build directory
BUILD_DIR=$(mktemp -d)
trap "rm -rf $BUILD_DIR" EXIT

# Extract source
info "Extracting source..."
tar -xzf "$_root_dir/$TARBALL" -C "$BUILD_DIR"

SRC_DIR=$(find "$BUILD_DIR" -maxdepth 1 -type d -name "picom-*" | head -1)
if [ -z "$SRC_DIR" ]; then
    err "Could not find extracted source directory"
    exit 1
fi

# Build picom
echo ""
info "Building picom ${PICOM_VERSION}..."
cd "$SRC_DIR"

meson setup --buildtype=release --prefix=/usr build
ninja -C build

# Install to staging
info "Installing to staging..."
STAGING_DIR="$_root_dir/staging"
mkdir -p "$STAGING_DIR"
DESTDIR="$STAGING_DIR" ninja -C build install

# Update debian changelog
echo ""
info "Building Debian package..."
cd "$_root_dir"

cat > debian/changelog <<EOF
picom (${PICOM_VERSION}-${BUILD_VERSION}) unstable; urgency=medium

  * Built from upstream source release ${PICOM_VERSION}

 -- justaguylinux <jag@justaguylinux.com>  $(date -R)
EOF

# Build the package
dpkg-buildpackage -us -uc -b

# Move the built package to root directory
mv ../*.deb "$_root_dir/" 2>/dev/null || true
mv ../*.buildinfo "$_root_dir/" 2>/dev/null || true
mv ../*.changes "$_root_dir/" 2>/dev/null || true

# Clean up staging
rm -rf "$_root_dir/staging"

DEB_FILE="picom_${PICOM_VERSION}-${BUILD_VERSION}_${ARCH}.deb"

echo ""
echo -e "${GREEN}${BOLD}=========================================="
echo "  SUCCESS!"
echo -e "==========================================${NC}"
ls -lh "$_root_dir/$DEB_FILE" 2>/dev/null || ls -lh "$_root_dir"/picom_*.deb 2>/dev/null | tail -1

echo ""
echo "To install:"
echo "  sudo apt install ./$DEB_FILE"
echo ""
echo "To add to your butterrepo:"
echo "  cp $_root_dir/$DEB_FILE ~/ButterForge/butterrepo/pool/main/"
