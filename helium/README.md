# helium

Build Debian packages of [Helium Browser](https://github.com/imputnet/helium) from official releases.

## Why?

Helium doesn't provide official `.deb` packages. This builder repackages the official release tarball into a proper Debian package.

## Prerequisites

```bash
sudo apt install build-essential debhelper devscripts wget
```

## Building

```bash
./scripts/build-deb.sh
```

Or specify a version:
```bash
./scripts/build-deb.sh 0.6.4.1
```

### Install:
```bash
sudo apt install ./helium-browser_0.6.4.1-1_amd64.deb
```

## Ubuntu 24.04+ Users

Ubuntu 24.04+ requires additional AppArmor configuration. See [UBUNTU_24.04.md](UBUNTU_24.04.md) for details.

## Credits

Thanks to the [Helium Browser](https://github.com/imputnet/helium) team for creating a privacy-focused, lightweight Chromium-based browser.

- GitHub: https://github.com/imputnet/helium
- Website: https://helium.computer/
