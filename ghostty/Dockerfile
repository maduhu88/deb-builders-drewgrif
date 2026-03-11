ARG DEBIAN_DIST=trixie
FROM debian:${DEBIAN_DIST}-slim

ARG GHOSTTY_VERSION=1.2.3
ARG ZIG_VERSION=0.14.1
ARG BUILD_VERSION=1

# Install build dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    debhelper \
    devscripts \
    wget \
    curl \
    ca-certificates \
    git \
    libgtk-4-dev \
    libadwaita-1-dev \
    libgtk4-layer-shell-dev \
    gettext \
    libxml2-utils \
    libonig-dev \
    libbz2-dev \
    pandoc \
    patchelf \
    meson \
    ninja-build \
    pkg-config \
    libglib2.0-dev \
    libfreetype-dev \
    libgraphite2-dev \
    libicu-dev \
    gobject-introspection \
    libgirepository1.0-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build

# Build harfbuzz from source (Ghostty 1.3+ needs >= 11.0.0, trixie has 10.2.0)
ARG HARFBUZZ_VERSION=11.0.0
RUN wget -q "https://github.com/harfbuzz/harfbuzz/releases/download/${HARFBUZZ_VERSION}/harfbuzz-${HARFBUZZ_VERSION}.tar.xz" \
    && tar -xf "harfbuzz-${HARFBUZZ_VERSION}.tar.xz" \
    && cd "harfbuzz-${HARFBUZZ_VERSION}" \
    && meson setup builddir --prefix=/usr --buildtype=release \
        -Dglib=enabled -Dfreetype=enabled -Dgraphite2=enabled \
        -Dicu=enabled -Dgobject=enabled \
        -Dtests=disabled -Ddocs=disabled \
    && ninja -C builddir \
    && DESTDIR=/tmp/harfbuzz-install ninja -C builddir install \
    && ninja -C builddir install \
    && ldconfig \
    && cd /build && rm -rf "harfbuzz-${HARFBUZZ_VERSION}" "harfbuzz-${HARFBUZZ_VERSION}.tar.xz"

# Download and extract Zig
RUN wget -q "https://ziglang.org/download/${ZIG_VERSION}/zig-x86_64-linux-${ZIG_VERSION}.tar.xz" \
    && tar -xf "zig-x86_64-linux-${ZIG_VERSION}.tar.xz" \
    && rm "zig-x86_64-linux-${ZIG_VERSION}.tar.xz"

ENV PATH="/build/zig-x86_64-linux-${ZIG_VERSION}:${PATH}"

# Download and extract Ghostty source
RUN wget -q "https://release.files.ghostty.org/${GHOSTTY_VERSION}/ghostty-${GHOSTTY_VERSION}.tar.gz" \
    && tar -xf "ghostty-${GHOSTTY_VERSION}.tar.gz" \
    && rm "ghostty-${GHOSTTY_VERSION}.tar.gz"

WORKDIR /build/ghostty-${GHOSTTY_VERSION}

# Fix broken iTerm2-Color-Schemes URL if needed
# The upstream repo deletes old release tags, breaking the hardcoded URL
RUN if grep -q "iTerm2-Color-Schemes" build.zig.zon.txt; then \
        OLD_URL=$(grep "iTerm2-Color-Schemes" build.zig.zon.txt); \
        if ! curl -sfIL "$OLD_URL" >/dev/null 2>&1; then \
            echo "Fixing broken themes URL..."; \
            LATEST_TAG=$(curl -s https://api.github.com/repos/mbadolato/iTerm2-Color-Schemes/releases/latest | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/'); \
            NEW_URL="https://github.com/mbadolato/iTerm2-Color-Schemes/releases/download/${LATEST_TAG}/ghostty-themes.tgz"; \
            sed -i "s|$OLD_URL|$NEW_URL|" build.zig.zon.txt; \
        fi; \
    fi

# Fetch all dependencies into offline cache
RUN mkdir -p /tmp/offline-cache \
    && ZIG_GLOBAL_CACHE_DIR=/tmp/offline-cache ./nix/build-support/fetch-zig-cache.sh

# If themes URL was patched, the cached hash won't match build.zig.zon.
# Create a symlink from the expected (old) hash to the actual (new) hash.
RUN OLD_HASH=$(grep -A3 "iterm2_themes" build.zig.zon | grep "\.hash" | sed -E 's/.*"([^"]+)".*/\1/') \
    && if [ ! -d "/tmp/offline-cache/p/$OLD_HASH" ]; then \
        echo "Old themes hash not in cache: $OLD_HASH"; \
        THEMES_URL=$(grep "iTerm2-Color-Schemes" build.zig.zon.txt); \
        NEW_HASH=$(ZIG_GLOBAL_CACHE_DIR=/tmp/offline-cache zig fetch "$THEMES_URL"); \
        echo "New themes hash: $NEW_HASH"; \
        ln -s "$NEW_HASH" "/tmp/offline-cache/p/$OLD_HASH"; \
        echo "Symlinked $OLD_HASH -> $NEW_HASH"; \
    else \
        echo "Themes hash OK"; \
    fi

# Build Ghostty
RUN DESTDIR=/tmp/ghostty-install \
    zig build \
        --prefix /usr \
        --system /tmp/offline-cache/p \
        -Doptimize=ReleaseFast \
        -Dcpu=baseline

# Set RPATH so ghostty finds bundled harfbuzz at runtime
RUN patchelf --set-rpath '/usr/lib/ghostty:$ORIGIN/../lib/ghostty' /tmp/ghostty-install/usr/bin/ghostty

# Copy debian packaging files
COPY debian/ /build/debian/

# Generate changelog
RUN printf 'ghostty (%s-%s) unstable; urgency=medium\n\n  * Built from upstream source release %s\n\n -- justaguylinux <jag@justaguylinux.com>  %s\n' \
    "${GHOSTTY_VERSION}" "${BUILD_VERSION}" "${GHOSTTY_VERSION}" "$(date -R)" \
    > /build/debian/changelog

# Build the .deb (debian/rules handles copying from /tmp/ghostty-install)
WORKDIR /build
RUN dpkg-buildpackage -us -uc -b \
    && mv /ghostty_*.deb /ghostty.deb \
    && mv /ghostty_*.buildinfo /ghostty.buildinfo 2>/dev/null; \
    mv /ghostty_*.changes /ghostty.changes 2>/dev/null; \
    true
