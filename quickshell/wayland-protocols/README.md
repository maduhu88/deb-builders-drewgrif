# Vendored Wayland protocol

`ext-background-effect-v1.xml` is vendored here because Quickshell 0.3.0 builds
the `ext-background-effect-v1` staging protocol unconditionally, but that
protocol first shipped in **wayland-protocols 1.45** (2025-06-13) and Debian
trixie ships **1.44**.

The `Dockerfile` copies this file into
`/usr/share/wayland-protocols/staging/ext-background-effect/` inside the build
image, where Quickshell's build finds it and runs `wayland-scanner` to generate
a client header. It is a **build-time input only** — not installed into the
`.deb` and not a runtime dependency.

- Source: wayland-protocols, `staging/ext-background-effect/ext-background-effect-v1.xml`
- Upstream: https://gitlab.freedesktop.org/wayland/wayland-protocols
- License: MIT (see the copyright header inside the XML)

Once the target Debian release ships wayland-protocols >= 1.45, delete this
directory and the corresponding `COPY` line in the `Dockerfile`.
