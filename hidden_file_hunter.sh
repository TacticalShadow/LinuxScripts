#!/bin/bash

# =============================================================================
# The "Hidden File" Hunter
# Searches home directories for hidden directories containing executables.
# Must be run with sudo.
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo $0"
    exit 1
fi

# --- Config ------------------------------------------------------------------
HOME_BASE="/home"
RESULTS=()

echo "============================================="
echo "       The Hidden File Hunter"
echo "============================================="
echo "[*] Scanning home directories under: $HOME_BASE"
echo ""

# --- Hunt --------------------------------------------------------------------
while IFS= read -r -d '' exec_file; do
    # Confirm the file lives inside a hidden directory (any component starts with .)
    rel_path="${exec_file#$HOME_BASE/}"          # strip the base path
    IFS='/' read -ra parts <<< "$rel_path"

    in_hidden_dir=false
    # Check every path component except the filename itself
    for (( i=0; i<${#parts[@]}-1; i++ )); do
        if [[ "${parts[$i]}" == .* ]]; then
            in_hidden_dir=true
            break
        fi
    done

    if $in_hidden_dir; then
        RESULTS+=("$exec_file")
        owner=$(stat -c "%U" "$exec_file" 2>/dev/null || echo "unknown")
        perms=$(stat -c "%A" "$exec_file" 2>/dev/null || echo "unknown")
        echo "[FOUND] $exec_file"
        echo "        Owner: $owner  |  Permissions: $perms"
        echo ""
    fi
done < <(find "$HOME_BASE" -type f -executable -print0 2>/dev/null)

# --- Summary -----------------------------------------------------------------
echo "============================================="
if [[ ${#RESULTS[@]} -eq 0 ]]; then
    echo "[*] Scan complete. No suspicious executables found."
else
    echo "[!] Scan complete. ${#RESULTS[@]} suspicious executable(s) found."
    echo "    Review the entries above for further investigation."
fi
echo "============================================="