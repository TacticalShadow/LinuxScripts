#!/bin/bash

# ─────────────────────────────────────────────
#  Listening Port Mapper
#  Requires: sudo, python3, ss (iproute2)
# ─────────────────────────────────────────────

# ── Sudo Validation ───────────────────────────
if [[ "$EUID" -ne 0 ]]; then
    echo "[ERROR] This script must be run with sudo."
    echo "        Usage: sudo $0"
    exit 1
fi

# ── Dependency Check & Auto-Install ──────────
# Maps each required command to its apt package
declare -A DEP_MAP=(
    [python3]="python3"
    [ss]="iproute2"
)

MISSING=()
for cmd in "${!DEP_MAP[@]}"; do
    if ! command -v "$cmd" &>/dev/null; then
        MISSING+=("$cmd")
    fi
done

if [[ ${#MISSING[@]} -gt 0 ]]; then
    echo "[INFO] Missing dependencies detected: ${MISSING[*]}"
    echo "[INFO] Attempting to install via apt..."
    apt-get update -qq

    for cmd in "${MISSING[@]}"; do
        pkg="${DEP_MAP[$cmd]}"
        echo "[INFO] Installing: $pkg"
        if apt-get install -y -qq "$pkg" &>/dev/null; then
            echo "[OK]   $pkg installed successfully."
        else
            echo "[ERROR] Failed to install $pkg. Please install it manually:"
            echo "        sudo apt install $pkg"
            exit 1
        fi
    done
    echo ""
fi

# ── Run the Port Mapper ───────────────────────
python3 - <<'EOF'
import subprocess
import pwd
import sys
import re

RED    = "\033[1;31m"
YELLOW = "\033[1;33m"
GREEN  = "\033[1;32m"
CYAN   = "\033[1;36m"
RESET  = "\033[0m"
BOLD   = "\033[1m"

def get_uid_username(uid):
    try:
        return pwd.getpwuid(int(uid)).pw_name
    except (KeyError, ValueError):
        return f"uid:{uid}"

def parse_ss_output():
    result = subprocess.run(
        ["ss", "-tulnpH"],
        capture_output=True, text=True
    )
    entries = []
    for line in result.stdout.splitlines():
        parts = line.split()
        if len(parts) < 5:
            continue

        protocol    = parts[0]                  # tcp / udp
        local_addr  = parts[4]                  # address:port
        process_raw = parts[-1] if "pid=" in parts[-1] else ""

        # Extract PID
        pid_match = re.search(r'pid=(\d+)', process_raw)
        pid = pid_match.group(1) if pid_match else None

        # Extract process name
        name_match = re.search(r'"([^"]+)"', process_raw)
        proc_name = name_match.group(1) if name_match else "unknown"

        # Resolve port
        port_match = re.search(r':(\d+)$', local_addr)
        port = port_match.group(1) if port_match else "?"
        addr = local_addr[:local_addr.rfind(":")] if port_match else local_addr

        # Resolve user from /proc/<pid>/status
        username = "unknown"
        if pid:
            try:
                with open(f"/proc/{pid}/status") as f:
                    for status_line in f:
                        if status_line.startswith("Uid:"):
                            uid = status_line.split()[1]
                            username = get_uid_username(uid)
                            break
            except (FileNotFoundError, PermissionError):
                username = "unknown"

        entries.append({
            "proto":    protocol,
            "addr":     addr,
            "port":     port,
            "pid":      pid or "N/A",
            "process":  proc_name,
            "user":     username,
            "is_root":  username == "root",
        })

    return entries

def display(entries):
    if not entries:
        print(f"{YELLOW}No listening ports found.{RESET}")
        return

    col_w = {"proto": 6, "addr": 26, "port": 7, "pid": 8, "process": 22, "user": 14}
    header = (
        f"{'PROTO':<{col_w['proto']}} "
        f"{'ADDRESS':<{col_w['addr']}} "
        f"{'PORT':<{col_w['port']}} "
        f"{'PID':<{col_w['pid']}} "
        f"{'PROCESS':<{col_w['process']}} "
        f"{'USER':<{col_w['user']}} "
        f"FLAG"
    )
    sep = "─" * len(header)

    print(f"\n{BOLD}{CYAN}  Listening Port Mapper{RESET}")
    print(f"  {sep}")
    print(f"  {BOLD}{header}{RESET}")
    print(f"  {sep}")

    for e in sorted(entries, key=lambda x: int(x["port"]) if x["port"].isdigit() else 0):
        flag  = f"{RED}⚑  ROOT{RESET}" if e["is_root"] else f"{GREEN}✔{RESET}"
        color = RED if e["is_root"] else RESET
        row = (
            f"{color}{e['proto']:<{col_w['proto']}} "
            f"{e['addr']:<{col_w['addr']}} "
            f"{e['port']:<{col_w['port']}} "
            f"{e['pid']:<{col_w['pid']}} "
            f"{e['process']:<{col_w['process']}} "
            f"{e['user']:<{col_w['user']}}{RESET} "
            f"{flag}"
        )
        print(f"  {row}")

    print(f"  {sep}")
    root_count = sum(1 for e in entries if e["is_root"])
    total      = len(entries)
    print(f"\n  {BOLD}Total ports:{RESET} {total}   "
          f"{BOLD}Root-owned:{RESET} {RED}{root_count}{RESET}\n")

entries = parse_ss_output()
display(entries)
EOF