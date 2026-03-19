#!/bin/bash
set -euo pipefail

_current_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
_root_dir="$(cd "$_current_dir/.." && pwd)"

# Configuration
if [ -z "${1:-}" ]; then
    # Fetch latest version from GitHub API
    echo "Fetching latest Helium version from GitHub..."
    LATEST=$(curl -s https://api.github.com/repos/imputnet/helium-linux/releases/latest | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/' || echo "0.6.4.1")
    read -p "Enter Helium version [${LATEST}]: " RELEASE_VERSION
    RELEASE_VERSION="${RELEASE_VERSION:-$LATEST}"
else
    RELEASE_VERSION="$1"
fi
ARCH="x86_64"
TARBALL_NAME="helium-${RELEASE_VERSION}-${ARCH}_linux.tar.xz"
DOWNLOAD_URL="https://github.com/imputnet/helium-linux/releases/download/${RELEASE_VERSION}/${TARBALL_NAME}"

echo "Building Debian package for Helium ${RELEASE_VERSION}"

# Check if required tools are installed
if ! command -v dpkg-buildpackage &> /dev/null; then
    echo "Error: dpkg-buildpackage not found. Please install:"
    echo "  sudo apt install build-essential debhelper devscripts"
    exit 1
fi

# Clean up old versions (keep only the version we're building)
echo "Cleaning up old builds..."
# Remove old .deb packages
find "$_root_dir" -maxdepth 1 -name "helium-browser_*.deb" -type f -delete 2>/dev/null || true
# Remove old .buildinfo and .changes files
find "$_root_dir" -maxdepth 1 -name "helium-browser_*.buildinfo" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "helium-browser_*.changes" -type f -delete 2>/dev/null || true
# Remove old tarballs (except the one we're about to use)
find "$_root_dir" -maxdepth 1 -name "helium-*-x86_64_linux.tar.xz" -type f ! -name "$TARBALL_NAME" -delete 2>/dev/null || true

# Create temporary build directory
BUILD_DIR=$(mktemp -d)
trap "rm -rf $BUILD_DIR" EXIT

echo "Using build directory: $BUILD_DIR"

# Download tarball if not already present
if [ ! -f "$_root_dir/$TARBALL_NAME" ]; then
    echo "Downloading $TARBALL_NAME..."
    wget -P "$_root_dir" "$DOWNLOAD_URL"
else
    echo "Using existing $TARBALL_NAME"
fi

# Extract tarball
echo "Extracting tarball..."
tar -xf "$_root_dir/$TARBALL_NAME" -C "$BUILD_DIR"

# Copy debian directory into build directory
cp -r "$_root_dir/debian" "$BUILD_DIR/"

# Copy helium.desktop file into debian directory
cp "$_root_dir/package/helium.desktop" "$BUILD_DIR/debian/"

# Update metainfo with correct version and date
sed -i "s|<release version=\"[^\"]*\" date=\"[^\"]*\" />|<release version=\"${RELEASE_VERSION}\" date=\"$(date +%Y-%m-%d)\" />|" "$BUILD_DIR/debian/net.imput.helium.metainfo.xml"

# Update changelog with correct version
cd "$BUILD_DIR"
cat > debian/changelog <<EOF
helium-browser (${RELEASE_VERSION}-1) unstable; urgency=medium

  * Repackaged from official upstream release ${RELEASE_VERSION}

 -- Helium Community <helium@imput.net>  $(date -R)
EOF

# Build the package
echo "Building Debian package..."
dpkg-buildpackage -us -uc -b

# Move the built package to root directory
echo "Moving package to $_root_dir..."
mv ../*.deb "$_root_dir/"
mv ../*.buildinfo "$_root_dir/" 2>/dev/null || true
mv ../*.changes "$_root_dir/" 2>/dev/null || true

echo ""
echo "Success! Debian package created:"
ls -lh "$_root_dir"/*.deb | tail -1

echo ""
echo "To install:"
echo "  sudo apt install $_root_dir/helium-browser_${RELEASE_VERSION}-1_amd64.deb"
