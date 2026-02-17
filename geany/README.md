# geany

Build `geany-latest` Debian packages from source with all plugins included.

## Why?

Debian Trixie ships Geany 2.0. This builder compiles Geany 2.1 from source as `geany-latest`, including all 46 plugins in a single package.

## Prerequisites

```bash
sudo apt install build-essential debhelper devscripts wget intltool \
    python3-docutils libgtk-3-dev libglib2.0-dev libenchant-2-dev \
    libgit2-dev libmarkdown2-dev libwebkit2gtk-4.1-dev
```

## Building

```bash
./scripts/build-deb.sh
```

Or specify a version:
```bash
./scripts/build-deb.sh 2.1
```

### Install:
```bash
sudo apt install ./geany-latest_2.1-1_amd64.deb
```

**Note:** This package conflicts with the standard `geany` and `geany-plugins` packages.

## Credits

Thanks to the [Geany](https://www.geany.org/) developers.

- Website: https://www.geany.org/
- GitHub: https://github.com/geany/geany
- Plugins: https://github.com/geany/geany-plugins
