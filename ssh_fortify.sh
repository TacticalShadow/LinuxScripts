#!/bin/bash

# =============================================================================
# SSH Fortification Script for Debian-based Systems
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo bash $0"
    exit 1
fi

SSHD_CONFIG="/etc/ssh/sshd_config"
BACKUP="${SSHD_CONFIG}.bak.$(date +%Y%m%d%H%M%S)"

# --- Backup ------------------------------------------------------------------
echo "[INFO] Backing up current config to: $BACKUP"
cp "$SSHD_CONFIG" "$BACKUP"

# --- Helper: set or replace a directive --------------------------------------
set_directive() {
    local key="$1"
    local value="$2"

    if grep -qE "^\s*#?\s*${key}\s" "$SSHD_CONFIG"; then
        # Replace existing (commented or uncommented) line
        sed -i -E "s|^\s*#?\s*${key}\s.*|${key} ${value}|" "$SSHD_CONFIG"
    else
        # Append if not present at all
        echo "${key} ${value}" >> "$SSHD_CONFIG"
    fi
}

# --- Apply Hardening Settings ------------------------------------------------
echo "[INFO] Disabling root login..."
set_directive "PermitRootLogin" "no"

echo "[INFO] Forcing SSH Protocol 2..."
set_directive "Protocol" "2"

echo "[INFO] Setting MaxAuthTries to 3..."
set_directive "MaxAuthTries" "3"

# --- Validate Config & Restart -----------------------------------------------
echo "[INFO] Validating sshd configuration..."
if sshd -t; then
    echo "[INFO] Configuration is valid. Restarting SSH service..."
    systemctl restart ssh
    echo "[OK] SSH service restarted successfully."
else
    echo "[ERROR] Configuration validation failed. Restoring backup..."
    cp "$BACKUP" "$SSHD_CONFIG"
    echo "[OK] Backup restored. No changes were applied."
    exit 1
fi

echo ""
echo "=== SSH Fortification Complete ==="
echo "  PermitRootLogin : no"
echo "  Protocol        : 2"
echo "  MaxAuthTries    : 3"
echo "  Backup saved to : $BACKUP"