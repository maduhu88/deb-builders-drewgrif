# ly

Build [fairyglade/ly](https://github.com/fairyglade/ly) as a Debian package from source. ly is a lightweight TUI display manager supporting X11 and Wayland sessions.

## Why?

ly is not packaged in Debian. This builder compiles it from the upstream source using Zig inside Docker and produces a `.deb` you can install directly or host in your own repo.

## Prerequisites

Only Docker is required on the host:

```bash
sudo apt install docker.io
sudo usermod -aG docker $USER
# Log out and back in for group membership to take effect
```

## Quick Start

Build the package (targets Debian Trixie by default):

```bash
./scripts/build-deb.sh
```

The script fetches the latest release from GitHub and prompts you to confirm. You can also pass a specific version and/or target distro:

```bash
./scripts/build-deb.sh 1.0.3          # trixie (default)
./scripts/build-deb.sh 1.0.3 forky    # forky
```

Install the resulting `.deb`:

```bash
sudo apt install ./ly_*.deb
```

## Activating ly

During `apt install`, debconf will ask:

> **Make ly the default display manager?**

If you answer **yes**, the installer automatically:
- Disables any existing display manager (gdm3, sddm, lightdm, etc.)
- Disables `getty@tty2.service` so ly can own that TTY exclusively
- Enables `ly@tty2.service`

Then just reboot. If you answer **no**, ly is installed but not activated — instructions for manual setup are printed at the end.

Removing the package re-enables `getty@tty2.service` automatically.

## Configuration

ly's config file is at `/etc/ly/config.ini`. It is fully commented and covers TTY selection, auto-login, animation settings, default session, and more.

The config is marked as a **conffile** — package upgrades will not overwrite your changes.

## Install via ButterRepo

If you'd rather skip building, ly is available from [ButterRepo](https://codeberg.org/justaguylinux/butterrepo):

```bash
# Add repository GPG key
curl -fsSL https://justaguylinux.codeberg.page/butterrepo/key.asc | sudo gpg --dearmor -o /usr/share/keyrings/butterrepo.gpg

# Add repository to sources
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/butterrepo.gpg] https://justaguylinux.codeberg.page/butterrepo stable main" | sudo tee /etc/apt/sources.list.d/butterrepo.list

# Update and install
sudo apt update && sudo apt install ly
```

## How It Works

1. Pulls a `debian:trixie-slim` (or `forky-slim`) Docker image
2. Downloads Zig 0.15.x and the ly source tarball inside the container
3. Builds and installs ly with `zig build installexe -Dinit_system=systemd`
   - X11 support is enabled by default (via libxcb)
   - Wayland sessions are supported natively
4. Packages the result as a `.deb` using dpkg-buildpackage

## Notes

- **Zig version**: pinned to 0.15.2, matching ly's declared `minimum_zig_version`.
- **Version detection**: ly uses git tags without formal GitHub releases. The build script queries the tags API to find the latest version.
- **Multiple display managers**: Having two DM services enabled at boot can cause unpredictable behavior. Always disable your previous DM before activating ly.
- **Log file**: ly writes session logs to `~/.local/state/ly-session.log` and system logs to `/var/log/ly.log`.

## Credits

- Upstream: [fairyglade/ly](https://github.com/fairyglade/ly)
- Packaging: [justaguylinux](https://codeberg.org/justaguylinux)
