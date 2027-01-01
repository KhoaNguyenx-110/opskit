#!/usr/bin/env bash
# health.sh - kiểm tra ổ đĩa, RAM, CPU và website
# Exit code: 0 = ổn, 1 = lỗi khi chạy, 2 = có mục vượt ngưỡng
set -euo pipefail
#shellcheck source=lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
usage() {
cat <<'EOF'
Usage: opskit health [-d PCT] [-m PCT] [-l PCT] [-u URL]...
-d PCT Disk usage limit for / (default: 85)
-m PCT Memory usage limit (default: 90)
-l PCT 1-minute load limit, as % of CPU cores (default: 150)
-u URL Check that URL answers without an error; repeatable
EOF
}
disk_limit=85
mem_limit=90
load_limit=150
urls=()
problems=0
while getopts ':d:m:l:u:h' opt; do
case "$opt" in
d) disk_limit="$OPTARG" ;;
m) mem_limit="$OPTARG" ;;
l) load_limit="$OPTARG" ;;
u) urls+=("$OPTARG") ;;
h) usage; exit 0 ;;
:) die "Option -$OPTARG needs a value" ;;
*) die "Unknown option: -$OPTARG" ;;
esac
done
for value in "$disk_limit" "$mem_limit" "$load_limit"; do
is_uint "$value" || die "Limits must be a whole numbers, got: $value"
done
report(){
local name="$1" value="$2" limit="$3" state="OK"
if (( value > limit )); then
state="WARN"
problems=$(( problems + 1 ))
fi
printf '%-8s %4d%% (limit %d%%) %s\n' "$name" "$value" "$limit" "$state"
}
disk_used(){
df -P / | awk 'NR == 2 { sub(/%/, "", $5); print $5 }'
} 
mem_used(){
awk '/^MemTotal:/ { total = $2 }
     /^MemAvailable:/ { avail = $2 }
     END { printf "%d", (total - avail) * 100 / total }' /proc/meminfo
}
load_used(){
awk -v cores="$(nproc)" '{ printf "%d", $1 * 100 / cores }' /proc/loadavg
}
check_url(){
local url="$1" state="OK"
if ! curl -fsS -o /dev/null --max-time 5 "$url"; then
state="DOWN"
problems=$(( problems + 1 ))
fi
printf '%-8s %s %s\n' "url" "$url" "$state"
}
report disk "$(disk_used)" "$disk_limit"
report memory "$(mem_used)" "$mem_limit"
report load "$(load_used)" "$load_limit"
if (( ${#urls[@]} > 0 )); then
require_cmd curl
for url in "${urls[@]}"; do check_url "$url"; done
fi
if (( problems > 0 )); then
warn "$problems problem(s) found"
exit 2
fi

