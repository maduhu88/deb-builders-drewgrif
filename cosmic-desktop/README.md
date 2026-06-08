# cosmic-desktop

Build the **full COSMIC desktop environment** (System76) as a set of Debian
packages for Debian 13 (trixie), using Docker.

This builds the entire [`cosmic-epoch`](https://github.com/pop-os/cosmic-epoch)
meta-repo **once** in a clean container, then splits the result into grouped
binary packages plus a `cosmic-desktop` metapackage — the same model Debian
uses for KDE/GNOME.

> **Status:** builds end-to-end on Debian 13 and produces all 11 packages
> (verified: correct metapackage deps, auto-resolved shlibs, functional greeter,
> no `/usr/local` leaks, real wallpapers). Not yet tested as a live session on
> real hardware. See the [Verification checklist](#verification-checklist).

## Packages produced

| Package | Arch | Contents |
|---------|------|----------|
| `cosmic-desktop` | all | Metapackage → depends on everything below |
| `cosmic-session` | amd64 | Compositor, session, panel, applets, app library, launcher (+ pop-launcher), settings, settings-daemon, workspaces, notifications, OSD, background, idle, randr, initial-setup, XDG portal |
| `cosmic-greeter` | amd64 | Login manager (not auto-enabled) |
| `cosmic-icons` | all | Icon theme |
| `cosmic-wallpapers` | all | Default wallpapers (large; split out) |
| `cosmic-term` | amd64 | Terminal |
| `cosmic-files` | amd64 | File manager |
| `cosmic-edit` | amd64 | Text editor |
| `cosmic-store` | amd64 | App store |
| `cosmic-player` | amd64 | Media player |
| `cosmic-screenshot` | amd64 | Screenshot tool |

## Prerequisites

```bash
sudo apt install docker.io
sudo usermod -aG docker $USER
# Log out and back in for group changes to take effect
```

A lot of free disk (the workspace + target dir is many GB) and time (a full
from-scratch Rust compile of the whole stack).

## Building

```bash
./scripts/build-deb.sh            # auto-detect latest epoch-* tag
./scripts/build-deb.sh 1.0.15     # pin a version
./scripts/build-deb.sh 1.0.15 trixie
```

All `cosmic-*.deb` files land in this directory.

### Install

```bash
sudo apt install ./cosmic-desktop_1.0.15-1_all.deb ./cosmic-*_1.0.15-1_*.deb
```

Then pick "COSMIC" from your existing display manager's session list, or run
`start-cosmic` from a TTY.

### Using the COSMIC greeter as your login manager

Installing the packages never changes your login screen. To make COSMIC own the
login screen, use the helper (reversible):

```bash
sudo ./scripts/enable-cosmic-greeter.sh enable    # switch to cosmic-greeter
sudo ./scripts/enable-cosmic-greeter.sh status    # inspect current state
sudo ./scripts/enable-cosmic-greeter.sh disable   # revert to previous DM
```

The `cosmic-greeter` package drives [`greetd`](https://man.sr.ht/~kennylevinsen/greetd/)
(`greetd --config /etc/greetd/cosmic-greeter.toml`), so it depends on `greetd`
and ships the systemd units, PAM stack (`/etc/pam.d/cosmic-greeter`), and greetd
config. None of those are auto-enabled — the helper does the
`display-manager.service` switch deliberately.

> Why a helper and not a packaged `postinst`? Auto-registering a display manager
> (and disabling your current one) on package install is intrusive and easy to
> get wrong on a remote/headless box. The helper keeps that an explicit,
> reversible, opt-in action.

## How it works

1. `debian:trixie-slim` container + full COSMIC build deps + `mold`/`lld`.
2. Rust via rustup, pinned to a version that satisfies libcosmic (>= 1.93).
3. `git clone --recurse-submodules` of `cosmic-epoch` at `epoch-${VERSION}`.
4. `just build` compiles the whole workspace once (shared `target/`).
5. `scripts/stage-split.sh` runs each component's **own** `install` recipe with
   `rootdir` pointed at its target package's staging dir under `/tmp/stage` —
   so files are routed exactly, no `.install` glob guessing.
6. `debian/rules` copies each `/tmp/stage/<pkg>` into its binary package and
   `dpkg-buildpackage` emits all the `.deb`s.

## Verification checklist

First real build is most likely to need attention here:

- **Rust version floor.** Default pin is `1.93.0`. If any component needs newer,
  the build fails fast (before heavy compiling) with an explicit
  "rustc X is not supported" message — bump `RUST_VERSION` and rerun.
- **`pop-launcher` install prefix.** Upstream invokes `pop-launcher/install`
  without a `prefix` override, so it may install under `/usr/local`.
  `stage-split.sh` normalizes `/usr/local` → `/usr` to satisfy `dh_usrlocal`;
  confirm the launcher binary actually lands in `cosmic-session`'s `usr/bin`.
- **git-lfs assets.** `cosmic-wallpapers` / `cosmic-icons` may use LFS; `git-lfs`
  is installed in the image, but verify the wallpapers are real files, not
  pointers, in the produced `cosmic-wallpapers` package.
- **Per-package `shlibs` deps** are auto-computed; spot-check that
  `cosmic-session`'s `Depends` look sane (mesa, wayland, seat, input, etc.).
- **Greeter enablement / display-manager integration** is deliberately left to
  the admin via `scripts/enable-cosmic-greeter.sh`.

## Component coverage

The cosmic-epoch README lists 26 "Components of COSMIC Desktop". This builder
ships **25 of them** (bundled per the table above). The 26th,
`cosmic-theme-editor`, is *listed* in that README but is **not buildable from
cosmic-epoch** — it is not a submodule, not in the `justfile` build/install
recipes, and its upstream repo is archived (Feb 2024) with its functionality
merged into `cosmic-settings`. So it is intentionally not packaged.

## Known issues

### Duplicate polkit authentication agent

On a non-Pop host that already has another desktop's polkit agent installed
(`lxpolkit`, `polkit-gnome`, `mate-polkit`, `xfce-polkit`, …), you may see:

```
GDBus.Error:org.freedesktop.PolicyKit1.Error.Failed:
An authentication agent already exists for the given subject
```

COSMIC starts its own polkit agent; the foreign agent autostarts in *every*
session (via `/etc/xdg/autostart/*.desktop`) and races to register for the same
session. Whichever registers first wins; the loser errors. It is a race, so the
visible dialog is intermittent — but the conflict is present on every COSMIC
login, and it is undefined which agent ends up handling password prompts.

Fix: stop the foreign agent **in COSMIC only** with a per-user autostart
override (keeps it working in your other sessions). For `lxpolkit`:

```bash
mkdir -p ~/.config/autostart
cp /etc/xdg/autostart/lxpolkit.desktop ~/.config/autostart/
printf 'NotShowIn=COSMIC;\n' >> ~/.config/autostart/lxpolkit.desktop
```

Log out of COSMIC and back in. (Substitute the relevant `*.desktop` name for
other agents.) Do **not** purge the agent package — that breaks polkit prompts
in your other desktop/WM sessions.

## Credits

Thanks to [System76](https://system76.com/) and the
[COSMIC](https://github.com/pop-os/cosmic-epoch) contributors.
