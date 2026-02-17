# ghostty

Build Ghostty terminal emulator as a Debian package using Docker.

## Why?

Ghostty doesn't provide official `.deb` packages. This builder compiles it from the official source tarball inside a Docker container, ensuring a clean and reproducible build.

## Prerequisites

```bash
sudo apt install docker.io
sudo usermod -aG docker $USER
# Log out and back in for group changes to take effect
```

## Building

```bash
./scripts/build-deb.sh 1.2.3
```

Or let it auto-detect the latest version:
```bash
./scripts/build-deb.sh
```

Build for a specific Debian release:
```bash
./scripts/build-deb.sh 1.2.3 trixie
./scripts/build-deb.sh 1.2.3 bookworm
```

### Install:
```bash
sudo apt install ./ghostty_1.2.3-1_amd64.deb
```

## Zig Version Requirements

| Ghostty | Zig |
|---------|-----|
| 1.0.x, 1.1.x | 0.13.0 |
| 1.2.x | 0.14.1 |

Update `ZIG_VERSION` in `scripts/build-deb.sh` if building a different Ghostty series.

## Credits

Thanks to [Mitchell Hashimoto](https://mitchellh.com/) and the [Ghostty](https://ghostty.org/) contributors.

- Website: https://ghostty.org
- GitHub: https://github.com/ghostty-org/ghostty
