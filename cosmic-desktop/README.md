# cosmic-desktop

Build the **full COSMIC desktop environment** (System76) as a set of Debian
packages for Debian 13 (trixie), using Docker.

This builds the entire [`cosmic-epoch`](https://github.com/pop-os/cosmic-epoch)
meta-repo **once** in a clean container, then splits the result into grouped
binary packages plus a `cosmic-desktop` metapackage — the same model Debian
uses for KDE/GNOME.

> **Status:** builds end-to-end on Debian 13 and produces all 13 packages
> (verified: correct metapackage deps, auto-resolved shlibs, functional greeter,
> no `/usr/local` leaks, real wallpapers). Tested as a live session on real
> trixie hardware. See the [Verification checklist](#verification-checklist).

## Packages produced

| Package | Arch | Contents |
|---------|------|----------|
| `cosmic-desktop` | all | Metapackage → depends on everything below |
| `cosmic-session` | amd64 | Compositor, session, panel, applets, app library, launcher (+ pop-launcher), settings, settings-daemon, workspaces, notifications, OSD, background, idle, randr, initial-setup, XDG portal |
| `cosmic-greeter` | amd64 | Login manager (registers as the system display manager via debconf — see below) |
| `cosmic-icons` | all | Icon theme |
| `cosmic-wallpapers` | all | Default wallpapers (large; split out) |
| `cosmic-term` | amd64 | Terminal |
| `cosmic-files` | amd64 | File manager |
| `cosmic-edit` | amd64 | Text editor |
| `cosmic-store` | amd64 | App store |
| `cosmic-player` | amd64 | Media player |
| `cosmic-screenshot` | amd64 | Screenshot tool |
| `cosmic-monitor` | amd64 | System monitor (upstream since epoch-1.1.0) |
| `cosmic-sound-theme` | all | Sound theme (upstream since epoch-1.4.0) |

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

### The COSMIC greeter (login manager)

`cosmic-greeter` registers itself as the system display manager **the standard
Debian way**, via debconf — like `gdm3`/`lightdm`/`sddm`:

- If another DM is already registered with debconf, you get the standard
  "Default display manager" prompt to choose between them.
- If cosmic-greeter is the only registered DM, you get a direct yes/no:
  **"Make COSMIC your system login manager?"** (defaults to yes). Answer **no**
  and cosmic-greeter does *not* claim `display-manager.service` — your existing
  login method is left untouched. This opt-out is specific to this build; it
  closes the gap where upstream would silently take the slot when no other
  *registered* DM exists (e.g. autologin, `startx`, or a hand-enabled SDDM/`ly`).

To switch **to** COSMIC later, run `sudo dpkg-reconfigure cosmic-greeter` and
answer yes. To switch **away** from COSMIC, use
`sudo ./scripts/enable-cosmic-greeter.sh disable` (the helper restores your
previous DM; a plain reconfigure-decline does not undo an existing takeover,
deliberately, so it can't clobber a hand-enabled SDDM).

> One edge case: on a machine with **no login manager at all**, declining still
> leaves `greetd`'s minimal text login, because `greetd` is COSMIC's backend and
> auto-enables itself. Run `sudo systemctl disable greetd.service` if you want no
> login screen there.

So on most systems `apt install cosmic-desktop` (accepting the default) gives you
a COSMIC login screen on next boot. It drives
[`greetd`](https://man.sr.ht/~kennylevinsen/greetd/)
(`greetd --config /etc/greetd/cosmic-greeter.toml`), depends on `greetd`, and
ships the systemd units, PAM stack (`/etc/pam.d/cosmic-greeter`), and greetd
config.

Check your boot target with `systemctl get-default`:

- **`graphical.target`** → nothing more to do; reboot into COSMIC. (No
  `set-default` needed — it's already graphical.)
- **`multi-user.target`** (minimal / console-boot, e.g. a netinst base) → also
  switch to graphical boot:

  ```bash
  sudo systemctl set-default graphical.target
  ```

> **Non-standard login setups:** if you log in via autologin, `startx` /
> `.xinitrc`, or a display manager that doesn't register with Debian's
> `display-manager` system (e.g. `ly`), debconf can't see it — so on install
> you get the **"Make COSMIC your system login manager?"** question. Answer
> **no** to keep your current method, or **yes** to let COSMIC take the
> `display-manager.service` slot (disable the other one first so they don't
> fight over the console). Standard DMs — gdm3, lightdm, sddm — are visible to
> debconf and coordinate via the "Default display manager" prompt instead.

> **Tested target:** these packages are built and tested on **Debian 13
> (trixie)**. Running them on **testing/forky** or **sid** is unvalidated — the
> newer Mesa / PAM / systemd there can break the greeter at session start
> (correct password accepted, then bounced straight back to the login screen as
> `greetd` restarts the crashed session — looks like a rejected password but is
> not). If login fails on a non-trixie system, check
> `journalctl -b -t greetd` (the PAM verdict) and `journalctl -b _UID=$(id -u <user>)`
> (the COSMIC session/compositor crash) before suspecting your password.

**Manual override (reversible):** to switch the active DM to/from COSMIC
yourself — e.g. to revert without uninstalling — use the helper:

```bash
sudo ./scripts/enable-cosmic-greeter.sh enable    # force cosmic-greeter as DM
sudo ./scripts/enable-cosmic-greeter.sh status    # inspect current state
sudo ./scripts/enable-cosmic-greeter.sh disable   # revert to previous DM
```

## How it works

1. `debian:trixie-slim` container + full COSMIC build deps + `mold`/`lld`.
2. Rust via rustup, pinned to a version that satisfies the whole workspace
   (>= 1.95 since epoch-1.1.0; cosmic-monitor sets the floor).
3. `git clone --recurse-submodules` of `cosmic-epoch` at `epoch-${VERSION}`.
4. `just build` compiles the whole workspace once (shared `target/`).
5. `scripts/stage-split.sh` runs each component's **own** `install` recipe with
   `rootdir` pointed at its target package's staging dir under `/tmp/stage` —
   so files are routed exactly, no `.install` glob guessing.
6. `debian/rules` copies each `/tmp/stage/<pkg>` into its binary package and
   `dpkg-buildpackage` emits all the `.deb`s.

## Verification checklist

First real build is most likely to need attention here:

- **Rust version floor.** Current pin is `1.95.0` (set in *both*
  `scripts/build-deb.sh` and the Dockerfile — the script's `--build-arg` wins).
  If any component needs newer, the build fails fast (before heavy compiling)
  with an explicit "rustc X is not supported" message — bump `RUST_VERSION` in
  both places and rerun. The floor moves on most upstream minor releases.
- **`pop-launcher` install prefix.** Upstream invokes `pop-launcher/install`
  without a `prefix` override, so it may install under `/usr/local`.
  `stage-split.sh` normalizes `/usr/local` → `/usr` to satisfy `dh_usrlocal`;
  confirm the launcher binary actually lands in `cosmic-session`'s `usr/bin`.
- **git-lfs assets.** `cosmic-wallpapers` / `cosmic-icons` may use LFS; `git-lfs`
  is installed in the image, but verify the wallpapers are real files, not
  pointers, in the produced `cosmic-wallpapers` package.
- **Per-package `shlibs` deps** are auto-computed; spot-check that
  `cosmic-session`'s `Depends` look sane (mesa, wayland, seat, input, etc.).
- **Greeter enablement / display-manager integration** happens automatically via
  debconf on install (see [The COSMIC greeter](#the-cosmic-greeter-login-manager)).
  `scripts/enable-cosmic-greeter.sh` is the manual override for switching the
  active DM to/from COSMIC after the fact.

## Component coverage

The cosmic-epoch README (as of epoch-1.4.0) lists 28 "Components of COSMIC
Desktop". This builder ships **27 of them** (bundled per the table above),
including `cosmic-sound-theme` (new in 1.4.0), which is a submodule but not
wired into the meta `justfile` — `stage-split.sh` builds it directly with
meson. The 28th, `cosmic-theme-editor`, is *listed* in that README but is
**not buildable from cosmic-epoch** — it is not a submodule, not in the
`justfile` build/install recipes, and its upstream repo is archived (Feb 2024)
with its functionality merged into `cosmic-settings`. So it is intentionally
not packaged.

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

### pkexec GUI apps (Timeshift, GParted, …) fail with "cannot open display"

**Fixed in 1.5.0-1** — kept here for older installs. Launching a GUI tool that
elevates through pkexec (e.g. Timeshift's `timeshift-launcher`) shows the
password prompt and then nothing; run from a terminal it prints
`cannot open display`, yet `sudo -E timeshift-launcher` works.

Two stacked causes. First, pkexec's `allow_gui` sanitized environment keeps
only `DISPLAY` and `XAUTHORITY` — `WAYLAND_DISPLAY` / `XDG_RUNTIME_DIR` are
stripped — so the app runs as root on the **X11** backend against COSMIC's
Xwayland. (`sudo -E` works because the full environment survives and GTK talks
Wayland directly.) Second, on a minimal base the session had no Xwayland *at
all*: cosmic-comp spawns the `Xwayland` binary at runtime, so it never appears
in `${shlibs:Depends}`, and nothing else pulled it in — the compositor silently
runs Wayland-only. Even with Xwayland present, its X server refuses root:
cosmic-comp starts it without an auth cookie, leaving the implicit
"only the owning UID may connect" rule.

Since 1.5.0-1, `cosmic-session` depends on `xwayland`, recommends
`x11-xserver-utils` (for `xhost`), and ships
`/etc/xdg/autostart/cosmic-xhost-root.desktop` (COSMIC sessions only) →
`/usr/libexec/cosmic-xhost-root`, which grants root access to the session's
Xwayland at login. The helper probes `/tmp/.X11-unix/X*` for the right display
because autostart units under COSMIC run without `DISPLAY` in their
environment (cosmic-session never imports it into the systemd user manager).
Granting root display access is not a security regression — root already has
full access to the machine. (1.4.0-2 shipped an earlier, incomplete version of
this fix: it relied on `$DISPLAY` being set and didn't install xwayland.)

On older packages, the manual equivalent is:

```bash
sudo apt install xwayland x11-xserver-utils   # then log out and back in
xhost +si:localuser:root                      # per session; may need DISPLAY=:1 etc.
```

### Logging in from lightdm may crash back to the login screen

Selecting the COSMIC session from **lightdm** can fail: the password is
accepted, then you're bounced straight back to lightdm. The same session starts
fine from a console login (`start-cosmic`) or from cosmic-greeter — the
packages are healthy; it's the lightdm launch path that's fragile.

The signature is `xhost`/`xrdb` "unable to open display" errors in
`~/.xsession-errors`: Debian's lightdm runs **every** session — Wayland ones
included — through the X11 startup scripts in `/etc/X11/Xsession.d`
(`session-wrapper=/etc/X11/Xsession`), and COSMIC's multi-stage startup
(`start-cosmic` → systemd user units → D-Bus) doesn't reliably survive the
environment that produces. Simpler compositors (e.g. sway) often launch from
lightdm without trouble, so this is a COSMIC/lightdm interaction, not a blanket
lightdm-Wayland failure.

Fix — use cosmic-greeter for login (the supported path for these packages):

```bash
sudo dpkg-reconfigure cosmic-greeter
```

and pick **cosmic-greeter** at the prompt. This is fully reversible (rerun and
pick your old DM — lightdm stays installed), and your other desktops still
appear in cosmic-greeter's session picker. lightdm-launched COSMIC is a known
rough edge with no planned workaround in the packages.

## Credits

Thanks to [System76](https://system76.com/) and the
[COSMIC](https://github.com/pop-os/cosmic-epoch) contributors.
