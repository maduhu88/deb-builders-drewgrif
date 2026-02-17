# zen

Build Debian packages of [Zen Browser](https://zen-browser.app/) from official releases.

## Why?

Zen Browser doesn't provide official `.deb` packages. This builder repackages the official release tarball into a proper Debian package.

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
./scripts/build-deb.sh 1.18.8b
```

### Install:
```bash
sudo apt install ./zen-browser_1.18.8b-1_amd64.deb
```

### Launch:
```bash
zen
```

## Credits

Thanks to the [Zen Browser](https://zen-browser.app/) team for creating a privacy-focused Firefox-based browser.

- Website: https://zen-browser.app/
- GitHub: https://github.com/zen-browser/desktop
