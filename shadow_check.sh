#!/bin/bash

# =============================================================================
# Shadow File Checker
# Checks /etc/shadow for empty passwords and suspicious nologin shell usage.
# Must be run with sudo.
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo $0"
    exit 1
fi

# --- Config ------------------------------------------------------------------
SHADOW_FILE="/etc/shadow"
PASSWD_FILE="/etc/passwd"

# Users that are expected/allowed to have a nologin or false shell
ALLOWED_NOLOGIN_USERS=(
    "root" "daemon" "bin" "sys" "sync" "games" "man" "lp" "mail" "news"
    "uucp" "proxy" "www-data" "backup" "list" "irc" "gnats" "nobody"
    "systemd-network" "systemd-resolve" "messagebus" "syslog" "avahi"
    "sshd" "_apt"
)

# --- Helpers -----------------------------------------------------------------
ISSUES_FOUND=0

print_header() {
    echo ""
    echo "============================================="
    echo "  $1"
    echo "============================================="
}

flag_issue() {
    echo "  [!] $1"
    ISSUES_FOUND=$((ISSUES_FOUND + 1))
}

is_allowed_nologin() {
    local user="$1"
    for allowed in "${ALLOWED_NOLOGIN_USERS[@]}"; do
        [[ "$user" == "$allowed" ]] && return 0
    done
    return 1
}

# --- Pre-flight Checks -------------------------------------------------------
[[ ! -f "$SHADOW_FILE" ]] && echo "[ERROR] Shadow file not found at $SHADOW_FILE" && exit 1
[[ ! -f "$PASSWD_FILE" ]] && echo "[ERROR] Passwd file not found at $PASSWD_FILE" && exit 1

echo ""
echo "  Shadow File Checker"
echo "  Debian-Based System Security Audit"
echo "  $(date)"

# --- Check 1: Empty Passwords ------------------------------------------------
print_header "CHECK 1: Empty Passwords in /etc/shadow"
echo "  Scanning for accounts with no password set..."
echo ""

EMPTY_PASS_FOUND=0
while IFS=: read -r username password _rest; do
    if [[ -z "$password" ]]; then
        flag_issue "User '$username' has NO PASSWORD set — login requires no credentials!"
        EMPTY_PASS_FOUND=1
    fi
done < "$SHADOW_FILE"

[[ "$EMPTY_PASS_FOUND" -eq 0 ]] && echo "  [OK] No accounts with empty passwords found."

# --- Check 2: Suspicious Password Field Markers ------------------------------
print_header "CHECK 2: Suspicious Password Field Markers"
echo "  Checking for non-standard or unexpected password field values..."
echo ""

SUSPICIOUS_FOUND=0
while IFS=: read -r username password _rest; do
    uid=$(getent passwd "$username" | cut -d: -f3)
    case "$password" in
        "!")
            if [[ -n "$uid" ]] && [[ "$uid" -ge 1000 ]]; then
                echo "  [~] User '$username' (UID $uid) account is LOCKED ('!'). Verify this is intentional."
                ISSUES_FOUND=$((ISSUES_FOUND + 1))
                SUSPICIOUS_FOUND=1
            fi
            ;;
        "!!"| "*")
            if [[ -n "$uid" ]] && [[ "$uid" -ge 1000 ]]; then
                echo "  [~] User '$username' (UID $uid) has never had a password set ('$password'). Verify this is intentional."
                SUSPICIOUS_FOUND=1
            fi
            ;;
    esac
done < "$SHADOW_FILE"

[[ "$SUSPICIOUS_FOUND" -eq 0 ]] && echo "  [OK] No suspicious password field markers found for standard users."

# --- Check 3: Unexpected Nologin Shells on Real Users ------------------------
print_header "CHECK 3: Unexpected 'No Login' Shells"
echo "  Flagging non-system users assigned a nologin or false shell..."
echo ""

NOLOGIN_ISSUES=0
while IFS=: read -r username _pass uid _gid _gecos _home shell; do
    if [[ "$uid" -ge 1000 ]] && [[ "$username" != "nobody" ]]; then
        if [[ "$shell" == */nologin || "$shell" == */false ]]; then
            if ! is_allowed_nologin "$username"; then
                flag_issue "User '$username' (UID $uid) has shell '$shell' — cannot log in interactively."
                NOLOGIN_ISSUES=1
            fi
        fi
    fi
done < "$PASSWD_FILE"

[[ "$NOLOGIN_ISSUES" -eq 0 ]] && echo "  [OK] No unexpected nologin shells found for standard users."

# --- Check 4: System Users With Interactive Shells ---------------------------
print_header "CHECK 4: System Users With Interactive Shells"
echo "  Flagging system accounts (UID < 1000) that have an interactive shell..."
echo ""

SYSSHELL_FOUND=0
while IFS=: read -r username _pass uid _gid _gecos _home shell; do
    if [[ "$uid" -gt 0 ]] && [[ "$uid" -lt 1000 ]]; then
        if [[ "$shell" != */nologin && "$shell" != */false && "$shell" != */sync ]]; then
            flag_issue "System user '$username' (UID $uid) has interactive shell '$shell' — verify this is intended."
            SYSSHELL_FOUND=1
        fi
    fi
done < "$PASSWD_FILE"

[[ "$SYSSHELL_FOUND" -eq 0 ]] && echo "  [OK] No system users with unexpected interactive shells found."

# --- Summary -----------------------------------------------------------------
print_header "SUMMARY"
if [[ "$ISSUES_FOUND" -eq 0 ]]; then
    echo "  [PASS] No issues found. Shadow and passwd files look clean."
else
    echo "  [WARN] $ISSUES_FOUND potential issue(s) flagged above."
    echo "         Review each item and remediate where necessary."
    echo ""
    echo "  Remediation tips:"
    echo "    Empty password  -> sudo passwd <username>"
    echo "    Lock account    -> sudo usermod -L <username>"
    echo "    Fix shell       -> sudo usermod -s /usr/sbin/nologin <username>"
fi
echo ""