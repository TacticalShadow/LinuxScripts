#!/bin/bash

# =============================================================================
# find_the_human.sh
# Parses /etc/passwd to identify human users (UID >= 1000) and compares them
# against an authorized users list.
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root." >&2
    echo "        Usage: sudo $0" >&2
    exit 1
fi

# --- Configuration -----------------------------------------------------------

# Define your authorized human users here (space-separated).
# Edit this list to match your environment.
AUTHORIZED_USERS=(
    "alice"
    "bob"
    "carol"
)

# Minimum UID threshold for human users (Debian default is 1000)
UID_THRESHOLD=1000

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# --- Functions ---------------------------------------------------------------

# Check if a username exists in the authorized list
is_authorized() {
    local user="$1"
    for auth_user in "${AUTHORIZED_USERS[@]}"; do
        if [[ "$user" == "$auth_user" ]]; then
            return 0 # Authorized
        fi
    done
    return 1 # Not authorized
}

# --- Main --------------------------------------------------------------------

echo "============================================="
echo "        Find-The-Human Script"
echo "============================================="
echo "UID Threshold : >= ${UID_THRESHOLD}"
echo "Authorized    : ${AUTHORIZED_USERS[*]}"
echo "Scanned File  : /etc/passwd"
echo "Timestamp     : $(date)"
echo "============================================="
echo ""

# Parse /etc/passwd — fields: username:password:UID:GID:comment:home:shell
# Filter out accounts with UID < 1000 and the 'nobody' user (UID 65534)
human_users=()
while IFS=: read -r username _ uid _ _ home shell; do
    if [[ "$uid" -ge "$UID_THRESHOLD" && "$uid" -ne 65534 ]]; then
        human_users+=("$username:$uid:$home:$shell")
    fi
done < /etc/passwd

# Report if no human users were found
if [[ ${#human_users[@]} -eq 0 ]]; then
    echo -e "${YELLOW}[INFO] No human users found with UID >= ${UID_THRESHOLD}.${NC}"
    exit 0
fi

# Compare each found user against the authorized list
echo -e "  $( printf '%-20s %-8s %-30s %-s' 'USERNAME' 'UID' 'HOME' 'STATUS' )"
echo "  $(printf '%0.s-' {1..75})"

unauthorized_count=0
authorized_count=0

for entry in "${human_users[@]}"; do
    IFS=: read -r uname uid home shell <<< "$entry"

    if is_authorized "$uname"; then
        status="${GREEN}[AUTHORIZED]${NC}"
        ((authorized_count++))
    else
        status="${RED}[UNAUTHORIZED]${NC}"
        ((unauthorized_count++))
    fi

    echo -e "  $( printf '%-20s %-8s %-30s' "$uname" "$uid" "$home" ) ${status}"
done

# --- Summary -----------------------------------------------------------------
echo ""
echo "============================================="
echo " Summary"
echo "============================================="
echo -e "  Authorized Users Found   : ${GREEN}${authorized_count}${NC}"
echo -e "  Unauthorized Users Found : ${RED}${unauthorized_count}${NC}"
echo "============================================="

if [[ "$unauthorized_count" -gt 0 ]]; then
    echo -e "\n${RED}[WARNING] Unauthorized users detected! Review the list above.${NC}\n"
    exit 2
else
    echo -e "\n${GREEN}[OK] All human users are authorized.${NC}\n"
    exit 0
fi