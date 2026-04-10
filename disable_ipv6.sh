#!/bin/bash

# ─────────────────────────────────────────────
#  IPv6 Disabler — Debian-based systems
#  Disables IPv6 via sysctl to reduce attack surface
# ─────────────────────────────────────────────

# ── Sudo validation ──────────────────────────
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo $0"
    exit 1
fi

echo "[INFO] Running as root. Proceeding..."

# ── Disable IPv6 at runtime via sysctl ───────
echo "[INFO] Disabling IPv6 via sysctl..."

sysctl -w net.ipv6.conf.all.disable_ipv6=1
sysctl -w net.ipv6.conf.default.disable_ipv6=1
sysctl -w net.ipv6.conf.lo.disable_ipv6=1

# ── Persist settings across reboots ──────────
SYSCTL_CONF="/etc/sysctl.d/99-disable-ipv6.conf"

echo "[INFO] Writing persistent config to $SYSCTL_CONF..."

cat > "$SYSCTL_CONF" <<EOF
# Disable IPv6 entirely to reduce network attack surface
net.ipv6.conf.all.disable_ipv6     = 1
net.ipv6.conf.default.disable_ipv6 = 1
net.ipv6.conf.lo.disable_ipv6      = 1
EOF

# ── Reload sysctl to confirm ──────────────────
sysctl --system > /dev/null 2>&1

# ── Verify ───────────────────────────────────
echo ""
echo "[INFO] Verification:"
echo "  all.disable_ipv6     = $(sysctl -n net.ipv6.conf.all.disable_ipv6)"
echo "  default.disable_ipv6 = $(sysctl -n net.ipv6.conf.default.disable_ipv6)"
echo "  lo.disable_ipv6      = $(sysctl -n net.ipv6.conf.lo.disable_ipv6)"
echo ""

if [[ "$(sysctl -n net.ipv6.conf.all.disable_ipv6)" -eq 1 ]]; then
    echo "[SUCCESS] IPv6 has been disabled and will persist after reboot."
else
    echo "[WARNING] IPv6 may not be fully disabled. Check sysctl settings manually."
fi