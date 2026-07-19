# COSMIC on Debian 13 (Trixie) — Video Talking Points

Narrative outline for the video on creating and using the COSMIC desktop
packages for Debian stable.

---

## 1. The Hook / The Problem

> COSMIC is System76's new Rust-based desktop. It's not in Debian 13 — and it
> basically *can't* be.

- Trixie is **stable**: it froze with a Rust compiler that's too old to build
  COSMIC.
- COSMIC's requirements keep moving — each release has bumped the minimum
  Rust version.
- Stable Debian and a fast-moving desktop are fundamentally in tension.
- **So I built a pipeline that bridges the two.**

## 2. How It's Built

- Everything happens in a **Docker container based on trixie itself** — the
  resulting binaries link against the exact libraries a trixie system has.
  Clean room, reproducible, nothing pollutes the host.
- Rust comes from **rustup, pinned to the version upstream needs** — not
  Debian's packages. That's the escape hatch that makes stable + COSMIC
  possible.
- The builder clones System76's meta-repo at an exact **release tag**
  (epoch-1.3.0): all 27 components at the versions upstream shipped together,
  not random git snapshots.
- Instead of writing install rules for hundreds of files, the builder
  **reuses upstream's own install recipes** but redirects each component into
  the right package. When upstream adds files, they route themselves
  automatically.

## 3. The Packaging Philosophy (decisions matter)

- Not one giant deb, not 27 tiny ones: **12 packages**.
  - The desktop core is one package — compositor, panel, applets are useless
    apart.
  - The apps (Files, Terminal, Edit, Store, Player, Screenshot, Monitor) are
    **separate debs you can install standalone** — they even run on X11 under
    other desktops.
  - `cosmic-desktop` is a metapackage that pulls in the whole thing:
    **`apt install cosmic-desktop` *is* the installer.**
- The greeter is a **proper Debian display manager**:
  - Registers via debconf.
  - *Asks* before taking over your login screen if you already have one.
  - Cleanly removable.
  - Took real work — upstream's release doesn't even ship the systemd units
    for it.

## 4. War Stories

- **The one-line release note that would have killed the build.** "Portal
  migrated from make to just" — would have crashed the build 45 minutes in,
  on the *last* component. Upstream's own build file still hasn't caught up;
  my builder patches it.
- **The greeter black screen saga.** The compositor loads its graphics
  libraries at runtime (dlopen), so Debian's automatic dependency scanner
  can't see them — the first clean-machine test just black-screened until
  those deps were added by hand.
- **Releases quietly add system libraries.** 1.3 added dav1d for AVIF
  wallpaper support. Every version bump gets a pre-flight check against the
  release notes before the build runs.

## 5. Usage (the demo)

- Add the signed apt repo — hosted free on **Codeberg Pages** — then:

  ```bash
  sudo apt install cosmic-desktop
  ```

- Updates arrive like any other package — `apt upgrade` — because it's a
  real signed repository, not a script that curls binaries onto your system.

## 6. The Kicker / Outro

> COSMIC will eventually land in Debian proper — but when trixie's successor
> freezes, *that* version freezes too. This repo exists so stable Debian
> users can keep tracking current COSMIC releases.
>
> **Stable base, fresh desktop.**

---

## Accuracy Note

Say "built *for* trixie against trixie's libraries," **not** "packaged by
Debian" — it's a third-party repo. That also frames the trust story as a
positive: signed Release file, build scripts visible on Codeberg.

## Quick Reference

- Repo page: `justaguylinux.codeberg.page/cosmic-trixie`
- Builder source: `codeberg.org/justaguylinux/deb-builders` (cosmic-desktop/)
- Current release: epoch-1.3.0 → 12 debs, ~200 MB
- Components: 26 of upstream's 27 built (cosmic-theme-editor is archived
  upstream, merged into cosmic-settings) + cosmic-wallpapers
