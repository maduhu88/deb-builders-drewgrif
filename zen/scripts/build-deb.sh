#!/bin/bash
set -euo pipefail

_current_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
_root_dir="$(cd "$_current_dir/.." && pwd)"

# Configuration
if [ -z "${1:-}" ]; then
    # Fetch latest version from GitHub API
    echo "Fetching latest Zen Browser version from GitHub..."
    LATEST=$(curl -s https://api.github.com/repos/zen-browser/desktop/releases/latest | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/' || echo "1.0.0")
    read -p "Enter Zen Browser version [${LATEST}]: " RELEASE_VERSION
    RELEASE_VERSION="${RELEASE_VERSION:-$LATEST}"
else
    RELEASE_VERSION="$1"
fi
ARCH="x86_64"
TARBALL_NAME="zen.linux-${ARCH}.tar.xz"
DOWNLOAD_URL="https://github.com/zen-browser/desktop/releases/download/${RELEASE_VERSION}/${TARBALL_NAME}"

echo "Building Debian package for Zen Browser ${RELEASE_VERSION}"

# Check if required tools are installed
if ! command -v dpkg-buildpackage &> /dev/null; then
    echo "Error: dpkg-buildpackage not found. Please install:"
    echo "  sudo apt install build-essential debhelper devscripts"
    exit 1
fi

# Clean up old versions (keep only the version we're building)
echo "Cleaning up old builds..."
# Remove old .deb packages
find "$_root_dir" -maxdepth 1 -name "zen-browser_*.deb" -type f -delete 2>/dev/null || true
# Remove old .buildinfo and .changes files
find "$_root_dir" -maxdepth 1 -name "zen-browser_*.buildinfo" -type f -delete 2>/dev/null || true
find "$_root_dir" -maxdepth 1 -name "zen-browser_*.changes" -type f -delete 2>/dev/null || true
# Remove old tarballs (same filename used for all versions, so always remove)
rm -f "$_root_dir/$TARBALL_NAME" 2>/dev/null || true

# Create temporary build directory
BUILD_DIR=$(mktemp -d)
trap "rm -rf $BUILD_DIR" EXIT

echo "Using build directory: $BUILD_DIR"

# Download tarball
echo "Downloading $TARBALL_NAME for version ${RELEASE_VERSION}..."
wget -P "$_root_dir" "$DOWNLOAD_URL"

# Extract tarball
echo "Extracting tarball..."
tar -xf "$_root_dir/$TARBALL_NAME" -C "$BUILD_DIR"

# Copy debian directory into build directory
cp -r "$_root_dir/debian" "$BUILD_DIR/"

# Copy zen.desktop file into debian directory
cp "$_root_dir/package/zen.desktop" "$BUILD_DIR/debian/"

# Update changelog with correct version
cd "$BUILD_DIR"
cat > debian/changelog <<EOF
zen-browser (${RELEASE_VERSION}-1) unstable; urgency=medium

  * Repackaged from official upstream release ${RELEASE_VERSION}

 -- Zen Browser Community <zen@zen-browser.app>  $(date -R)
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
echo "  sudo apt install $_root_dir/zen-browser_${RELEASE_VERSION}-1_amd64.deb"
