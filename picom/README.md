# picom (yshui fork)

Build [yshui/picom](https://github.com/yshui/picom) as a Debian package from source. This packages the **yshui upstream** — the original/canonical picom, not a third-party fork.

## Why?

Debian stable ships an older version of picom. This builder fetches the latest upstream release, compiles it with meson/ninja, and produces a `.deb` you can install directly or host in your own repo.

## Quick Start

Install the build dependencies:

```bash
sudo apt install build-essential debhelper devscripts meson ninja-build \
    uthash-dev \
    libconfig-dev libdbus-1-dev libegl-dev libev-dev libgl-dev \
    libepoxy-dev libpcre2-dev libpixman-1-dev libx11-xcb-dev \
    libxcb1-dev libxcb-composite0-dev libxcb-damage0-dev \
    libxcb-dpms0-dev libxcb-glx0-dev libxcb-image0-dev \
    libxcb-present-dev libxcb-randr0-dev libxcb-render0-dev \
    libxcb-render-util0-dev libxcb-shape0-dev libxcb-util-dev \
    libxcb-xfixes0-dev libxext-dev
```

Build the package:

```bash
./scripts/build-deb.sh
```

The script will fetch the latest version from GitHub and prompt you to confirm. You can also pass a specific version:

```bash
./scripts/build-deb.sh 13
```

Install the resulting `.deb`:

```bash
sudo apt install ./picom_*.deb
```

## Install via ButterRepo

If you'd rather skip building, picom is available from [ButterRepo](https://codeberg.org/justaguylinux/butterrepo):

```bash
# Add repository GPG key
curl -fsSL https://justaguylinux.codeberg.page/butterrepo/key.asc | sudo gpg --dearmor -o /usr/share/keyrings/butterrepo.gpg

# Add repository to sources
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/butterrepo.gpg] https://justaguylinux.codeberg.page/butterrepo stable main" | sudo tee /etc/apt/sources.list.d/butterrepo.list

# Update and install
sudo apt update && sudo apt install picom
```

## How It Works

1. Downloads the upstream release tarball from GitHub
2. Builds picom with meson/ninja (release mode, `/usr` prefix)
3. Packages the result as a `.deb` using dpkg-buildpackage

## Credits

- Upstream: [yshui/picom](https://github.com/yshui/picom) by [yshui](https://github.com/yshui)
- Packaging: [justaguylinux](https://codeberg.org/justaguylinux)
