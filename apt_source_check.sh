#!/bin/bash

# =============================================================================
# APT Source Integrity Check
# Verifies /etc/apt/sources.list contains only official Debian/Ubuntu mirrors
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo $0"
    exit 1
fi

echo "[ APT Source Integrity Check ]"
echo "================================"

SOURCES_FILE="/etc/apt/sources.list"
ISSUES_FOUND=0

# --- File Existence Check ----------------------------------------------------
if [[ ! -f "$SOURCES_FILE" ]]; then
    echo "[ERROR] $SOURCES_FILE not found. Cannot proceed."
    exit 1
fi

echo "[INFO]  Scanning: $SOURCES_FILE"
echo ""

# --- Define Allowed Official Mirror Patterns ---------------------------------
# Covers official Debian and Ubuntu mirror domains
ALLOWED_PATTERNS=(
    "deb\.debian\.org"
    "security\.debian\.org"
    "ftp\.[a-z]{2}\.debian\.org"
    "archive\.ubuntu\.com"
    "security\.ubuntu\.com"
    "ports\.ubuntu\.com"
    "mirrors\.ubuntu\.com"
    "us\.archive\.ubuntu\.com"
    "old-releases\.ubuntu\.com"
)

# --- Line-by-Line Scan -------------------------------------------------------
LINE_NUM=0
while IFS= read -r line; do
    LINE_NUM=$((LINE_NUM + 1))

    # Skip empty lines and comments
    [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue

    # Only process deb/deb-src lines
    if [[ "$line" =~ ^deb(-src)?[[:space:]] ]]; then
        # Extract the URL (3rd field)
        url=$(echo "$line" | awk '{print $2}')
        domain=$(echo "$url" | awk -F/ '{print $3}')

        MATCHED=0
        for pattern in "${ALLOWED_PATTERNS[@]}"; do
            if [[ "$domain" =~ $pattern ]]; then
                MATCHED=1
                break
            fi
        done

        if [[ "$MATCHED" -eq 1 ]]; then
            echo "  [OK]      Line $LINE_NUM: $domain"
        else
            echo "  [WARNING] Line $LINE_NUM: Unrecognized or third-party source detected!"
            echo "            --> $line"
            ISSUES_FOUND=$((ISSUES_FOUND + 1))
        fi
    else
        echo "  [NOTICE]  Line $LINE_NUM: Unrecognized format, skipping --> $line"
    fi

done < "$SOURCES_FILE"

# --- Also Check sources.list.d/ for Extra Repos ------------------------------
echo ""
echo "[INFO]  Checking /etc/apt/sources.list.d/ for additional entries..."
EXTRA_FILES=(/etc/apt/sources.list.d/*.list)

if [[ ! -e "${EXTRA_FILES[0]}" ]]; then
    echo "  [OK]  No additional .list files found."
else
    for f in "${EXTRA_FILES[@]}"; do
        echo "  [WARNING] Third-party source file detected: $f"
        ISSUES_FOUND=$((ISSUES_FOUND + 1))
    done
fi

# --- Summary -----------------------------------------------------------------
echo ""
echo "================================"
if [[ "$ISSUES_FOUND" -eq 0 ]]; then
    echo "[PASS] All sources appear to be official mirrors. No issues found."
    exit 0
else
    echo "[FAIL] $ISSUES_FOUND issue(s) detected. Review the warnings above."
    exit 2
fi