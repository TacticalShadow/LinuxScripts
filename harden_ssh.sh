#!/bin/bash

# ─────────────────────────────────────────────
#  SSH Hardening: Banner & Idle Timeout
#  Debian-based systems
# ─────────────────────────────────────────────

# ── Sudo validation ──────────────────────────
if [[ "$EUID" -ne 0 ]]; then
  echo "[ERROR] This script must be run with sudo or as root."
  echo "        Usage: sudo bash $(basename "$0")"
  exit 1
fi

SSHD_CONFIG="/etc/ssh/sshd_config"
BANNER_FILE="/etc/ssh/banner"

echo "[INFO] Starting SSH hardening..."

# ── Backup sshd_config ───────────────────────
BACKUP="${SSHD_CONFIG}.bak.$(date +%Y%m%d%H%M%S)"
cp "$SSHD_CONFIG" "$BACKUP"
echo "[INFO] Backup saved to: $BACKUP"

# ── Create SSH Banner ─────────────────────────
cat > "$BANNER_FILE" <<'EOF'
*******************************************************************
*  WARNING: Authorized access only.                               *
*  All activity is monitored and logged.                          *
*  Unauthorized access is prohibited and will be prosecuted.      *
*******************************************************************
EOF
echo "[INFO] SSH banner written to: $BANNER_FILE"

# ── Apply settings in sshd_config ────────────

# Helper: update or append a directive
set_sshd_option() {
  local key="$1"
  local value="$2"

  if grep -qE "^#?[[:space:]]*${key}[[:space:]]" "$SSHD_CONFIG"; then
    # Replace existing (commented or active) line
    sed -i "s|^#\?[[:space:]]*${key}[[:space:]].*|${key} ${value}|" "$SSHD_CONFIG"
  else
    # Append if not present at all
    echo "${key} ${value}" >> "$SSHD_CONFIG"
  fi
}

set_sshd_option "Banner"               "$BANNER_FILE"
set_sshd_option "ClientAliveInterval"  "300"
set_sshd_option "ClientAliveCountMax"  "0"

echo "[INFO] sshd_config updated:"
echo "         Banner               → $BANNER_FILE"
echo "         ClientAliveInterval  → 300  (seconds)"
echo "         ClientAliveCountMax  → 0    (disconnect immediately on timeout)"

# ── Validate config before restarting ────────
echo "[INFO] Validating sshd configuration..."
if ! sshd -t; then
  echo "[ERROR] sshd config validation failed. Restoring backup..."
  cp "$BACKUP" "$SSHD_CONFIG"
  echo "[INFO] Original config restored. No changes applied."
  exit 1
fi

# ── Restart SSH service ───────────────────────
echo "[INFO] Restarting SSH service..."
if systemctl restart ssh 2>/dev/null || systemctl restart sshd 2>/dev/null; then
  echo "[SUCCESS] SSH service restarted successfully."
else
  echo "[ERROR] Failed to restart SSH service. Please restart manually."
  exit 1
fi

echo "[DONE] SSH hardening complete."