#!/bin/bash
# =============================================================================
# dump_crontabs.sh
# Dumps all user crontabs to a file for inspection of malicious callbacks.
# Must be run with sudo.
# =============================================================================

# --- Sudo Validation ---------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo or as root."
    echo "        Usage: sudo $0"
    exit 1
fi

# --- Config ------------------------------------------------------------------
OUTPUT_FILE="/var/log/crontab_dump_$(date +%Y%m%d_%H%M%S).txt"
DIVIDER="======================================================================"

# --- Helper ------------------------------------------------------------------
write_section() {
    echo "$DIVIDER" | tee -a "$OUTPUT_FILE"
    echo "  $1"  | tee -a "$OUTPUT_FILE"
    echo "$DIVIDER" | tee -a "$OUTPUT_FILE"
}

# --- Start -------------------------------------------------------------------
echo ""
echo "[*] Starting Crontab Dump..."
echo "[*] Output file: $OUTPUT_FILE"
echo ""

{
    echo "CRONTAB INSPECTION REPORT"
    echo "Generated: $(date)"
    echo "Hostname:  $(hostname)"
    echo "Kernel:    $(uname -r)"
    echo ""
} | tee -a "$OUTPUT_FILE"

# --- 1. Root Crontab ---------------------------------------------------------
write_section "ROOT CRONTAB (crontab -l)"
crontab -l 2>/dev/null | tee -a "$OUTPUT_FILE" || echo "(none)" | tee -a "$OUTPUT_FILE"
echo "" | tee -a "$OUTPUT_FILE"

# --- 2. All User Crontabs ----------------------------------------------------
write_section "USER CRONTABS (/var/spool/cron/crontabs)"
CRON_SPOOL="/var/spool/cron/crontabs"

if [[ -d "$CRON_SPOOL" ]]; then
    USERS=$(ls "$CRON_SPOOL" 2>/dev/null)
    if [[ -z "$USERS" ]]; then
        echo "(no user crontabs found)" | tee -a "$OUTPUT_FILE"
    else
        for USER in $USERS; do
            echo "" | tee -a "$OUTPUT_FILE"
            echo "--- User: $USER ---" | tee -a "$OUTPUT_FILE"
            crontab -u "$USER" -l 2>/dev/null | tee -a "$OUTPUT_FILE"
        done
    fi
else
    echo "(crontab spool directory not found: $CRON_SPOOL)" | tee -a "$OUTPUT_FILE"
fi
echo "" | tee -a "$OUTPUT_FILE"

# --- 3. System-wide Crontab --------------------------------------------------
write_section "SYSTEM CRONTAB (/etc/crontab)"
cat /etc/crontab 2>/dev/null | tee -a "$OUTPUT_FILE" || echo "(not found)" | tee -a "$OUTPUT_FILE"
echo "" | tee -a "$OUTPUT_FILE"

# --- 4. Cron Drop-in Directories ---------------------------------------------
write_section "CRON DROP-IN DIRECTORIES (/etc/cron.*)"
for DIR in /etc/cron.d /etc/cron.hourly /etc/cron.daily /etc/cron.weekly /etc/cron.monthly; do
    echo "" | tee -a "$OUTPUT_FILE"
    echo "--- $DIR ---" | tee -a "$OUTPUT_FILE"
    if [[ -d "$DIR" ]]; then
        FILES=$(ls "$DIR" 2>/dev/null)
        if [[ -z "$FILES" ]]; then
            echo "(empty)" | tee -a "$OUTPUT_FILE"
        else
            for FILE in "$DIR"/*; do
                echo "" | tee -a "$OUTPUT_FILE"
                echo "  >> $FILE" | tee -a "$OUTPUT_FILE"
                cat "$FILE" 2>/dev/null | tee -a "$OUTPUT_FILE"
            done
        fi
    else
        echo "(directory not found)" | tee -a "$OUTPUT_FILE"
    fi
done
echo "" | tee -a "$OUTPUT_FILE"

# --- 5. Anacron Jobs ---------------------------------------------------------
write_section "ANACRON JOBS (/etc/anacrontab)"
cat /etc/anacrontab 2>/dev/null | tee -a "$OUTPUT_FILE" || echo "(not found or anacron not installed)" | tee -a "$OUTPUT_FILE"
echo "" | tee -a "$OUTPUT_FILE"

# --- Done --------------------------------------------------------------------
echo "$DIVIDER" | tee -a "$OUTPUT_FILE"
echo "  END OF REPORT" | tee -a "$OUTPUT_FILE"
echo "$DIVIDER" | tee -a "$OUTPUT_FILE"

echo ""
echo "[✓] Dump complete. Review the output file for suspicious entries:"
echo "    $OUTPUT_FILE"
echo ""
echo "    Tips for spotting malicious callbacks:"
echo "    - Unusual URLs or IPs (curl/wget to external hosts)"
echo "    - Base64-encoded commands"
echo "    - Entries writing to /tmp or /dev/shm"
echo "    - Scripts owned by non-root running as root"
echo ""