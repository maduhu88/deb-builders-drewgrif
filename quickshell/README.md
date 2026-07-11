# quickshell

Debian package builder for [Quickshell](https://quickshell.org) — a QtQuick/QML
toolkit for building desktop shells, bars, widgets, and overlays for Wayland
(Hyprland, Sway/i3) and X11.

Built from the official upstream source release inside a Docker container, so
the host only needs Docker.

## Build

```bash
./scripts/build-deb.sh [version] [debian-dist]
```

- `version` — upstream release without the `v` (e.g. `0.3.0`). Omit to
  auto-detect the latest tag from git.outfoxxed.me.
- `debian-dist` — target Debian suite (default `trixie`).

The resulting `.deb` lands in this directory.

## Install

```bash
sudo apt install ./quickshell_<version>-1_amd64.deb
```

The `quickshell` (and `qs`) binaries read a QML config from
`~/.config/quickshell/`; see the [upstream docs](https://quickshell.org/docs/).

## Prerequisites

Docker only:

```bash
sudo apt install docker.io
sudo usermod -aG docker $USER
# Log out and back in for group changes to take effect
```

## The Qt version caveat (important)

Quickshell links against Qt's **private** APIs. That has two consequences:

1. **It must be built against the exact Qt in the target Debian release.** This
   builder targets trixie, which ships **Qt 6.8.2**, so the `.deb` is pinned to
   trixie's Qt (via the versioned Depends `dh_shlibdeps` generates). Installing
   it on a system with a different Qt can crash with an ABI mismatch. To target
   another suite, pass it as the second argument and let the Docker image pull
   that suite's Qt.

2. **The Qt-Wayland packages are release-dependent.** For Qt < 6.10, Wayland
   support lives in separate `qt6-wayland-dev` / `qt6-wayland-private-dev`
   packages (needed on trixie). On a release shipping Qt >= 6.10 (e.g. forky),
   Wayland moved into qtbase and those two build-deps can be dropped from the
   `Dockerfile`.

This Qt coupling is also why upstream Quickshell only entered Debian proper with
**forky** (newer Qt) rather than trixie — this builder backports it to trixie by
compiling against trixie's own Qt 6.8.

### Vendored Wayland protocol

Quickshell 0.3.0 also builds the `ext-background-effect-v1` protocol
unconditionally, and that staging protocol postdates trixie's
`wayland-protocols` 1.44 (it arrived in 1.45). We vendor just that one XML under
[`wayland-protocols/`](wayland-protocols/) and feed it to the build; it is a
build-time input only, not a runtime dependency. See that directory's README for
details and removal instructions.

## Features

Enabled: Wayland + X11, Hyprland and i3/Sway integration, notifications, system
tray / status notifiers, MPRIS, PipeWire audio, PAM authentication, Polkit, and
jemalloc.

The **crash handler is disabled** (`-DCRASH_HANDLER=OFF`). Its backtrace
dependency (cpptrace) lives only in `trixie-backports`, and pulling it in would
make the package depend on a backports library at runtime. To re-enable it,
enable `trixie-backports` in the `Dockerfile`, add `libcpptrace-dev`, and remove
the `-DCRASH_HANDLER=OFF` flag.
