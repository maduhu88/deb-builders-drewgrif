ARG DEBIAN_DIST=trixie
FROM debian:${DEBIAN_DIST}-slim

ARG COSMIC_VERSION=1.0.15
ARG RUST_VERSION=1.93.0
ARG BUILD_VERSION=1

# Build dependencies for the full COSMIC stack.
# The lib*-dev set mirrors pop-os/cosmic-epoch's documented Debian/Ubuntu deps
# (compositor needs seat/input/gbm/display-info, portal needs pipewire/pulse,
# greeter needs pam, etc). We add Debian packaging tools and `just`. lld + mold
# are the linkers the workspace expects. git-lfs in case the wallpaper/icon
# submodules use LFS. Rust comes from rustup (not Debian's rust-all): libcosmic
# 1.0 requires rustc >= 1.93, newer than trixie ships.
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    debhelper \
    devscripts \
    git \
    git-lfs \
    curl \
    ca-certificates \
    pkg-config \
    just \
    dbus \
    lld \
    mold \
    libclang-dev \
    libdbus-1-dev \
    libdisplay-info-dev \
    libexpat1-dev \
    libflatpak-dev \
    libfontconfig-dev \
    libfreetype-dev \
    libgbm-dev \
    libglvnd-dev \
    libgstreamer-plugins-base1.0-dev \
    libgstreamer1.0-dev \
    libinput-dev \
    libpam0g-dev \
    libpipewire-0.3-dev \
    libpixman-1-dev \
    libpulse-dev \
    libseat-dev \
    libssl-dev \
    libsystemd-dev \
    libwayland-dev \
    libxkbcommon-dev \
    udev \
    && rm -rf /var/lib/apt/lists/*

# Pinned Rust toolchain via rustup.
ENV RUSTUP_HOME=/opt/rustup \
    CARGO_HOME=/opt/cargo \
    PATH=/opt/cargo/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
    | sh -s -- -y --no-modify-path --profile minimal --default-toolchain "${RUST_VERSION}"

WORKDIR /build

# Clone the meta-repo and ALL submodules pinned at the epoch tag.
RUN git clone --depth 1 --shallow-submodules --recurse-submodules \
    --branch "epoch-${COSMIC_VERSION}" \
    https://github.com/pop-os/cosmic-epoch.git

WORKDIR /build/cosmic-epoch

# Compile the whole workspace (release). This is the long, disk-heavy layer.
RUN just build

# Split-install: route each component into its package's own staging dir under
# /tmp/stage, reusing upstream's per-component install recipes.
COPY scripts/stage-split.sh /build/stage-split.sh
RUN bash /build/stage-split.sh

# Copy debian packaging files (multi-binary-package control).
COPY debian/ /build/debian/

# Make cosmic-greeter a proper Debian display manager: pull its upstream debconf
# display-manager registration (postinst/prerm/config/templates) from the
# checkout so installing the package registers + enables the COSMIC login screen
# (prompting only if another display manager is already present). Version-synced
# to the epoch tag by copying from the submodule rather than vendoring.
RUN cp /build/cosmic-epoch/cosmic-greeter/debian/cosmic-greeter.postinst  /build/debian/cosmic-greeter.postinst \
 && cp /build/cosmic-epoch/cosmic-greeter/debian/cosmic-greeter.prerm     /build/debian/cosmic-greeter.prerm \
 && cp /build/cosmic-epoch/cosmic-greeter/debian/cosmic-greeter.config    /build/debian/cosmic-greeter.config \
 && cp /build/cosmic-epoch/cosmic-greeter/debian/cosmic-greeter.templates /build/debian/cosmic-greeter.templates \
 && cp /build/cosmic-epoch/cosmic-greeter/debian/cosmic-greeter.sysusers  /build/debian/cosmic-greeter.sysusers \
 && cp /build/cosmic-epoch/cosmic-greeter/debian/cosmic-greeter.tmpfiles  /build/debian/cosmic-greeter.tmpfiles \
 && chmod 0755 /build/debian/cosmic-greeter.postinst /build/debian/cosmic-greeter.prerm /build/debian/cosmic-greeter.config

# Generate changelog.
RUN printf 'cosmic-desktop (%s-%s) unstable; urgency=medium\n\n  * Built from upstream source release epoch-%s\n\n -- justaguylinux <jag@justaguylinux.com>  %s\n' \
    "${COSMIC_VERSION}" "${BUILD_VERSION}" "${COSMIC_VERSION}" "$(date -R)" \
    > /build/debian/changelog

# Build all .debs (debian/rules copies each /tmp/stage/<pkg> into its package).
WORKDIR /build
RUN dpkg-buildpackage -us -uc -b \
    && mkdir -p /out \
    && mv /cosmic-*.deb /out/ \
    && (mv /cosmic-*.buildinfo /out/ 2>/dev/null || true) \
    && (mv /cosmic-*.changes /out/ 2>/dev/null || true)
