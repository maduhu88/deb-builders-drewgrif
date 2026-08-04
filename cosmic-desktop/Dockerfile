ARG DEBIAN_DIST=trixie
FROM debian:${DEBIAN_DIST}-slim

ARG COSMIC_VERSION=1.4.0
ARG RUST_VERSION=1.95.0
ARG BUILD_VERSION=1

# Build dependencies for the full COSMIC stack.
# The lib*-dev set mirrors pop-os/cosmic-epoch's documented Debian/Ubuntu deps
# (compositor needs seat/input/gbm/display-info, portal needs pipewire/pulse,
# greeter needs pam, etc). We add Debian packaging tools and `just`. lld + mold
# are the linkers the workspace expects. git-lfs in case the wallpaper/icon
# submodules use LFS. Rust comes from rustup (not Debian's rust-all): the COSMIC
# workspace requires rustc >= 1.95 (cosmic-monitor / sysinfo 0.39), newer than
# trixie ships. libdav1d-dev: AVIF decode (image/avif-native) since epoch-1.3.0.
# meson + ninja-build: cosmic-sound-theme (new submodule in epoch-1.4.0) is a
# meson data-only project not wired into the meta justfile; stage-split.sh
# builds and stages it directly.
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
    meson \
    mold \
    ninja-build \
    libclang-dev \
    libdav1d-dev \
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

# epoch-1.2.0 migrated xdg-desktop-portal-cosmic from make to just (Makefile
# removed), but the meta justfile still invokes make on it (still true at
# epoch-1.4.0) — rewrite that line to the portal's own recipe (`build` is
# release-profile by default). The grep asserts the stale line is still present
# so this dies loudly, not silently, when upstream fixes their justfile.
RUN grep -q '{{ make }} -C xdg-desktop-portal-cosmic all' justfile \
 && sed -i 's|{{ make }} -C xdg-desktop-portal-cosmic all|{{ just }} xdg-desktop-portal-cosmic/build|' justfile

# Backport cosmic-notifications upstream commit 7837e494 (PR #168, fixes #167):
# two notifications arriving within ~1ms race popup creation, the second gets a
# 0x0 xdg_positioner anchor rect, cosmic-comp fatally rejects it, and the shared
# cosmic-panel client dies taking every applet with it. Merged upstream
# 2026-07-30, one commit AFTER the epoch-1.5.0 submodule pin (7c723b77), so no
# tagged release carries it yet. git apply fails loudly if the patch no longer
# applies (i.e. the next epoch tag includes the fix) — drop the patch then.
COPY overlays/patches/cosmic-notifications-delay-popup-until-parent-size.patch /build/patches/
RUN git -C cosmic-notifications apply --verbose \
    /build/patches/cosmic-notifications-delay-popup-until-parent-size.patch

# Compile the whole workspace (release). This is the long, disk-heavy layer.
RUN just build

# Upstream cosmic-settings ships its default theme schema as static files
# (resources/default_schema/), and at epoch-1.5.0 the v2 set is missing two
# keys the binaries read: list_button (exists only in v1) and
# frosted_maximized_apps (nowhere) — every component logs
# "error loading system dark theme error=GetKey(...)" and falls back to its
# compiled-in default. Overlay the missing keys, with values dumped from the
# compiled-in defaults of the exact libcosmic revs the workspace locks
# (d922ac3 and 0ca1b78 — both serialize/parse the same hex Component format).
# The test -e asserts upstream STILL lacks the keys, so this dies loudly, not
# silently, when upstream fixes their schema and the overlay should be dropped.
COPY overlays/default_schema/ /build/schema-overlay/
RUN test ! -e cosmic-settings/resources/default_schema/com.system76.CosmicTheme.Dark/v2/list_button \
 && test ! -e cosmic-settings/resources/default_schema/com.system76.CosmicTheme.Dark/v2/frosted_maximized_apps \
 && cp -rv /build/schema-overlay/. cosmic-settings/resources/default_schema/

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

