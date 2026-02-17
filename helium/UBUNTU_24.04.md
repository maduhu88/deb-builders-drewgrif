# Ubuntu 24.04+ Compatibility Guide

## Overview

Ubuntu 23.10 and later versions (including 24.04 LTS) introduced stricter AppArmor security policies that restrict unprivileged user namespaces. This affects Chromium-based browsers like Helium, which require user namespaces for their security sandbox.

**Related Issue:** [#59](https://github.com/imputnet/helium-linux/issues/59)

## Error Message

If you encounter this error when launching Helium:

```
No usable sandbox! If you are running on Ubuntu 23.10+ or another Linux
distro that has disabled unprivileged user namespaces with AppArmor...
Trace/breakpoint trap (core dumped)
```

Follow the solutions below based on your installation method.

---

## Solution 1: Install via .deb Package (Recommended)

The `.deb` package automatically handles the AppArmor configuration for you.

### Installation

```bash
# Download the latest .deb package from releases
wget https://github.com/imputnet/helium-linux/releases/download/VERSION/helium-browser_VERSION-1_amd64.deb

# Install with apt (recommended - handles dependencies)
sudo apt install ./helium-browser_VERSION-1_amd64.deb

# Or install with dpkg
sudo dpkg -i helium-browser_VERSION-1_amd64.deb
sudo apt-get install -f  # Fix any missing dependencies
```

### What it does

The `.deb` package:
1. Installs an AppArmor profile to `/etc/apparmor.d/helium-browser`
2. Automatically loads the profile during installation
3. Removes the profile when you uninstall the package

After installation, Helium should launch without sandbox errors.

### Verification

Check if the AppArmor profile is loaded:

```bash
sudo aa-status | grep helium
```

You should see: `helium-browser`

---

## Solution 2: AppImage with AppArmor Profile

If you prefer using the AppImage, you need to create an AppArmor profile manually.

### Automatic Setup

The AppImage (version 0.6.4.1 and later) will detect Ubuntu 24.04+ and display instructions if the AppArmor profile is missing.

### Manual AppArmor Profile Creation

Replace `/path/to/Helium.AppImage` with the actual path to your downloaded AppImage:

```bash
sudo tee /etc/apparmor.d/helium-appimage >/dev/null <<PROFILE
abi <abi/4.0>,
include <tunables/global>
profile helium-appimage /path/to/Helium.AppImage flags=(unconfined) {
  userns,
  include if exists <local/helium-appimage>
}
PROFILE

sudo apparmor_parser -r /etc/apparmor.d/helium-appimage
```

**Important:** If you move the AppImage to a different location, you must update the profile with the new path and reload it.

---

## Solution 3: Alternative Workarounds

### Option A: Use Chrome's Sandbox (if Chrome is installed)

```bash
export CHROME_DEVEL_SANDBOX=/opt/google/chrome/chrome-sandbox
./Helium.AppImage
```

Add this to your `~/.bashrc` for persistence:

```bash
echo 'export CHROME_DEVEL_SANDBOX=/opt/google/chrome/chrome-sandbox' >> ~/.bashrc
```

### Option B: Disable AppArmor Restrictions System-Wide (Not Recommended)

⚠️ **Warning:** This reduces system security and affects all applications.

```bash
# Temporary (until reboot)
sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0

# Permanent
echo 'kernel.apparmor_restrict_unprivileged_userns=0' | \
    sudo tee /etc/sysctl.d/20-apparmor-donotrestrict.conf
sudo sysctl --system
```

### Option C: Run with --no-sandbox (Last Resort)

⚠️ **Warning:** This disables Chromium's security sandbox. Only use for testing.

```bash
./Helium.AppImage --no-sandbox
```

For the `.deb` package:

```bash
/opt/helium/chrome --no-sandbox
```

---

## Troubleshooting

### AppArmor profile not loading

1. Check if AppArmor is running:
   ```bash
   sudo systemctl status apparmor
   ```

2. Check for syntax errors in the profile:
   ```bash
   sudo apparmor_parser -Q /etc/apparmor.d/helium-browser
   ```

3. View AppArmor logs:
   ```bash
   sudo journalctl -u apparmor | tail -20
   ```

### apparmor_parser command not found

Install apparmor-utils:

```bash
sudo apt install apparmor-utils
```

### Still getting sandbox errors after installing .deb

1. Verify the profile is loaded:
   ```bash
   sudo aa-status | grep helium
   ```

2. Try reloading manually:
   ```bash
   sudo apparmor_parser -r /etc/apparmor.d/helium-browser
   ```

3. Check if the restriction is enabled:
   ```bash
   cat /proc/sys/kernel/apparmor_restrict_unprivileged_userns
   ```
   If it shows `1`, the restriction is active and you need the AppArmor profile.

---

## Background

### Why did Ubuntu make this change?

Ubuntu 23.10+ enabled `kernel.apparmor_restrict_unprivileged_userns=1` by default to improve security by restricting which applications can create user namespaces. User namespaces can be exploited for privilege escalation, so requiring explicit AppArmor permission reduces the attack surface.

### Why does Helium need user namespaces?

Chromium-based browsers use user namespaces as part of their multi-layer security sandbox. The sandbox isolates web content from the rest of your system, protecting against malicious websites and compromised renderer processes.

### Is the AppArmor profile secure?

Yes. The AppArmor profile specifically grants Helium permission to use user namespaces while keeping the restriction in place for other applications. This is the recommended approach by Ubuntu and maintains system security.

---

## Additional Resources

- [Ubuntu Blog: Restricted unprivileged user namespaces](https://ubuntu.com/blog/ubuntu-23-10-restricted-unprivileged-user-namespaces)
- [GitHub Issue #59](https://github.com/imputnet/helium-linux/issues/59)
- [Chromium Sandbox Documentation](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/linux/sandboxing.md)

---

## Contributing

If you encounter issues not covered in this guide, please report them at:
https://github.com/imputnet/helium-linux/issues
