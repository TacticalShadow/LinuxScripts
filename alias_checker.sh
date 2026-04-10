#!/bin/bash

# =============================================================================
# Alias Checker - Scans .bashrc and .profile for malicious aliases
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo privileges."
    echo "        Usage: sudo bash alias_checker.sh"
    exit 1
fi

# --- Configuration -----------------------------------------------------------
TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null)}"
TARGET_HOME=$(eval echo "~$TARGET_USER")
FILES_TO_SCAN=(
    "$TARGET_HOME/.bashrc"
    "$TARGET_HOME/.profile"
)

# Patterns considered malicious or highly suspicious
MALICIOUS_PATTERNS=(
    "rm\s+-rf\s+/"           # Recursive force delete from root
    "rm\s+-rf\s+\*"          # Recursive force delete wildcard
    "mkfs\."                  # Format a filesystem
    "dd\s+if=.*of=/dev/"     # Overwrite disk with dd
    ">.*\/dev\/(s|h|v|xv)d"  # Redirect data directly to a disk device
    "chmod\s+-R\s+777\s+/"   # World-writable permissions from root
    "wget.*|\s*sh"            # Download and pipe to shell
    "curl.*|\s*sh"            # Download and pipe to shell
    "curl.*|\s*bash"          # Download and pipe to bash
    "wget.*|\s*bash"          # Download and pipe to bash
    "base64\s+--decode.*|\s*(sh|bash)" # Decode and execute
    "\/dev\/tcp\/"            # Reverse shell via /dev/tcp
    "nc\s+-e\s+.*sh"         # Netcat reverse shell
    "ncat\s+-e\s+.*sh"       # Ncat reverse shell
    "python.*-c.*import.*os"  # Python os command execution
    "perl\s+-e.*exec"        # Perl command execution
    "eval\s+\$\("            # Eval with command substitution
    ":(){.*:&};:"             # Fork bomb
)

# --- Counters ----------------------------------------------------------------
total_issues=0
total_scanned=0

# --- Helper Functions --------------------------------------------------------
print_header() {
    echo ""
    echo "=============================================="
    echo "        Alias Checker - Security Scan"
    echo "=============================================="
    echo "  Running as : $(whoami)"
    echo "  Target user: $TARGET_USER"
    echo "  Scan time  : $(date '+%Y-%m-%d %H:%M:%S')"
    echo "=============================================="
    echo ""
}

print_file_header() {
    echo "----------------------------------------------"
    echo "  Scanning: $1"
    echo "----------------------------------------------"
}

flag_issue() {
    local line_num="$1"
    local line_content="$2"
    local pattern="$3"
    echo "  [!] SUSPICIOUS ALIAS FOUND"
    echo "      Line    : $line_num"
    echo "      Content : $line_content"
    echo "      Matched : $pattern"
    echo ""
    ((total_issues++))
}

# --- Main Scan Logic ---------------------------------------------------------
scan_file() {
    local filepath="$1"

    print_file_header "$filepath"

    if [[ ! -f "$filepath" ]]; then
        echo "  [SKIP] File not found: $filepath"
        echo ""
        return
    fi

    local file_issues=0
    local line_num=0

    while IFS= read -r line; do
        ((line_num++))

        # Only inspect lines that define an alias
        if [[ "$line" =~ ^[[:space:]]*alias[[:space:]] ]]; then
            ((total_scanned++))
            for pattern in "${MALICIOUS_PATTERNS[@]}"; do
                if echo "$line" | grep -Piq "$pattern"; then
                    flag_issue "$line_num" "$line" "$pattern"
                    ((file_issues++))
                    break  # One report per alias line is enough
                fi
            done
        fi

    done < "$filepath"

    if [[ "$file_issues" -eq 0 ]]; then
        echo "  [OK] No suspicious aliases detected."
        echo ""
    fi
}

# --- Run ---------------------------------------------------------------------
print_header

for file in "${FILES_TO_SCAN[@]}"; do
    scan_file "$file"
done

# --- Summary -----------------------------------------------------------------
echo "=============================================="
echo "  Scan Complete"
echo "  Aliases scanned : $total_scanned"
echo "  Issues found    : $total_issues"
echo "=============================================="

if [[ "$total_issues" -gt 0 ]]; then
    echo ""
    echo "  [WARNING] Suspicious aliases were detected."
    echo "  Review the flagged lines and remove or correct them."
    echo ""
    exit 2
else
    echo ""
    echo "  [CLEAN] No malicious aliases found."
    echo ""
    exit 0
fi