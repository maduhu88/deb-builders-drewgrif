#!/bin/bash
#
# enable-cosmic-greeter.sh — manually switch the active system login manager
# to (or away from) cosmic-greeter on Debian 13.
#
# NOTE: the cosmic-greeter package ALREADY registers as the system display
# manager via debconf on install (the standard Debian way: auto-selected if no
# other DM is registered, prompts if one is). This script is the imperative
# override for after the fact — forcing the switch, or reverting without
# uninstalling. It is also the way to take over from a login manager that does
# NOT register with debconf (autologin, startx, ly, or a hand-enabled SDDM),
# which the debconf prompt cannot see.
#
# Usage:
#   sudo ./enable-cosmic-greeter.sh enable     # switch login manager to cosmic-greeter
#   sudo ./enable-cosmic-greeter.sh disable    # revert to the previous login manager
#   sudo ./enable-cosmic-greeter.sh status     # show current state
#
set -euo pipefail

GREETER_UNIT="/usr/lib/systemd/system/cosmic-greeter.service"
DAEMON_UNIT="cosmic-greeter-daemon.service"
DM_LINK="/etc/systemd/system/display-manager.service"
DM_DEFAULT="/etc/X11/default-display-manager"
GREETER_BIN="/usr/bin/cosmic-greeter"
GREETD_TOML="/etc/greetd/cosmic-greeter.toml"
STATE="/var/lib/cosmic-greeter/previous-display-manager"

err()  { printf '\033[31mError:\033[0m %s\n' "$*" >&2; }
info() { printf '\033[36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[33mWarning:\033[0m %s\n' "$*"; }

need_root() {
    if [ "$(id -u)" -ne 0 ]; then
        err "must be run as root (use sudo)."
        exit 1
    fi
}

current_dm() {
    # Print the unit the display-manager symlink currently resolves to, if any.
    if [ -L "$DM_LINK" ]; then
        basename "$(readlink -f "$DM_LINK")"
    fi
}

cmd_status() {
    local dm
    dm="$(current_dm || true)"
    info "Login-manager status"
    echo "  display-manager.service -> ${dm:-<none set>}"
    if systemctl is-enabled "$DAEMON_UNIT" >/dev/null 2>&1; then
        echo "  cosmic-greeter-daemon   : enabled"
    else
        echo "  cosmic-greeter-daemon   : disabled"
    fi
    [ -f "$GREETER_UNIT" ] && echo "  greeter unit            : present" || echo "  greeter unit            : MISSING (cosmic-greeter not installed?)"
    command -v greetd >/dev/null 2>&1 && echo "  greetd                  : installed" || echo "  greetd                  : MISSING (install the greetd package)"
    [ -f "$GREETD_TOML" ] && echo "  greetd config           : $GREETD_TOML" || echo "  greetd config           : MISSING"
    [ -f "$STATE" ] && echo "  saved previous DM       : $(cat "$STATE")"
}

preflight() {
    [ -f "$GREETER_UNIT" ] || { err "$GREETER_UNIT not found. Install the cosmic-greeter package first."; exit 1; }
    command -v greetd >/dev/null 2>&1 || { err "greetd is not installed (cosmic-greeter depends on it: apt install greetd)."; exit 1; }
    [ -f "$GREETD_TOML" ] || { err "$GREETD_TOML missing — the cosmic-greeter package is incomplete."; exit 1; }
}

cmd_enable() {
    need_root
    preflight

    local existing
    existing="$(current_dm || true)"
    if [ "$existing" = "cosmic-greeter.service" ]; then
        info "cosmic-greeter is already the active login manager. Nothing to do."
        exit 0
    fi

    echo
    info "This will make COSMIC the system login manager:"
    echo "    display-manager.service -> cosmic-greeter.service"
    [ -n "$existing" ] && echo "    replacing current login manager: $existing"
    echo "    (reversible with: sudo $0 disable)"
    echo
    read -r -p "Proceed? [y/N] " ans
    case "${ans:-N}" in
        y|Y|yes|YES) ;;
        *) info "Aborted."; exit 0 ;;
    esac

    # Remember what we're replacing so disable can restore it.
    mkdir -p "$(dirname "$STATE")"
    if [ -n "$existing" ]; then
        printf '%s\n' "$existing" > "$STATE"
        # Best effort: drop the old DM's own enablement so it can't reclaim the slot.
        systemctl disable "$existing" >/dev/null 2>&1 || true
    else
        : > "$STATE"
    fi

    systemctl daemon-reload
    info "Enabling the greeter daemon..."
    systemctl enable "$DAEMON_UNIT"

    info "Pointing display-manager.service at cosmic-greeter..."
    ln -sf "$GREETER_UNIT" "$DM_LINK"

    mkdir -p "$(dirname "$DM_DEFAULT")"
    printf '%s\n' "$GREETER_BIN" > "$DM_DEFAULT"

    info "Ensuring the graphical target is the default boot target..."
    systemctl set-default graphical.target >/dev/null

    echo
    info "Done. Reboot to use the COSMIC login screen:"
    echo "    sudo reboot"
    warn "Switching the live session now (systemctl isolate graphical.target) would"
    warn "kill your current desktop — reboot is the safe path."
}

cmd_disable() {
    need_root

    local active
    active="$(current_dm || true)"
    if [ "$active" = "cosmic-greeter.service" ]; then
        rm -f "$DM_LINK"
    fi
    systemctl disable "$DAEMON_UNIT" >/dev/null 2>&1 || true

    if [ -s "$STATE" ]; then
        local prev unit
        prev="$(cat "$STATE")"
        unit="/lib/systemd/system/$prev"
        [ -f "$unit" ] || unit="/usr/lib/systemd/system/$prev"
        if [ -f "$unit" ]; then
            info "Restoring previous login manager: $prev"
            ln -sf "$unit" "$DM_LINK"
            systemctl enable "$prev" >/dev/null 2>&1 || true
            # Point default-display-manager back at the restored DM's binary if we can guess it.
        else
            warn "Previous login manager '$prev' unit not found; pick one with:"
            warn "    sudo dpkg-reconfigure <your-display-manager>"
            rm -f "$DM_DEFAULT"
        fi
        rm -f "$STATE"
    else
        warn "No saved previous login manager. If you have another DM installed,"
        warn "re-enable it with: sudo dpkg-reconfigure <your-display-manager>"
        rm -f "$DM_DEFAULT" 2>/dev/null || true
    fi

    echo
    info "Done. Reboot to apply:"
    echo "    sudo reboot"
}

case "${1:-}" in
    enable)  cmd_enable ;;
    disable) cmd_disable ;;
    status)  cmd_status ;;
    *)
        echo "Usage: sudo $0 {enable|disable|status}"
        exit 2
        ;;
esac
