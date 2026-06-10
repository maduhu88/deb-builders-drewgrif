ARG DEBIAN_DIST=trixie
FROM debian:${DEBIAN_DIST}-slim

ARG LY_VERSION=1.3.2
ARG ZIG_VERSION=0.16.0
ARG BUILD_VERSION=1

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    debhelper \
    devscripts \
    wget \
    curl \
    ca-certificates \
    libpam0g-dev \
    libxcb1-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build

# Download and set up Zig
RUN wget -q "https://ziglang.org/download/${ZIG_VERSION}/zig-x86_64-linux-${ZIG_VERSION}.tar.xz" \
    && tar -xf "zig-x86_64-linux-${ZIG_VERSION}.tar.xz" \
    && rm "zig-x86_64-linux-${ZIG_VERSION}.tar.xz"

ENV PATH="/build/zig-x86_64-linux-${ZIG_VERSION}:${PATH}"

# Download ly source (tags use v prefix; try with v first, then without)
RUN wget -q -O ly-src.tar.gz \
        "https://github.com/fairyglade/ly/archive/refs/tags/v${LY_VERSION}.tar.gz" \
    || wget -q -O ly-src.tar.gz \
        "https://github.com/fairyglade/ly/archive/refs/tags/${LY_VERSION}.tar.gz"

RUN tar -xf ly-src.tar.gz \
    && mv "$(find /build -maxdepth 1 -type d -name 'ly-*' | head -1)" /build/ly-src \
    && rm ly-src.tar.gz

WORKDIR /build/ly-src

# Pre-fetch all Zig dependencies into a local cache (matches Arch PKGBUILD approach)
RUN zig build --fetch --global-cache-dir /tmp/zig-cache

# Build and install ly to staging directory
# -Ddest_directory acts as DESTDIR (prepended to all install paths)
RUN zig build installexe \
    -Doptimize=ReleaseSafe \
    -Dcpu=baseline \
    -Dinit_system=systemd \
    -Dprefix_directory=/usr \
    -Dconfig_directory=/etc \
    -Ddest_directory=/tmp/ly-install \
    --global-cache-dir /tmp/zig-cache

# Copy debian packaging files
COPY debian/ /build/debian/

# Generate changelog
RUN printf 'ly (%s-%s) unstable; urgency=medium\n\n  * Built from upstream source release %s\n\n -- justaguylinux <jag@justaguylinux.com>  %s\n' \
    "${LY_VERSION}" "${BUILD_VERSION}" "${LY_VERSION}" "$(date -R)" \
    > /build/debian/changelog

# Build the .deb
WORKDIR /build
RUN dpkg-buildpackage -us -uc -b \
    && mv /ly_*.deb /ly.deb \
    && mv /ly_*.buildinfo /ly.buildinfo 2>/dev/null; \
    mv /ly_*.changes /ly.changes 2>/dev/null; \
    true
