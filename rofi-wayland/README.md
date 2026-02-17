# rofi-wayland

Build rofi-wayland as a Debian package from source.

## Why?

Debian ships the original rofi which lacks native Wayland support. This builder compiles the [lbonn/rofi](https://github.com/lbonn/rofi) Wayland fork from source and packages it as a `.deb`.

## Prerequisites

```bash
sudo apt install build-essential debhelper devscripts meson ninja-build \
    bison flex check \
    libpango1.0-dev libcairo2-dev libglib2.0-dev libgdk-pixbuf-2.0-dev \
    libstartup-notification0-dev libxkbcommon-dev libxkbcommon-x11-dev \
    libwayland-dev wayland-protocols \
    libxcb-xkb-dev libxcb-randr0-dev libxcb-xinerama0-dev libxcb-ewmh-dev \
    libxcb-icccm4-dev libxcb-cursor-dev libxcb-util-dev libxcb-keysyms1-dev
```

## Building

```bash
./scripts/build-deb.sh 1.7.9+wayland1
```

Or let it auto-detect the latest version:
```bash
./scripts/build-deb.sh
```

### Install:
```bash
sudo apt install ./rofi-wayland_1.7.9.wayland1-1_amd64.deb
```

**Note:** This package conflicts with the standard `rofi` package. Installing `rofi-wayland` will replace `rofi`.

## Credits

Thanks to [lbonn](https://github.com/lbonn) for maintaining the Wayland fork and [Dave Davenport](https://github.com/DaveDavenport) for creating rofi.

- Upstream rofi: https://github.com/davatorium/rofi
- Wayland fork: https://github.com/lbonn/rofi
