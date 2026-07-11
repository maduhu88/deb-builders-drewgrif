# deb-builders

Scripts and Debian packaging for building `.deb` packages of software that doesn't ship official Debian packages. All packages are available via [ButterRepo](https://codeberg.org/justaguylinux/butterrepo).

## Packages

| Package | Type | Description |
|---------|------|-------------|
| [ghostty](ghostty/) | Source build (Docker) | GPU-accelerated terminal emulator |
| [geany](geany/) | Source build (native) | Lightweight IDE with plugins (latest version) |
| [rofi](rofi/) | Source build (native) | Window switcher and app launcher with Wayland support |
| [picom](picom/) | Source build (native) | Lightweight compositor for X11 |
| [ly](ly/) | Source build (Docker) | Lightweight TUI display manager |
| [helium](helium/) | Binary repackage | Privacy-focused Chromium browser |
| [zen](zen/) | Binary repackage (Docker) | Firefox-based privacy browser |
| [fzf](fzf/) | Binary repackage | General-purpose command-line fuzzy finder |
| [cosmic-desktop](cosmic-desktop/) | Source build (Docker) | Full COSMIC desktop for Debian 13, split into grouped packages + metapackage (includes cosmic-term, files, edit, store, etc.) |
| [quickshell](quickshell/) | Source build (Docker) | QtQuick/QML toolkit for building desktop shells, bars, and widgets (Wayland/X11) |

## Quick Start

Each package has its own build script:

```bash
./ghostty/scripts/build-deb.sh [version]
./geany/scripts/build-deb.sh [version]
./rofi/scripts/build-deb.sh [version]
./picom/scripts/build-deb.sh [version]
./ly/scripts/build-deb.sh [version]
./helium/scripts/build-deb.sh [version]
./zen/scripts/build-deb.sh [version]
./fzf/scripts/build-deb.sh [version]
./cosmic-desktop/scripts/build-deb.sh [version]
./quickshell/scripts/build-deb.sh [version]
```

All scripts auto-detect the latest upstream version if none is provided. See each package's README for prerequisites and details.

## Common Prerequisites

Native source builds (`geany`, `rofi`, `picom`) and binary repackages built on the host need:

```bash
sudo apt install build-essential debhelper devscripts wget curl
```

Docker-based builders (`ghostty`, `ly`, `zen`, `cosmic-desktop`, `quickshell`) need only Docker on the host:

```bash
sudo apt install docker.io
sudo usermod -aG docker $USER
# Log out and back in for group changes to take effect
```

Individual packages have additional dependencies listed in their README.

## License

Packaging scripts: GPL-2.0+ (see [LICENSE](LICENSE))

Each upstream project retains its original license. See individual package `debian/copyright` files for details.

## Support

<a href="https://www.buymeacoffee.com/justaguylinux" target="_blank"><img src="https://www.buymeacoffee.com/assets/img/custom_images/orange_img.png" alt="Buy me a coffee" /></a>

## Connect

- [YouTube](https://youtube.com/@justaguylinux) — tutorials and guides
- [Codeberg](https://codeberg.org/justaguylinux) — source code and projects
- [The Butter Lab](https://lab.justaguylinux.com) — Discourse forum
- [The Churn](https://justaguylinux.chat) — community chat (Fluxer)
- [Wiki](https://justaguy.wiki) — documentation and guides
- [Mastodon](https://fosstodon.org/@justaguylinux) — @justaguylinux@fosstodon.org
- [Butterbian](https://butterbian.org) — a Debian-based distro

---

Made with butter by JustAGuyLinux
