#!/bin/bash

# =============================================================================
# PAM Password Hardening Script (Debian-based systems)
# Updates /etc/pam.d/common-password to enforce high complexity via pwquality
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo $0"
    exit 1
fi

echo "[INFO] Running as root. Proceeding..."

# --- Variables ---------------------------------------------------------------
PAM_FILE="/etc/pam.d/common-password"
BACKUP_FILE="${PAM_FILE}.bak.$(date +%Y%m%d%H%M%S)"
PWQUALITY_LINE="password requisite pam_pwquality.so retry=3 minlen=14 dcredit=-1 ucredit=-1 ocredit=-1 lcredit=-1 difok=3 reject_username enforce_for_root"

# --- Install libpam-pwquality if not present ---------------------------------
if ! dpkg -l | grep -q libpam-pwquality; then
    echo "[INFO] libpam-pwquality not found. Installing..."
    apt-get update -qq && apt-get install -y libpam-pwquality
    if [[ $? -ne 0 ]]; then
        echo "[ERROR] Failed to install libpam-pwquality. Aborting."
        exit 2
    fi
    echo "[INFO] libpam-pwquality installed successfully."
else
    echo "[INFO] libpam-pwquality is already installed."
fi

# --- Backup existing PAM file ------------------------------------------------
echo "[INFO] Backing up ${PAM_FILE} to ${BACKUP_FILE}..."
cp "$PAM_FILE" "$BACKUP_FILE"
if [[ $? -ne 0 ]]; then
    echo "[ERROR] Failed to create backup. Aborting."
    exit 3
fi
echo "[INFO] Backup created at ${BACKUP_FILE}."

# --- Apply pwquality configuration -------------------------------------------

# Remove any existing pam_pwquality.so or pam_cracklib.so lines to avoid duplication
sed -i '/pam_pwquality\.so/d' "$PAM_FILE"
sed -i '/pam_cracklib\.so/d' "$PAM_FILE"

# Insert the pwquality line before the first 'password' line in the file
if grep -q "^password" "$PAM_FILE"; then
    sed -i "0,/^password/s|^password|${PWQUALITY_LINE}\n&|" "$PAM_FILE"
else
    # Fallback: append to end of file if no password line found
    echo "$PWQUALITY_LINE" >> "$PAM_FILE"
fi

echo "[INFO] pwquality rule applied to ${PAM_FILE}."

# --- Verify the change -------------------------------------------------------
echo ""
echo "[INFO] Current password rules in ${PAM_FILE}:"
echo "------------------------------------------------------------------------"
grep "^password" "$PAM_FILE"
echo "------------------------------------------------------------------------"

echo ""
echo "[SUCCESS] PAM password hardening complete."
echo "          Policy enforced:"
echo "            - Minimum length : 14 characters"
echo "            - Require digit   : yes (-1 = at least 1)"
echo "            - Require upper   : yes"
echo "            - Require lower   : yes"
echo "            - Require special : yes"
echo "            - Differ from old : 3 characters minimum"
echo "            - Reject username : yes"
echo "            - Enforce for root: yes"
echo "            - Retries allowed : 3"

exit 0