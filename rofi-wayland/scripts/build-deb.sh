#!/bin/bash
set -euo pipefail

_current_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
_root_dir="$(cd "$_current_dir/.." && pwd)"

# Configuration
if [ -z "${1:-}" ]; then
    echo "Fetching latest rofi-wayland version from GitHub..."
    LATEST=$(curl -s https://api.github.com/repos/lbonn/rofi/releases/latest | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/' || echo "1.7.9+wayland1")
    read -p "Enter rofi-wayland version [${LATEST}]: " ROFI_VERSION
    ROFI_VERSION="${ROFI_VERSION:-$LATEST}"
else
    ROFI_VERSION="$1"
fi

# dpkg doesn't allow '+' in version strings, replace with '.'
DEB_VERSION=$(echo "$ROFI_VERSION" | tr '+' '.')
BUILD_VERSION="1"

echo "=========================================="
echo "  rofi-wayland ${ROFI_VERSION} Package Builder"
echo "  Deb version: ${DEB_VERSION}-${BUILD_VERSION}"
echo "=========================================="
echo

# Check if required tools are installed
check_dependencies() {
    local missing=()

    if ! command -v dpkg-buildpackage &> /dev/null; then
        missing+=("build-essential debhelper devscripts")
    fi

    if ! command -v meson &> /dev/null; then
        missing+=("meson")
    fi

    if ! command -v ninja &> /dev/null; then
        missing+=("ninja-build")
    fi

    if ! command -v bison &> /dev/null; then
        missing+=("bison")
    fi

    if ! command -v flex &> /dev/null; then
        missing+=("flex")
    fi

    if ! pkg-config --exists pangocairo 2>/dev/null; then
        missing+=("libpango1.0-dev")
    fi

    if ! pkg-config --exists cairo 2>/dev/null; then
        missing+=("libcairo2-dev")
    fi

    if ! pkg-config --exists glib-2.0 2>/dev/null; then
        missing+=("libglib2.0-dev")
    fi

    if ! pkg-config --exists gdk-pixbuf-2.0 2>/dev/null; then
        missing+=("libgdk-pixbuf-2.0-dev")
    fi

    if ! pkg-config --exists libstartup-notification-1.0 2>/dev/null; then
        missing+=("libstartup-notification0-dev")
    fi

    if ! pkg-config --exists xkbcommon 2>/dev/null; then
        missing+=("libxkbcommon-dev")
    fi

    if ! pkg-config --exists xkbcommon-x11 2>/dev/null; then
        missing+=("libxkbcommon-x11-dev")
    fi

    if ! pkg-config --exists wayland-client 2>/dev/null; then
        missing+=("libwayland-dev")
    fi

    if ! pkg-config --exists wayland-protocols 2>/dev/null; then
        missing+=("wayland-protocols")
    fi

    if ! pkg-config --exists xcb-xkb 2>/dev/null; then
        missing+=("libxcb-xkb-dev")
    fi

    if ! pkg-config --exists xcb-randr 2>/dev/null; then
        missing+=("libxcb-randr0-dev")
    fi

    if ! pkg-config --exists xcb-xinerama 2>/dev/null; then
        missing+=("libxcb-xinerama0-dev")
    fi

    if ! pkg-config --exists xcb-ewmh 2>/dev/null; then
        missing+=("libxcb-ewmh-dev")
    fi

    if ! pkg-config --exists xcb-icccm 2>/dev/null; then
        missing+=("libxcb-icccm4-dev")
    fi

    if ! pkg-config --exists xcb-cursor 2>/dev/null; then
        missing+=("libxcb-cursor-dev")
    fi

    if ! pkg-config --exists xcb-util 2>/dev/null; then
        missing+=("libxcb-util-dev")
    fi

    if ! pkg-config --exists xcb-keysyms 2>/dev/null; then
        missing+=("libxcb-keysyms1-dev")
    fi

    if [ ${#missing[@]} -gt 0 ]; then
        echo "Error: Missing build dependencies. Please install:"
        echo "  sudo apt install ${missing[*]}"
        exit 1
    fi
}

echo "Checking dependencies..."
check_dependencies

# Clean up old builds
echo "Cleaning up old builds..."
find "$_root_dir" -maxdepth 1 -name "rofi-wayland_*.deb" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "rofi-wayland_*.buildinfo" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "rofi-wayland_*.changes" -type f -delete 2>/dev/null || true
rm -rf "$_root_dir/staging" 2>/dev/null || true

# Download source tarball if not present
TARBALL="rofi-${ROFI_VERSION}.tar.xz"
TARBALL_URL="https://github.com/lbonn/rofi/releases/download/${ROFI_VERSION}/${TARBALL}"

if [ ! -f "$_root_dir/$TARBALL" ]; then
    echo "Downloading $TARBALL..."
    wget -P "$_root_dir" "$TARBALL_URL" || {
        # Try .tar.gz if .tar.xz not available
        TARBALL="rofi-${ROFI_VERSION}.tar.gz"
        TARBALL_URL="https://github.com/lbonn/rofi/releases/download/${ROFI_VERSION}/${TARBALL}"
        echo "Trying .tar.gz instead..."
        wget -P "$_root_dir" "$TARBALL_URL"
    }
else
    echo "Using existing $TARBALL"
fi

# Create temporary build directory
BUILD_DIR=$(mktemp -d)
trap "rm -rf $BUILD_DIR" EXIT

echo "Using build directory: $BUILD_DIR"

# Extract source
echo "Extracting source..."
if [[ "$TARBALL" == *.tar.xz ]]; then
    tar -xJf "$_root_dir/$TARBALL" -C "$BUILD_DIR"
elif [[ "$TARBALL" == *.tar.gz ]]; then
    tar -xzf "$_root_dir/$TARBALL" -C "$BUILD_DIR"
fi

# Find the extracted directory
SRC_DIR=$(find "$BUILD_DIR" -maxdepth 1 -type d -name "rofi-*" | head -1)
if [ -z "$SRC_DIR" ]; then
    echo "Error: Could not find extracted source directory"
    exit 1
fi

# Build rofi-wayland
echo ""
echo "=== Building rofi-wayland ${ROFI_VERSION} ==="
cd "$SRC_DIR"

meson setup --buildtype=release --prefix=/usr build
ninja -C build

# Install to staging
echo "Installing to staging..."
STAGING_DIR="$_root_dir/staging"
mkdir -p "$STAGING_DIR"
DESTDIR="$STAGING_DIR" ninja -C build install

# Update debian changelog
echo ""
echo "=== Building Debian Package ==="
cd "$_root_dir"

cat > debian/changelog <<EOF
rofi-wayland (${DEB_VERSION}-${BUILD_VERSION}) unstable; urgency=medium

  * Built from upstream source release ${ROFI_VERSION}

 -- justaguylinux <jag@justaguylinux.com>  $(date -R)
EOF

# Build the package
echo "Running dpkg-buildpackage..."
dpkg-buildpackage -us -uc -b

# Move the built package to root directory
echo "Moving package to $_root_dir..."
mv ../*.deb "$_root_dir/" 2>/dev/null || true
mv ../*.buildinfo "$_root_dir/" 2>/dev/null || true
mv ../*.changes "$_root_dir/" 2>/dev/null || true

# Clean up staging
rm -rf "$_root_dir/staging"

echo ""
echo "=========================================="
echo "  SUCCESS!"
echo "=========================================="
ls -lh "$_root_dir"/rofi-wayland_*.deb 2>/dev/null | tail -1

echo ""
echo "To install:"
echo "  sudo apt install $_root_dir/rofi-wayland_${DEB_VERSION}-${BUILD_VERSION}_amd64.deb"
echo ""
echo "To add to your butterrepo:"
echo "  cp $_root_dir/rofi-wayland_${DEB_VERSION}-${BUILD_VERSION}_amd64.deb ~/Codeberg/butterrepo/pool/main/"
