#!/bin/bash

# =============================================================================
# Binary Integrity Check via debsums
# Detects modified system binaries that may indicate rootkit tampering.
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo $0"
    exit 1
fi

echo "============================================="
echo "  Binary Integrity Check (debsums)"
echo "============================================="
echo ""

# --- Install debsums if not present ------------------------------------------
if ! command -v debsums &>/dev/null; then
    echo "[*] debsums not found. Installing..."
    apt-get install -y debsums
    if [[ $? -ne 0 ]]; then
        echo "[ERROR] Failed to install debsums. Aborting."
        exit 2
    fi
    echo "[OK] debsums installed successfully."
    echo ""
else
    echo "[OK] debsums is already installed."
    echo ""
fi

# --- Run Binary Integrity Check ----------------------------------------------
echo "[*] Running debsums integrity check on system binaries..."
echo "    (Only failures will be reported)"
echo "---------------------------------------------"

RESULTS=$(debsums -s 2>&1)
EXIT_CODE=$?

# --- Report Results ----------------------------------------------------------
if [[ -z "$RESULTS" && $EXIT_CODE -eq 0 ]]; then
    echo "[OK] No modified or missing system binaries detected."
else
    echo "[WARNING] The following issues were detected:"
    echo ""
    echo "$RESULTS"
    echo ""
    echo "[!] Investigate these files — modifications may indicate rootkit"
    echo "    tampering or unauthorized changes to system binaries."
fi

echo ""
echo "============================================="
echo "  Check Complete"
echo "============================================="

exit $EXIT_CODE