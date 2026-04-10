#!/bin/bash

# =============================================================================
# UFW Aggressive Firewall Rules
# Clears all rules and allows only ports 80, 443, 22 from specific subnets
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo $0"
    exit 1
fi

# --- Configuration -----------------------------------------------------------
# Define the allowed subnets (edit these to match your environment)
ALLOWED_SUBNETS=(
    "192.168.1.0/24"
    "10.0.0.0/8"
)

# Ports to allow from the subnets above
ALLOWED_PORTS=(22 80 443)

# --- Reset UFW ---------------------------------------------------------------
echo "[*] Disabling UFW and resetting all rules..."
ufw --force disable
ufw --force reset

# --- Default Policies --------------------------------------------------------
echo "[*] Setting default policies: deny all incoming, deny all outgoing..."
ufw default deny incoming
ufw default deny outgoing
ufw default deny forward

# --- Allow Loopback ----------------------------------------------------------
echo "[*] Allowing loopback interface..."
ufw allow in on lo
ufw allow out on lo

# --- Allow DNS (outgoing) ----------------------------------------------------
# Required for the system to resolve hostnames
echo "[*] Allowing outgoing DNS (port 53)..."
ufw allow out 53/udp
ufw allow out 53/tcp

# --- Apply Subnet + Port Rules -----------------------------------------------
echo "[*] Applying subnet-restricted port rules..."

for SUBNET in "${ALLOWED_SUBNETS[@]}"; do
    for PORT in "${ALLOWED_PORTS[@]}"; do
        echo "    [+] Allowing port $PORT from $SUBNET"
        ufw allow from "$SUBNET" to any port "$PORT" proto tcp
    done
done

# --- Enable UFW --------------------------------------------------------------
echo "[*] Enabling UFW..."
ufw --force enable

# --- Summary -----------------------------------------------------------------
echo ""
echo "============================================="
echo " UFW Aggressive Rules Applied Successfully"
echo "============================================="
echo " Default Policy : DENY all (in/out/forward)"
echo " Allowed Subnets: ${ALLOWED_SUBNETS[*]}"
echo " Allowed Ports  : ${ALLOWED_PORTS[*]}"
echo "============================================="
echo ""
ufw status verbose