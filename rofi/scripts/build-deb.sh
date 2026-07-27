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
    info "Fetching latest rofi version from GitHub..."
    LATEST=$(curl -s https://api.github.com/repos/davatorium/rofi/releases/latest \
        | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/' || echo "2.0.0")
    read -p "Enter rofi version [${LATEST}]: " ROFI_VERSION
    ROFI_VERSION="${ROFI_VERSION:-$LATEST}"
else
    ROFI_VERSION="$1"
fi

BUILD_VERSION="1"

echo -e "\n${BOLD}=========================================="
echo "  rofi ${ROFI_VERSION} Package Builder"
echo "  Arch: ${ARCH}"
echo "  Deb version: ${ROFI_VERSION}-${BUILD_VERSION}"
echo -e "==========================================${NC}\n"

# Dependency checking
check_dependencies() {
    local missing=()

    # Build tools (check by command)
    local -A commands=(
        [dpkg-buildpackage]="build-essential debhelper devscripts"
        [meson]="meson"
        [ninja]="ninja-build"
        [bison]="bison"
        [flex]="flex"
    )

    for cmd in "${!commands[@]}"; do
        command -v "$cmd" &>/dev/null || missing+=("${commands[$cmd]}")
    done

    # Libraries (check by pkg-config name)
    local -A libs=(
        [pangocairo]="libpango1.0-dev"
        [cairo]="libcairo2-dev"
        [glib-2.0]="libglib2.0-dev"
        [gdk-pixbuf-2.0]="libgdk-pixbuf-2.0-dev"
        [libstartup-notification-1.0]="libstartup-notification0-dev"
        [xkbcommon]="libxkbcommon-dev"
        [xkbcommon-x11]="libxkbcommon-x11-dev"
        [wayland-client]="libwayland-dev"
        [wayland-protocols]="wayland-protocols"
        [xcb-xkb]="libxcb-xkb-dev"
        [xcb-randr]="libxcb-randr0-dev"
        [xcb-ewmh]="libxcb-ewmh-dev"
        [xcb-icccm]="libxcb-icccm4-dev"
        [xcb-cursor]="libxcb-cursor-dev"
        [xcb-util]="libxcb-util-dev"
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
find "$_root_dir" -maxdepth 1 \( -name "rofi_*.deb" -o -name "rofi_*.buildinfo" -o -name "rofi_*.changes" \) -type f -delete 2>/dev/null || true
rm -rf "$_root_dir/staging" 2>/dev/null || true

# Download source tarball if not present
TARBALL="rofi-${ROFI_VERSION}.tar.xz"
TARBALL_URL="https://github.com/davatorium/rofi/releases/download/${ROFI_VERSION}/${TARBALL}"

if [ ! -f "$_root_dir/$TARBALL" ]; then
    info "Downloading $TARBALL..."
    wget -q --show-progress -P "$_root_dir" "$TARBALL_URL" || {
        TARBALL="rofi-${ROFI_VERSION}.tar.gz"
        TARBALL_URL="https://github.com/davatorium/rofi/releases/download/${ROFI_VERSION}/${TARBALL}"
        warn "tar.xz not found, trying tar.gz..."
        wget -q --show-progress -P "$_root_dir" "$TARBALL_URL"
    }
else
    ok "Using existing $TARBALL"
fi

# Create temporary build directory
BUILD_DIR=$(mktemp -d)
trap "rm -rf $BUILD_DIR" EXIT

# Extract source
info "Extracting source..."
if [[ "$TARBALL" == *.tar.xz ]]; then
    tar -xJf "$_root_dir/$TARBALL" -C "$BUILD_DIR"
elif [[ "$TARBALL" == *.tar.gz ]]; then
    tar -xzf "$_root_dir/$TARBALL" -C "$BUILD_DIR"
fi

SRC_DIR=$(find "$BUILD_DIR" -maxdepth 1 -type d -name "rofi-*" | head -1)
if [ -z "$SRC_DIR" ]; then
    err "Could not find extracted source directory"
    exit 1
fi

# Build rofi
echo ""
info "Building rofi ${ROFI_VERSION}..."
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
rofi (${ROFI_VERSION}-${BUILD_VERSION}) unstable; urgency=medium

  * Built from upstream source release ${ROFI_VERSION}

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

DEB_FILE="rofi_${ROFI_VERSION}-${BUILD_VERSION}_${ARCH}.deb"

echo ""
echo -e "${GREEN}${BOLD}=========================================="
echo "  SUCCESS!"
echo -e "==========================================${NC}"
ls -lh "$_root_dir/$DEB_FILE" 2>/dev/null || ls -lh "$_root_dir"/rofi_*.deb 2>/dev/null | tail -1

echo ""
echo "To install:"
echo "  sudo apt install ./$DEB_FILE"
echo ""
echo "To add to your butterrepo:"
echo "  cp $_root_dir/$DEB_FILE ~/ButterForge/butterrepo/pool/main/"
