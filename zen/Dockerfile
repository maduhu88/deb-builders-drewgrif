ARG UBUNTU_DIST=24.04
FROM ubuntu:${UBUNTU_DIST}

ARG ZEN_VERSION=1.19.12b
ARG BUILD_VERSION=1
ARG DEBIAN_FRONTEND=noninteractive

# Build tooling + runtime libraries zen links against.
# Runtime libs must be installed (not -dev) so dh_shlibdeps can resolve
# the binary's NEEDED entries to package names + minimum versions.
# Pinning the base to ubuntu:24.04 sets the dep floor at 24.04's lib
# versions, which Pop!_OS COSMIC users can satisfy.
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    debhelper \
    devscripts \
    dpkg-dev \
    fakeroot \
    wget \
    ca-certificates \
    libgtk-3-0t64 \
    libasound2t64 \
    libdbus-glib-1-2 \
    libnss3 \
    libxt6 \
    libx11-xcb1 \
    libxcomposite1 \
    libxdamage1 \
    libxrandr2 \
    libxrender1 \
    libxfixes3 \
    libxext6 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build

# Download and extract zen tarball (top-level dir is "zen/")
RUN wget -q "https://github.com/zen-browser/desktop/releases/download/${ZEN_VERSION}/zen.linux-x86_64.tar.xz" \
    && tar -xf zen.linux-x86_64.tar.xz \
    && rm zen.linux-x86_64.tar.xz

# Bring in debian packaging
COPY debian/ /build/debian/
COPY package/zen.desktop /build/debian/zen.desktop

# Generate changelog matching the version we're building
RUN printf 'zen-browser (%s-%s) unstable; urgency=medium\n\n  * Repackaged from official upstream release %s\n\n -- justaguylinux <jag@justaguylinux.com>  %s\n' \
    "${ZEN_VERSION}" "${BUILD_VERSION}" "${ZEN_VERSION}" "$(date -R)" \
    > /build/debian/changelog

# Build the .deb. Output lands one directory up.
RUN dpkg-buildpackage -us -uc -b \
    && mv /zen-browser_*.deb /zen.deb \
    && (mv /zen-browser_*.buildinfo /zen.buildinfo 2>/dev/null || true) \
    && (mv /zen-browser_*.changes /zen.changes 2>/dev/null || true)
