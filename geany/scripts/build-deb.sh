#!/bin/bash
set -euo pipefail

_current_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
_root_dir="$(cd "$_current_dir/.." && pwd)"

# Configuration
GEANY_VERSION="${1:-2.1}"
GEANY_TARBALL="geany-${GEANY_VERSION}.tar.bz2"
GEANY_URL="https://download.geany.org/${GEANY_TARBALL}"
PLUGINS_TARBALL="geany-plugins-${GEANY_VERSION}.tar.bz2"
PLUGINS_URL="https://plugins.geany.org/geany-plugins/${PLUGINS_TARBALL}"
PLUGINS_URL_ALT="https://github.com/geany/geany-plugins/releases/download/${GEANY_VERSION}/${PLUGINS_TARBALL}"

echo "=========================================="
echo "  Geany-Latest ${GEANY_VERSION} Package Builder"
echo "  (with plugins)"
echo "=========================================="
echo

# Check if required tools are installed
check_dependencies() {
    local missing=()

    if ! command -v dpkg-buildpackage &> /dev/null; then
        missing+=("build-essential debhelper devscripts")
    fi

    if ! command -v make &> /dev/null; then
        missing+=("build-essential")
    fi

    if ! pkg-config --exists gtk+-3.0 2>/dev/null; then
        missing+=("libgtk-3-dev")
    fi

    if ! pkg-config --exists glib-2.0 2>/dev/null; then
        missing+=("libglib2.0-dev")
    fi

    if ! command -v intltool-update &> /dev/null; then
        missing+=("intltool")
    fi

    if ! command -v rst2html &> /dev/null && ! command -v rst2html.py &> /dev/null; then
        missing+=("python3-docutils")
    fi

    # Plugin dependencies
    if ! pkg-config --exists enchant-2 2>/dev/null; then
        missing+=("libenchant-2-dev")
    fi

    if ! pkg-config --exists libgit2 2>/dev/null; then
        missing+=("libgit2-dev")
    fi

    if ! pkg-config --exists libmarkdown 2>/dev/null; then
        missing+=("libmarkdown2-dev")
    fi

    if ! pkg-config --exists webkit2gtk-4.1 2>/dev/null; then
        missing+=("libwebkit2gtk-4.1-dev")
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
find "$_root_dir" -maxdepth 1 -name "geany-latest_*.deb" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "geany-latest_*.buildinfo" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "geany-latest_*.changes" -type f -delete 2>/dev/null || true
rm -rf "$_root_dir/staging" 2>/dev/null || true

# Create temporary build directory
BUILD_DIR=$(mktemp -d)
INSTALL_PREFIX=$(mktemp -d)
trap "rm -rf $BUILD_DIR $INSTALL_PREFIX" EXIT

echo "Using build directory: $BUILD_DIR"
echo "Using temp install prefix: $INSTALL_PREFIX"

# Download Geany tarball if not already present
if [ ! -f "$_root_dir/$GEANY_TARBALL" ]; then
    echo "Downloading $GEANY_TARBALL..."
    wget -P "$_root_dir" "$GEANY_URL"
else
    echo "Using existing $GEANY_TARBALL"
fi

# Download plugins tarball if not already present
if [ ! -f "$_root_dir/$PLUGINS_TARBALL" ]; then
    echo "Downloading $PLUGINS_TARBALL..."
    if ! wget -P "$_root_dir" "$PLUGINS_URL" 2>/dev/null; then
        echo "Trying alternate download source..."
        wget -P "$_root_dir" "$PLUGINS_URL_ALT"
    fi
else
    echo "Using existing $PLUGINS_TARBALL"
fi

# Extract tarballs
echo "Extracting tarballs..."
tar -xjf "$_root_dir/$GEANY_TARBALL" -C "$BUILD_DIR"
tar -xjf "$_root_dir/$PLUGINS_TARBALL" -C "$BUILD_DIR"

# Create staging directory
STAGING_DIR="$_root_dir/staging"
mkdir -p "$STAGING_DIR"

# Build Geany - install to temp prefix first so plugins can find it
echo ""
echo "=== Building Geany ${GEANY_VERSION} ==="
cd "$BUILD_DIR/geany-${GEANY_VERSION}"

./configure --prefix="$INSTALL_PREFIX" --enable-gtk3

echo "Compiling Geany..."
make -j$(nproc)

echo "Installing Geany to temp prefix..."
make install

# Also install to staging with /usr prefix and multiarch libdir
echo "Installing Geany to staging..."
make clean
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --enable-gtk3
make -j$(nproc)
make DESTDIR="$STAGING_DIR" install

# Build Plugins against the temp-installed geany
echo ""
echo "=== Building Geany Plugins ${GEANY_VERSION} ==="
cd "$BUILD_DIR/geany-plugins-${GEANY_VERSION}"

# Set PKG_CONFIG_PATH to find the temp-installed geany
export PKG_CONFIG_PATH="$INSTALL_PREFIX/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
export LD_LIBRARY_PATH="$INSTALL_PREFIX/lib:${LD_LIBRARY_PATH:-}"

# Configure plugins against temp install, but with /usr prefix for final install
# Use multiarch libdir to match Debian convention (/usr/lib/x86_64-linux-gnu/geany/)
./configure --prefix=/usr --with-geany-libdir=/usr/lib/x86_64-linux-gnu

echo "Compiling plugins..."
make -j$(nproc) || {
    echo "Warning: Some plugins failed to build, continuing with available plugins..."
}

echo "Installing plugins to staging..."
make DESTDIR="$STAGING_DIR" install || true

# Show what plugins were built
echo ""
echo "Plugins installed:"
find "$STAGING_DIR" -name "*.so" -path "*/geany/*" ! -name "libgeany.so" | sort

# Prepare for dpkg-buildpackage
echo ""
echo "=== Building Debian Package ==="
cd "$_root_dir"

# Update changelog with correct version and date
cat > debian/changelog <<EOF
geany-latest (${GEANY_VERSION}-1) unstable; urgency=medium

  * Built from upstream source release ${GEANY_VERSION}
  * Includes geany-plugins ${GEANY_VERSION}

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
ls -lh "$_root_dir"/*.deb 2>/dev/null | tail -1

echo ""
echo "To install:"
echo "  sudo apt install $_root_dir/geany-latest_${GEANY_VERSION}-1_amd64.deb"
echo ""
echo "To add to your butterrepo:"
echo "  cp $_root_dir/geany-latest_${GEANY_VERSION}-1_amd64.deb ~/ButterForge/butterrepo/pool/main/"
