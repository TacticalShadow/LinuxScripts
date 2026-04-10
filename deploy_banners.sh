#!/bin/bash
# =============================================================================
# deploy_banners.sh - Login Banner Deployment Script
# Deploys compliant "Authorized Access Only" banners to /etc/issue & /etc/motd
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo bash $0"
    exit 1
fi

echo "[INFO] Root privileges confirmed. Proceeding..."

# --- Banner Content ----------------------------------------------------------
ISSUE_BANNER='*******************************************************************************
*                         AUTHORIZED ACCESS ONLY                              *
*                                                                             *
*  This system is the property of [YOUR ORGANIZATION]. It is for authorized  *
*  use only. By using this system, all users acknowledge notice of, and       *
*  agree to comply with, the Acceptable Use Policy.                           *
*                                                                             *
*  Unauthorized or improper use of this system may result in administrative   *
*  disciplinary action, civil charges/criminal penalties, and/or other        *
*  sanctions as set forth in the Acceptable Use Policy.                       *
*                                                                             *
*  All activities on this system may be monitored, recorded, and subject      *
*  to audit. There is no expectation of privacy on this system.               *
*******************************************************************************

'

MOTD_BANNER='*******************************************************************************
*                         AUTHORIZED ACCESS ONLY                              *
*                                                                             *
*  WARNING: This system is restricted to authorized users only. Individuals   *
*  accessing this system without authorization, or in excess of their         *
*  authority, are subject to having all their activities monitored and         *
*  recorded by system personnel.                                              *
*                                                                             *
*  Evidence of unauthorized use collected during monitoring may be used for   *
*  administrative, criminal, or other adverse action. Use of this system      *
*  constitutes consent to monitoring for these purposes.                      *
*******************************************************************************

'

# --- Backup Existing Files ---------------------------------------------------
BACKUP_DIR="/etc/banner_backup_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$BACKUP_DIR"

for FILE in /etc/issue /etc/motd; do
    if [[ -f "$FILE" ]]; then
        cp "$FILE" "$BACKUP_DIR/$(basename "$FILE").bak"
        echo "[INFO] Backed up $FILE -> $BACKUP_DIR/$(basename "$FILE").bak"
    fi
done

# --- Deploy Banners ----------------------------------------------------------
echo "[INFO] Writing /etc/issue banner..."
printf '%s' "$ISSUE_BANNER" > /etc/issue
chmod 644 /etc/issue

echo "[INFO] Writing /etc/motd banner..."
printf '%s' "$MOTD_BANNER" > /etc/motd
chmod 644 /etc/motd

# --- Verify Deployment -------------------------------------------------------
echo ""
echo "[INFO] Verifying deployed banners..."
echo ""

for FILE in /etc/issue /etc/motd; do
    if [[ -s "$FILE" ]]; then
        echo "[OK] $FILE deployed successfully."
    else
        echo "[WARN] $FILE appears to be empty. Please verify manually."
    fi
done

echo ""
echo "[DONE] Banner deployment complete."
echo "       Backups stored in: $BACKUP_DIR"
echo "       Remember to replace '[YOUR ORGANIZATION]' in the banners if needed."