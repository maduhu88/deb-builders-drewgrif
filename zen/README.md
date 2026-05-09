# zen

Build Debian packages of [Zen Browser](https://zen-browser.app/) from official releases, using Docker.

## Why?

Zen Browser doesn't provide official `.deb` packages. This builder repackages the official release tarball into a proper Debian package inside a Docker container, ensuring a clean and reproducible build with predictable dependency floors.

## Prerequisites

```bash
sudo apt install docker.io
sudo usermod -aG docker $USER
# Log out and back in for group changes to take effect
```

## Building

```bash
./scripts/build-deb.sh
```

Or specify a version:
```bash
./scripts/build-deb.sh 1.19.12b
```

Build against a specific Ubuntu base (default `24.04`):
```bash
./scripts/build-deb.sh 1.19.12b 26.04
```

### Why Ubuntu 24.04 is the default base

The build base sets the dependency floor for the resulting `.deb`. Ubuntu 24.04 is the oldest base whose runtime libraries Zen will accept (`libnss3 3.98+`, `libgtk-3-0t64`, etc.) and is the base used by Pop!_OS COSMIC. Building on 24.04 produces a package installable on 24.04, 26.04, and current Pop!_OS — a strict superset of what a 26.04 base would support.

### Install
```bash
sudo apt install ./zen-browser_1.19.12b-1_amd64.deb
```

### Launch
```bash
zen
```

## Credits

Thanks to the [Zen Browser](https://zen-browser.app/) team for creating a privacy-focused Firefox-based browser.

- Website: https://zen-browser.app/
- GitHub: https://github.com/zen-browser/desktop
