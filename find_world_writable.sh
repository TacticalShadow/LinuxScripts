#!/bin/bash

# ==============================================================================
# World-Writable File Finder
# Searches the entire filesystem for world-writable files (chmod 777)
# and logs them for remediation.
# ==============================================================================

# --- Configuration ------------------------------------------------------------
LOG_DIR="/var/log/security"
LOG_FILE="$LOG_DIR/world_writable_$(date +%Y%m%d_%H%M%S).log"
EXCLUDE_PATHS=("/proc" "/sys" "/dev" "/run")

# --- Colors -------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# --- Sudo Validation ----------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo -e "${RED}[ERROR]${NC} This script must be run with sudo or as root."
    echo "        Usage: sudo $0"
    exit 1
fi

echo -e "${GREEN}[OK]${NC} Running as root. Proceeding..."

# --- Setup Log Directory ------------------------------------------------------
if [[ ! -d "$LOG_DIR" ]]; then
    mkdir -p "$LOG_DIR"
    echo -e "${GREEN}[OK]${NC} Created log directory: $LOG_DIR"
fi

# --- Build Exclusion Arguments ------------------------------------------------
EXCLUDE_ARGS=()
for path in "${EXCLUDE_PATHS[@]}"; do
    EXCLUDE_ARGS+=(-path "$path" -prune -o)
done

# --- Run Search ---------------------------------------------------------------
echo ""
echo -e "${YELLOW}[INFO]${NC} Starting world-writable file scan on: $(hostname)"
echo -e "${YELLOW}[INFO]${NC} Timestamp: $(date)"
echo -e "${YELLOW}[INFO]${NC} Excluding paths: ${EXCLUDE_PATHS[*]}"
echo -e "${YELLOW}[INFO]${NC} Logging results to: $LOG_FILE"
echo ""

# Write log header
{
    echo "============================================================"
    echo " World-Writable File Scan Report"
    echo "============================================================"
    echo " Host      : $(hostname)"
    echo " Date/Time : $(date)"
    echo " Run By    : $(logname 2>/dev/null || echo 'unknown')"
    echo " Excluded  : ${EXCLUDE_PATHS[*]}"
    echo "============================================================"
    echo ""
} > "$LOG_FILE"

# Execute find and capture results
RESULTS=$(find / \
    "${EXCLUDE_ARGS[@]}" \
    -perm -0002 \
    -type f \
    -print 2>/dev/null)

# --- Process Results ----------------------------------------------------------
if [[ -z "$RESULTS" ]]; then
    echo -e "${GREEN}[CLEAN]${NC} No world-writable files found."
    echo "No world-writable files found." >> "$LOG_FILE"
else
    COUNT=$(echo "$RESULTS" | wc -l)
    echo -e "${RED}[WARNING]${NC} Found ${COUNT} world-writable file(s). Review the log for details."
    echo ""

    # Log each result with its permissions
    echo "World-Writable Files Found ($COUNT total):" >> "$LOG_FILE"
    echo "------------------------------------------------------------" >> "$LOG_FILE"
    while IFS= read -r file; do
        PERMS=$(stat -c "%a %U %G %n" "$file" 2>/dev/null)
        echo "  $PERMS" >> "$LOG_FILE"
        echo -e "  ${RED}$PERMS${NC}"
    done <<< "$RESULTS"
fi

# --- Log Footer ---------------------------------------------------------------
{
    echo ""
    echo "------------------------------------------------------------"
    echo " Scan Complete: $(date)"
    echo "============================================================"
} >> "$LOG_FILE"

echo ""
echo -e "${GREEN}[DONE]${NC} Scan complete. Full report saved to: ${YELLOW}$LOG_FILE${NC}"
echo ""