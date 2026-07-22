#!/bin/bash
# Split-install COSMIC into per-package staging dirs under /tmp/stage.
# Run from the cosmic-epoch checkout. Mirrors the meta-repo's own `install`
# recipe, but redirects each component's rootdir to its target package's stage
# so file routing is exact (each component installs only its own files).
set -euo pipefail

R=/tmp/stage
PFX=/usr

# --- Standalone apps: each into its own package ----------------------------
just rootdir="$R/cosmic-term"       prefix="$PFX" cosmic-term/install
just rootdir="$R/cosmic-files"      prefix="$PFX" cosmic-files/install
just rootdir="$R/cosmic-edit"       prefix="$PFX" cosmic-edit/install
just rootdir="$R/cosmic-store"      prefix="$PFX" cosmic-store/install
just rootdir="$R/cosmic-player"     prefix="$PFX" cosmic-player/install
just rootdir="$R/cosmic-screenshot" prefix="$PFX" cosmic-screenshot/install
just rootdir="$R/cosmic-monitor"    prefix="$PFX" cosmic-monitor/install

# --- Greeter (login piece) -------------------------------------------------
# Use install-debian (binaries + dbus only). The sysusers.d/tmpfiles.d configs
# and their user/dir creation are handled by dh via the debian/cosmic-greeter.
# {sysusers,tmpfiles} source files (copied in the Dockerfile) — that is how
# upstream packages it, and it ensures the cosmic-greeter user is actually
# created on install (plain `just install` drops the .conf but no user gets made).
just rootdir="$R/cosmic-greeter"    prefix="$PFX" cosmic-greeter/install-debian
# The systemd units, PAM stack, and greetd config live in the component's own
# debian/ packaging, which our build path bypasses. Pull them from the checkout
# so the greeter can actually run as a login manager.
GRE="$R/cosmic-greeter"
install -Dm0644 cosmic-greeter/debian/cosmic-greeter.service \
    "$GRE/usr/lib/systemd/system/cosmic-greeter.service"
install -Dm0644 cosmic-greeter/debian/cosmic-greeter-daemon.service \
    "$GRE/usr/lib/systemd/system/cosmic-greeter-daemon.service"
install -Dm0644 cosmic-greeter/debian/cosmic-greeter.pam \
    "$GRE/etc/pam.d/cosmic-greeter"
install -Dm0644 cosmic-greeter/cosmic-greeter.toml \
    "$GRE/etc/greetd/cosmic-greeter.toml"

# --- Assets (Architecture: all) -------------------------------------------
make -C cosmic-wallpapers install DESTDIR="$R/cosmic-wallpapers" prefix="$PFX"
just rootdir="$R/cosmic-icons"      prefix="$PFX" cosmic-icons/install
# cosmic-sound-theme (new submodule in epoch-1.4.0) is a meson data-only
# project that the meta justfile does not build or install — do both here.
# Installs the freedesktop sound theme to /usr/share/sounds/COSMIC.
meson setup cosmic-sound-theme/_build cosmic-sound-theme --prefix="$PFX"
meson install -C cosmic-sound-theme/_build --destdir "$R/cosmic-sound-theme"

# --- Session core: everything else ----------------------------------------
SES="$R/cosmic-session"
just  rootdir="$SES" prefix="$PFX" cosmic-applets/install
just  rootdir="$SES" prefix="$PFX" cosmic-applibrary/install
just  rootdir="$SES" prefix="$PFX" cosmic-bg/install
make  -C cosmic-comp install DESTDIR="$SES" prefix="$PFX"
just  rootdir="$SES" prefix="$PFX" cosmic-idle/install
just  rootdir="$SES" prefix="$PFX" cosmic-initial-setup/install
just  rootdir="$SES" prefix="$PFX" cosmic-launcher/install
just  rootdir="$SES" prefix="$PFX" cosmic-notifications/install
just  rootdir="$SES" prefix="$PFX" cosmic-osd/install
just  rootdir="$SES" prefix="$PFX" cosmic-panel/install
just  rootdir="$SES" prefix="$PFX" cosmic-randr/install
just  rootdir="$SES" prefix="$PFX" cosmic-settings/install
make  -C cosmic-settings-daemon install DESTDIR="$SES" prefix="$PFX"
just  rootdir="$SES" prefix="$PFX" cosmic-session/install
make  -C cosmic-workspaces-epoch install DESTDIR="$SES" prefix="$PFX"
# NOTE: upstream invokes pop-launcher/install WITHOUT a prefix override, so it
# uses pop-launcher's own default. Match upstream, then normalize below.
just  rootdir="$SES" pop-launcher/install
# epoch-1.2.0 migrated the portal from make to just (Makefile removed).
just  rootdir="$SES" prefix="$PFX" xdg-desktop-portal-cosmic/install

# Normalize any /usr/local payload (e.g. from pop-launcher's default prefix)
# into /usr, since dh_usrlocal forbids /usr/local in packages.
for d in "$R"/*/; do
    if [ -d "${d}usr/local" ]; then
        echo "normalizing /usr/local -> /usr in ${d}"
        cp -a "${d}usr/local/." "${d}usr/"
        rm -rf "${d}usr/local"
    fi
done

echo "=== staged package trees ==="
du -sh "$R"/*/ 2>/dev/null || true