# Real opt-out for the display-manager takeover. Upstream's debconf only offers a
# choice when ANOTHER registered display manager is present; when cosmic-greeter
# is the ONLY registered DM it claims display-manager.service with no choice at
# all, silently displacing login methods that don't register with debconf
# (autologin, startx, a hand-enabled SDDM or ly). We add a boolean question shown
# in exactly that case, and gate the upstream postinst's DM logic on the answer:
# decline and cosmic-greeter does NOT touch display-manager.service.
#
# 1) Boolean opt-out template.
RUN printf '%s\n' \
 '' \
 'Template: cosmic-greeter/make-default-dm' \
 'Type: boolean' \
 'Default: true' \
 'Description: Make COSMIC (cosmic-greeter) your system login manager?' \
 ' cosmic-greeter can take over display-manager.service so the COSMIC login' \
 ' screen starts on boot.' \
 ' .' \
 ' Accept to make COSMIC your login manager. Decline to keep your current' \
 ' login method; you can switch to COSMIC later with "sudo dpkg-reconfigure' \
 ' cosmic-greeter".' \
 ' .' \
 " If you log in through a method not registered with Debian's" \
 ' display-manager system (autologin, startx, a manually enabled SDDM or ly),' \
 ' declining leaves that method untouched.' \
 >> /build/debian/cosmic-greeter.templates \
 && sed -i '/^exit 0$/d' /build/debian/cosmic-greeter.config \
 && printf '%s\n' \
 '' \
 '# --- deb-builders: real opt-out when cosmic-greeter is the only registered DM' \
 '# The select prompt above offers no real choice when we are the sole DM, so' \
 '# ask directly instead of silently claiming display-manager.service. The' \
 '# answer gates the takeover in postinst (COSMIC_MAKE_DEFAULT).' \
 'db_metaget shared/default-x-display-manager owners || true' \
 'if [ "$RET" = "cosmic-greeter" ]; then' \
 '  db_input high cosmic-greeter/make-default-dm || true' \
 '  db_go || true' \
 '  if db_get cosmic-greeter/make-default-dm; then' \
 '    if [ "$RET" = false ]; then' \
 '      rm -f "$DEFAULT_DISPLAY_MANAGER_FILE.debconf-update" 2>/dev/null || true' \
 '    else' \
 '      # Accepted: force postinst to (re)claim the slot even when the shared' \
 '      # default was already cosmic-greeter (e.g. dpkg-reconfigure after a' \
 '      # decline), where upstream change-detection would otherwise skip it.' \
 '      touch "$DEFAULT_DISPLAY_MANAGER_FILE.debconf-update" 2>/dev/null || true' \
 '    fi' \
 '  fi' \
 'fi' \
 '' \
 'exit 0' \
 >> /build/debian/cosmic-greeter.config

# 3) Gate the upstream postinst's display-manager logic on the opt-out answer,
#    but ONLY when cosmic-greeter is the sole registered DM. If another DM is
#    registered (multi-DM), COSMIC_MAKE_DEFAULT stays true so the standard
#    "Default display manager" select governs and we behave exactly like
#    upstream. In the sole-DM case, the boolean gates both the
#    /etc/X11/default-display-manager write and the display-manager.service
#    symlink rewrite — declining leaves the slot, and any existing
#    display-manager.service, untouched.
RUN sed -i '/^DEFAULT_DISPLAY_MANAGER_FILE=/a COSMIC_MAKE_DEFAULT=true; if db_metaget shared/default-x-display-manager owners 2>/dev/null && [ "$RET" = cosmic-greeter ]; then db_get cosmic-greeter/make-default-dm 2>/dev/null && COSMIC_MAKE_DEFAULT="$RET" || true; fi' /build/debian/cosmic-greeter.postinst \
 && sed -i 's/^if \(\[ -e \$DEFAULT_DISPLAY_MANAGER_FILE\.debconf-update \]\); then$/if [ "$COSMIC_MAKE_DEFAULT" = true ] \&\& \1; then/' /build/debian/cosmic-greeter.postinst \
 && sed -i 's|^if \(\[ "\$1" = configure \] && \[ -d /etc/systemd/system/ \]\); then$|if [ "$COSMIC_MAKE_DEFAULT" = true ] \&\& \1; then|' /build/debian/cosmic-greeter.postinst \
 && test "$(grep -c 'COSMIC_MAKE_DEFAULT' /build/debian/cosmic-greeter.postinst)" = 3 \
 && sh -n /build/debian/cosmic-greeter.postinst \
 && sh -n /build/debian/cosmic-greeter.config

# Generate changelog.
RUN printf 'cosmic-desktop (%s-%s) unstable; urgency=medium\n\n  * Built from upstream source release epoch-%s\n  * Backport cosmic-notifications 7837e494: delay popup creation until the\n    parent size is available. Fixes near-simultaneous notifications sending a\n    0x0 xdg_positioner anchor rect and crashing cosmic-panel and all applets.\n\n -- justaguylinux <jag@justaguylinux.com>  %s\n' \
    "${COSMIC_VERSION}" "${BUILD_VERSION}" "${COSMIC_VERSION}" "$(date -R)" \
    > /build/debian/changelog

# Build all .debs (debian/rules copies each /tmp/stage/<pkg> into its package).
WORKDIR /build
RUN dpkg-buildpackage -us -uc -b \
    && mkdir -p /out \
    && mv /cosmic-*.deb /out/ \
    && (mv /cosmic-*.buildinfo /out/ 2>/dev/null || true) \
    && (mv /cosmic-*.changes /out/ 2>/dev/null || true)
