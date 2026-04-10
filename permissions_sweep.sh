#!/bin/bash

# =============================================================================
# Permissions Sweep: SUID/SGID Bit Removal on Non-Essential Binaries
# =============================================================================

# --- Sudo Validation ----------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo $0"
    exit 1
fi

# --- Essential Binaries Whitelist ---------------------------------------------
# These binaries legitimately require SUID/SGID to function correctly.
WHITELIST=(
    "/usr/bin/sudo"
    "/usr/bin/su"
    "/usr/bin/passwd"
    "/usr/bin/newgrp"
    "/usr/bin/gpasswd"
    "/usr/bin/chsh"
    "/usr/bin/chfn"
    "/usr/bin/pkexec"
    "/usr/bin/ssh-agent"
    "/usr/lib/openssh/ssh-keysign"
    "/usr/lib/dbus-1.0/dbus-daemon-launch-helper"
    "/usr/sbin/unix_chkpwd"
    "/bin/su"
    "/bin/mount"
    "/bin/umount"
    "/bin/ping"
)

# --- Helper: Check if a path is whitelisted -----------------------------------
is_whitelisted() {
    local target="$1"
    for entry in "${WHITELIST[@]}"; do
        if [[ "$entry" == "$target" ]]; then
            return 0
        fi
    done
    return 1
}

# --- Sweep --------------------------------------------------------------------
echo "============================================="
echo "  Permissions Sweep: SUID/SGID Bit Removal"
echo "============================================="
echo ""
echo "[*] Scanning filesystem for SUID/SGID binaries..."
echo ""

REMOVED=0
SKIPPED=0
ERRORS=0

# Find all files with SUID (4000) or SGID (2000) bits set
while IFS= read -r filepath; do

    if is_whitelisted "$filepath"; then
        echo "[SKIP]    $filepath  (whitelisted)"
        ((SKIPPED++))
    else
        echo "[REMOVING] $filepath"
        if chmod ug-s "$filepath" 2>/dev/null; then
            echo "           -> SUID/SGID bits removed successfully."
            ((REMOVED++))
        else
            echo "           -> [ERROR] Failed to modify $filepath"
            ((ERRORS++))
        fi
    fi

done < <(find / -xdev \( -perm -4000 -o -perm -2000 \) -type f 2>/dev/null)

# --- Summary ------------------------------------------------------------------
echo ""
echo "============================================="
echo "  Sweep Complete"
echo "============================================="
echo "  Whitelisted (skipped) : $SKIPPED"
echo "  Bits removed          : $REMOVED"
echo "  Errors                : $ERRORS"
echo "============================================="