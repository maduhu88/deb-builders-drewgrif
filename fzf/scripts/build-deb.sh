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
case "$ARCH" in
    amd64) FZF_ARCH="linux_amd64" ;;
    arm64) FZF_ARCH="linux_arm64" ;;
    armhf) FZF_ARCH="linux_armv7" ;;
    *)     err "Unsupported architecture: $ARCH"; exit 1 ;;
esac

# Version selection
if [ -z "${1:-}" ]; then
    info "Fetching latest fzf version from GitHub..."
    LATEST=$(curl -s https://api.github.com/repos/junegunn/fzf/releases/latest \
        | grep '"tag_name":' | sed -E 's/.*"v?([^"]+)".*/\1/' || echo "0.61.1")
    read -p "Enter fzf version [${LATEST}]: " FZF_VERSION
    FZF_VERSION="${FZF_VERSION:-$LATEST}"
else
    FZF_VERSION="$1"
fi

BUILD_VERSION="1"

echo -e "\n${BOLD}=========================================="
echo "  fzf ${FZF_VERSION} Package Builder"
echo "  Arch: ${ARCH}"
echo "  Deb version: ${FZF_VERSION}-${BUILD_VERSION}"
echo -e "==========================================${NC}\n"

# Check if required tools are installed
if ! command -v dpkg-buildpackage &> /dev/null; then
    err "dpkg-buildpackage not found. Please install:"
    echo "  sudo apt install build-essential debhelper devscripts"
    exit 1
fi

# Clean up old builds
info "Cleaning old build artifacts..."
find "$_root_dir" -maxdepth 1 \( -name "fzf_*.deb" -o -name "fzf_*.buildinfo" -o -name "fzf_*.changes" \) -type f -delete 2>/dev/null || true

# Create temporary build directory
BUILD_DIR=$(mktemp -d)
trap "rm -rf $BUILD_DIR" EXIT

info "Using build directory: $BUILD_DIR"

# Download binary tarball
BINARY_TARBALL="fzf-${FZF_VERSION}-${FZF_ARCH}.tar.gz"
BINARY_URL="https://github.com/junegunn/fzf/releases/download/v${FZF_VERSION}/${BINARY_TARBALL}"

info "Downloading fzf binary..."
wget -q --show-progress -P "$BUILD_DIR" "$BINARY_URL" || {
    err "Failed to download $BINARY_URL"
    exit 1
}

# Download source tarball (for shell completions, keybindings, man page)
SOURCE_TARBALL="${FZF_VERSION}.tar.gz"
SOURCE_URL="https://github.com/junegunn/fzf/archive/refs/tags/v${FZF_VERSION}.tar.gz"

info "Downloading fzf source (for shell integrations)..."
wget -q --show-progress -O "$BUILD_DIR/$SOURCE_TARBALL" "$SOURCE_URL" || {
    err "Failed to download source tarball"
    exit 1
}

# Extract binary
info "Extracting binary..."
tar -xzf "$BUILD_DIR/$BINARY_TARBALL" -C "$BUILD_DIR"

# Extract source
info "Extracting source..."
tar -xzf "$BUILD_DIR/$SOURCE_TARBALL" -C "$BUILD_DIR"
SRC_DIR="$BUILD_DIR/fzf-${FZF_VERSION}"

# Stage files
info "Staging files..."
STAGING="$BUILD_DIR/staging"
mkdir -p "$STAGING/usr/bin"
mkdir -p "$STAGING/usr/share/fzf"
mkdir -p "$STAGING/usr/share/doc/fzf"
mkdir -p "$STAGING/usr/share/man/man1"
mkdir -p "$STAGING/usr/share/bash-completion/completions"
mkdir -p "$STAGING/usr/share/zsh/vendor-completions"
mkdir -p "$STAGING/usr/share/fish/vendor_completions.d"

# Binary
cp "$BUILD_DIR/fzf" "$STAGING/usr/bin/fzf"
chmod 755 "$STAGING/usr/bin/fzf"

# Man page
if [ -f "$SRC_DIR/man/man1/fzf.1" ]; then
    cp "$SRC_DIR/man/man1/fzf.1" "$STAGING/usr/share/man/man1/"
fi
if [ -f "$SRC_DIR/man/man1/fzf-tmux.1" ]; then
    cp "$SRC_DIR/man/man1/fzf-tmux.1" "$STAGING/usr/share/man/man1/"
fi

# fzf-tmux script
if [ -f "$SRC_DIR/bin/fzf-tmux" ]; then
    cp "$SRC_DIR/bin/fzf-tmux" "$STAGING/usr/bin/fzf-tmux"
    chmod 755 "$STAGING/usr/bin/fzf-tmux"
fi

# Shell completions and keybindings
if [ -d "$SRC_DIR/shell" ]; then
    cp "$SRC_DIR/shell/"*.bash "$STAGING/usr/share/fzf/" 2>/dev/null || true
    cp "$SRC_DIR/shell/"*.zsh "$STAGING/usr/share/fzf/" 2>/dev/null || true
    cp "$SRC_DIR/shell/"*.fish "$STAGING/usr/share/fzf/" 2>/dev/null || true

    # Install bash completion to standard location
    for f in "$SRC_DIR/shell/"*completion*.bash; do
        [ -f "$f" ] && cp "$f" "$STAGING/usr/share/bash-completion/completions/fzf"
    done

    # Install zsh completion to standard location
    for f in "$SRC_DIR/shell/"*completion*.zsh; do
        [ -f "$f" ] && cp "$f" "$STAGING/usr/share/zsh/vendor-completions/_fzf"
    done

    # Install fish completion to standard location
    for f in "$SRC_DIR/shell/"*key-bindings*.fish; do
        [ -f "$f" ] && cp "$f" "$STAGING/usr/share/fish/vendor_completions.d/fzf_key_bindings.fish"
    done
fi

# Copy debian directory
cp -r "$_root_dir/debian" "$BUILD_DIR/"

# Update changelog
cd "$BUILD_DIR"
cat > debian/changelog <<EOF
fzf (${FZF_VERSION}-${BUILD_VERSION}) unstable; urgency=medium

  * Repackaged from official upstream release v${FZF_VERSION}

 -- justaguylinux <jag@justaguylinux.com>  $(date -R)
EOF

# Build the package
echo ""
info "Building Debian package..."
dpkg-buildpackage -us -uc -b

# Move the built package to root directory
info "Moving package to $_root_dir..."
mv ../*.deb "$_root_dir/"
mv ../*.buildinfo "$_root_dir/" 2>/dev/null || true
mv ../*.changes "$_root_dir/" 2>/dev/null || true

DEB_FILE="fzf_${FZF_VERSION}-${BUILD_VERSION}_${ARCH}.deb"

echo ""
echo -e "${GREEN}${BOLD}=========================================="
echo "  SUCCESS!"
echo -e "==========================================${NC}"
ls -lh "$_root_dir/$DEB_FILE" 2>/dev/null || ls -lh "$_root_dir"/fzf_*.deb 2>/dev/null | tail -1

echo ""
echo "To install:"
echo "  sudo apt install ./$DEB_FILE"
echo ""
echo "To add to your butterrepo:"
echo "  cp $_root_dir/$DEB_FILE ~/ButterForge/butterrepo/pool/main/"
