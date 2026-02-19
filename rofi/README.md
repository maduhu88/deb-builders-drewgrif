# rofi

Build [rofi 2.0+](https://github.com/davatorium/rofi) as a Debian package from source with full Wayland and X11 support.

## Why?

Debian stable ships rofi 1.7.5 which lacks native Wayland support. This builder fetches the latest upstream release, compiles it, and produces a `.deb` you can install directly or host in your own repo.

## Quick Start

Install the build dependencies:

```bash
sudo apt install build-essential debhelper devscripts meson ninja-build \
    bison flex \
    libpango1.0-dev libcairo2-dev libglib2.0-dev libgdk-pixbuf-2.0-dev \
    libstartup-notification0-dev libxkbcommon-dev libxkbcommon-x11-dev \
    libwayland-dev wayland-protocols \
    libxcb-xkb-dev libxcb-randr0-dev libxcb-ewmh-dev \
    libxcb-icccm4-dev libxcb-cursor-dev libxcb-util-dev
```

Build the package:

```bash
./scripts/build-deb.sh
```

The script will fetch the latest version from GitHub and prompt you to confirm. You can also pass a specific version:

```bash
./scripts/build-deb.sh 2.0.0
```

Install the resulting `.deb`:

```bash
sudo apt install ./rofi_*.deb
```

If you use [ButterRepo](https://codeberg.org/justaguylinux/butterrepo), rofi is available directly:

```bash
sudo apt install rofi
```

## How It Works

1. Downloads the upstream release tarball from GitHub
2. Builds rofi with meson/ninja (release mode, `/usr` prefix)
3. Packages the result as a `.deb` using dpkg-buildpackage
4. The produced package conflicts with/replaces `rofi-wayland` to avoid issues with the old transition package

## Credits

- Upstream: [davatorium/rofi](https://github.com/davatorium/rofi) by [Dave Davenport](https://github.com/DaveDavenport)
- Packaging: [justaguylinux](https://codeberg.org/justaguylinux)
