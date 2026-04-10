#!/bin/bash
# ==============================================================================
# Debian Security Update & Hardening Script
# ==============================================================================

set -euo pipefail

# --- Colors ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# --- Logging helpers ---
info()    { echo -e "${CYAN}[INFO]${NC}  $*"; }
success() { echo -e "${GREEN}[OK]${NC}    $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*"; }

# ==============================================================================
# 1. SUDO VALIDATION
# ==============================================================================
if [[ "$EUID" -ne 0 ]]; then
    error "This script must be run with sudo or as root."
    echo    "  Usage: sudo $0"
    exit 1
fi
success "Running as root — proceeding."
echo ""

# ==============================================================================
# 2. PROHIBITED TOOLS
# Add or remove packages from this list as needed for your environment.
# ==============================================================================
PROHIBITED_TOOLS=(
    netcat
    netcat-openbsd
    netcat-traditional
    ncat
    nmap
    zenmap
    wireshark
    wireshark-qt
    tshark
    tcpdump
    hping3
    masscan
    aircrack-ng
    hydra
    john
    metasploit-framework
    sqlmap
    nikto
    ettercap-text-only
    ettercap-graphical
)

# ==============================================================================
# 3. UPDATE PACKAGE REPOSITORIES
# ==============================================================================
echo -e "${CYAN}==============================${NC}"
info "Updating package repositories..."
echo -e "${CYAN}==============================${NC}"

if apt-get update -y; then
    success "Repositories updated successfully."
else
    error "Failed to update repositories. Check your network connection."
    exit 1
fi
echo ""

# ==============================================================================
# 4. INSTALL SECURITY PATCHES ONLY
# Uses unattended-upgrades for security-only updates.
# ==============================================================================
echo -e "${CYAN}==============================${NC}"
info "Installing security patches..."
echo -e "${CYAN}==============================${NC}"

# Ensure unattended-upgrades is available
if ! dpkg -s unattended-upgrades &>/dev/null; then
    info "Installing unattended-upgrades package..."
    apt-get install -y unattended-upgrades
fi

# Run security-only upgrades
if unattended-upgrade --verbose; then
    success "Security patches applied successfully."
else
    warn "unattended-upgrade exited with warnings. Review output above."
fi
echo ""

# ==============================================================================
# 5. REMOVE PROHIBITED TOOLS
# ==============================================================================
echo -e "${CYAN}==============================${NC}"
info "Checking for prohibited tools..."
echo -e "${CYAN}==============================${NC}"

REMOVED_COUNT=0
NOT_FOUND_COUNT=0

for pkg in "${PROHIBITED_TOOLS[@]}"; do
    if dpkg -s "$pkg" &>/dev/null 2>&1; then
        warn "Found prohibited package: ${pkg} — removing..."
        if apt-get remove --purge -y "$pkg"; then
            success "Removed: ${pkg}"
            (( REMOVED_COUNT++ ))
        else
            error "Failed to remove: ${pkg}"
        fi
    else
        (( NOT_FOUND_COUNT++ ))
    fi
done

echo ""
info "Prohibited tool scan complete."
info "  Removed : ${REMOVED_COUNT} package(s)"
info "  Not present: ${NOT_FOUND_COUNT} package(s)"
echo ""

# ==============================================================================
# 6. CLEAN UP
# ==============================================================================
echo -e "${CYAN}==============================${NC}"
info "Cleaning up orphaned packages and cache..."
echo -e "${CYAN}==============================${NC}"

apt-get autoremove -y
apt-get autoclean -y
success "Cleanup complete."
echo ""

# ==============================================================================
# 7. SUMMARY
# ==============================================================================
echo -e "${GREEN}============================================================${NC}"
echo -e "${GREEN}  Security update complete — $(date '+%Y-%m-%d %H:%M:%S')${NC}"
echo -e "${GREEN}============================================================${NC}"
echo ""
info "Recommended: Review /var/log/unattended-upgrades/ for a full patch log."
echo ""