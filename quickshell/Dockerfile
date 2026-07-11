ARG DEBIAN_DIST=trixie
FROM debian:${DEBIAN_DIST}-slim

ARG QUICKSHELL_VERSION=0.3.0
ARG BUILD_VERSION=1

# Build dependencies for Quickshell (Qt6/QML, CMake + Ninja).
# The base set mirrors upstream BUILD.md's Debian/Ubuntu list; the rest are the
# optional feature deps so every default feature (Wayland, X11, PipeWire, MPRIS,
# status-notifier/tray, PAM, Polkit, Hyprland, I3, crash handler, jemalloc)
# compiles. All are present in trixie.
#
# Trixie package-name notes (differ from upstream BUILD.md spelling):
#   * qt6-shadertools-dev   (BUILD.md says "qt6-shader-tools")
#   * libxcb1-dev           (BUILD.md says "libxcb-dev")
#
# Deliberately NOT installed:
#   * vulkan-headers  -> obsolete in trixie; libvulkan-dev provides the headers.
#   * libcpptrace-dev -> only in trixie-backports, not trixie main. It is the
#     crash handler's backtrace dependency, so we build with -DCRASH_HANDLER=OFF
#     (below) instead of pulling a backports lib that would then become a runtime
#     Depends and force butterrepo users to enable backports too. To keep the
#     crash handler, enable trixie-backports here, add libcpptrace-dev, and drop
#     the -DCRASH_HANDLER=OFF flag.
#
# BACKWARD-COMPAT: Quickshell links Qt *private* APIs, so it needs the
# qt6-*-private-dev headers AND must be rebuilt against the exact Qt in the
# target release (see debian/control + README). Trixie ships Qt 6.8.2.
# qt6-wayland-dev / qt6-wayland-private-dev are only a SEPARATE requirement for
# Qt < 6.10; on a future release that ships Qt >= 6.10 (e.g. forky), Wayland
# support moves into qtbase and these two lines can be dropped.
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    debhelper \
    devscripts \
    cmake \
    ninja-build \
    pkg-config \
    git \
    ca-certificates \
    qt6-base-dev \
    qt6-declarative-dev \
    qt6-declarative-private-dev \
    qt6-shadertools-dev \
    qt6-svg-dev \
    qt6-wayland-dev \
    qt6-wayland-private-dev \
    spirv-tools \
    libcli11-dev \
    libdrm-dev \
    libgbm-dev \
    libglvnd-dev \
    libwayland-dev \
    wayland-protocols \
    libxcb1-dev \
    libpipewire-0.3-dev \
    libpam0g-dev \
    libpolkit-agent-1-dev \
    libglib2.0-dev \
    libvulkan-dev \
    libjemalloc-dev \
    && rm -rf /var/lib/apt/lists/*

# BACKWARD-COMPAT: Quickshell 0.3.0 builds the ext-background-effect-v1 Wayland
# protocol UNCONDITIONALLY (no CMake flag to disable it), but that staging
# protocol was only added in wayland-protocols 1.45 (June 2025) and trixie ships
# 1.44. Rather than pull a newer wayland-protocols from testing/backports, we
# vendor just that one XML into the exact path quickshell's build looks for it
# ($pkgdatadir/staging/...). It is consumed by wayland-scanner at build time to
# generate a client header compiled into the binary -- it is NOT a runtime
# dependency and is not shipped in the .deb. Provenance + MIT license: see
# wayland-protocols/ext-background-effect-v1.xml and debian/copyright.
# Drop this once the target release ships wayland-protocols >= 1.45.
COPY wayland-protocols/ext-background-effect-v1.xml \
     /usr/share/wayland-protocols/staging/ext-background-effect/ext-background-effect-v1.xml

WORKDIR /build

# Clone the release tag (shallow) from the upstream Forgejo instance.
RUN git clone --depth 1 --branch "v${QUICKSHELL_VERSION}" \
    https://git.outfoxxed.me/quickshell/quickshell.git

WORKDIR /build/quickshell

# Configure. Every default feature stays on EXCEPT the crash handler, whose
# cpptrace dependency is not in trixie main (see the apt note above). DISTRIBUTOR
# is informational.
RUN cmake -GNinja -B build \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCRASH_HANDLER=OFF \
    -DDISTRIBUTOR="ButterRepo (justaguylinux)"

RUN cmake --build build

# Stage-install into a DESTDIR that debian/rules copies from.
RUN DESTDIR=/tmp/quickshell-install cmake --install build

# Copy debian packaging files.
COPY debian/ /build/debian/

# Generate changelog.
RUN printf 'quickshell (%s-%s) unstable; urgency=medium\n\n  * Built from upstream source release v%s\n\n -- justaguylinux <jag@justaguylinux.com>  %s\n' \
    "${QUICKSHELL_VERSION}" "${BUILD_VERSION}" "${QUICKSHELL_VERSION}" "$(date -R)" \
    > /build/debian/changelog

# Build the .deb (debian/rules copies from /tmp/quickshell-install).
WORKDIR /build
RUN dpkg-buildpackage -us -uc -b \
    && mv /quickshell_*.deb /quickshell.deb \
    && (mv /quickshell_*.buildinfo /quickshell.buildinfo 2>/dev/null || true) \
    && (mv /quickshell_*.changes /quickshell.changes 2>/dev/null || true); \
    true
