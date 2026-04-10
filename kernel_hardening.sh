#!/bin/bash
# =============================================================================
# Kernel Hardening Script (sysctl)
# Debian-based systems
# Disables IP forwarding and ignores ICMP redirects/broadcasts
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo $0"
    exit 1
fi

echo "[INFO] Root privileges confirmed. Proceeding..."
echo ""

# --- Variables ---------------------------------------------------------------
SYSCTL_CONF="/etc/sysctl.conf"
BACKUP_FILE="/etc/sysctl.conf.bak.$(date +%Y%m%d_%H%M%S)"

# --- Backup existing sysctl.conf ---------------------------------------------
echo "[INFO] Backing up existing $SYSCTL_CONF to $BACKUP_FILE ..."
cp "$SYSCTL_CONF" "$BACKUP_FILE"
echo "[OK]   Backup created at $BACKUP_FILE"
echo ""

# --- Apply Kernel Hardening Settings -----------------------------------------
echo "[INFO] Writing kernel hardening settings to $SYSCTL_CONF ..."

cat >> "$SYSCTL_CONF" <<EOF

# =============================================================================
# Kernel Hardening Settings — Applied by kernel_hardening.sh
# Date: $(date)
# =============================================================================

# --- IP Forwarding -----------------------------------------------------------
# Disable IPv4 packet forwarding (system should not act as a router)
net.ipv4.ip_forward = 0

# Disable IPv6 packet forwarding
net.ipv6.conf.all.forwarding = 0

# --- ICMP Redirect Acceptance ------------------------------------------------
# Do not accept ICMP redirects (prevents MITM attacks via routing table changes)
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0

# Do not accept secure ICMP redirects (redirects from gateways listed in default gateway list)
net.ipv4.conf.all.secure_redirects = 0
net.ipv4.conf.default.secure_redirects = 0

# Disable IPv6 ICMP redirect acceptance
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0

# --- ICMP Redirect Sending ---------------------------------------------------
# Do not send ICMP redirects (system is not a router)
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0

# --- ICMP Broadcast (Smurf Attack Protection) --------------------------------
# Ignore ICMP echo requests sent to broadcast/multicast addresses
net.ipv4.icmp_echo_ignore_broadcasts = 1

# Ignore bogus ICMP error responses
net.ipv4.icmp_ignore_bogus_error_responses = 1

# --- Source Routing ----------------------------------------------------------
# Disable source routing (prevents packets from specifying their own route)
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0
net.ipv6.conf.all.accept_source_route = 0
net.ipv6.conf.default.accept_source_route = 0

# =============================================================================
EOF

echo "[OK]   Settings written to $SYSCTL_CONF"
echo ""

# --- Reload sysctl to apply settings -----------------------------------------
echo "[INFO] Reloading sysctl settings..."
sysctl -p "$SYSCTL_CONF"

if [[ $? -eq 0 ]]; then
    echo ""
    echo "[OK]   All kernel hardening settings applied successfully."
else
    echo ""
    echo "[WARN] sysctl reported one or more issues. Review output above."
    echo "       To restore your backup, run: sudo cp $BACKUP_FILE $SYSCTL_CONF && sudo sysctl -p"
fi

echo ""
echo "Done."