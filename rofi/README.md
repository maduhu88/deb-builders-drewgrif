# rofi

Build rofi as a Debian package from source.

## Why?

Debian stable ships rofi 1.7.5 which lacks native Wayland support. This builder compiles [rofi 2.0+](https://github.com/davatorium/rofi) from source and packages it as a `.deb` with full Wayland and X11 support.

## Prerequisites

```bash
sudo apt install build-essential debhelper devscripts meson ninja-build \
    bison flex check \
    libpango1.0-dev libcairo2-dev libglib2.0-dev libgdk-pixbuf-2.0-dev \
    libstartup-notification0-dev libxkbcommon-dev libxkbcommon-x11-dev \
    libwayland-dev wayland-protocols \
    libxcb-xkb-dev libxcb-randr0-dev libxcb-ewmh-dev \
    libxcb-icccm4-dev libxcb-cursor-dev libxcb-util-dev
```

## Building

```bash
./scripts/build-deb.sh 2.0.0
```

Or let it auto-detect the latest version:
```bash
./scripts/build-deb.sh
```

### Install

If installing from this build directory:
```bash
sudo apt install ./rofi_2.0.0-1_amd64.deb
```

Or if using [ButterRepo](https://codeberg.org/justaguylinux/butterrepo):
```bash
sudo apt install rofi
```

## Credits

Thanks to [Dave Davenport](https://github.com/DaveDavenport) for creating rofi.

- Upstream: https://github.com/davatorium/rofi
