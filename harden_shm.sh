#!/bin/bash

# =============================================================================
# Shared Memory Hardening Script
# Mounts /run/shm with nosuid,nodev,noexec via /etc/fstab
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo $0"
    exit 1
fi

echo "[INFO] Root privileges confirmed. Proceeding..."

# --- Variables ---------------------------------------------------------------
FSTAB="/etc/fstab"
FSTAB_BACKUP="/etc/fstab.bak.$(date +%Y%m%d_%H%M%S)"
SHM_ENTRY="tmpfs /run/shm tmpfs defaults,nosuid,nodev,noexec 0 0"
SHM_PATTERN="/run/shm"

# --- Backup /etc/fstab -------------------------------------------------------
echo "[INFO] Backing up $FSTAB to $FSTAB_BACKUP..."
cp "$FSTAB" "$FSTAB_BACKUP"
if [[ $? -ne 0 ]]; then
    echo "[ERROR] Failed to back up $FSTAB. Aborting."
    exit 1
fi
echo "[INFO] Backup created at $FSTAB_BACKUP"

# --- Check for Existing Entry ------------------------------------------------
if grep -q "$SHM_PATTERN" "$FSTAB"; then
    echo "[INFO] An existing /run/shm entry was found in $FSTAB:"
    grep "$SHM_PATTERN" "$FSTAB"
    echo ""
    echo "[INFO] Updating the existing entry with hardened mount options..."
    # Replace the existing line with the hardened entry
    sed -i "\|$SHM_PATTERN|c\\$SHM_ENTRY" "$FSTAB"
    if [[ $? -ne 0 ]]; then
        echo "[ERROR] Failed to update the existing /run/shm entry. Aborting."
        exit 1
    fi
    echo "[OK] Existing entry updated."
else
    echo "[INFO] No existing /run/shm entry found. Adding hardened entry..."
    echo "" >> "$FSTAB"
    echo "# Shared memory hardening - added by harden_shm.sh on $(date)" >> "$FSTAB"
    echo "$SHM_ENTRY" >> "$FSTAB"
    if [[ $? -ne 0 ]]; then
        echo "[ERROR] Failed to write to $FSTAB. Aborting."
        exit 1
    fi
    echo "[OK] Entry added."
fi

# --- Verify the Entry --------------------------------------------------------
echo ""
echo "[INFO] Verifying entry in $FSTAB:"
grep "$SHM_PATTERN" "$FSTAB"

# --- Remount /run/shm --------------------------------------------------------
echo ""
echo "[INFO] Remounting /run/shm to apply changes immediately..."
mount -o remount,nosuid,nodev,noexec /run/shm 2>/dev/null
if [[ $? -ne 0 ]]; then
    echo "[WARN] Could not remount /run/shm live. Changes will apply on next reboot."
else
    echo "[OK] /run/shm remounted successfully with hardened options."
fi

# --- Confirm Active Mount Options --------------------------------------------
echo ""
echo "[INFO] Current mount options for /run/shm:"
mount | grep "/run/shm"

echo ""
echo "[DONE] Shared memory hardening complete."