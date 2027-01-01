#!/usr/bin/env bash
# genlogs.sh - sinh access log giả theo định dạng "combined"
set -euo pipefail
# shellcheck source=lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
usage() {
cat <<'EOF'
Usage: opskit genlogs [-n LINES] [-s SEED]
-n LINES Number of lines (default: 1000)
-s SEED Fixed random seed, for repeatable output
EOF
}
lines=1000
seed=""
while getopts ':n:s:h' opt; do
case "$opt" in
n) lines="$OPTARG" ;;
s) seed="$OPTARG" ;;
h) usage; exit 0 ;;
:) die "Option -$OPTARG needs a value" ;;
*) die "Unknown option: -$OPTARG" ;;
esac
done
is_uint "$lines" || die "-n must be a whole number, got: $lines"
if [[ -n "$seed" ]]; then
is_uint "$seed" || die "-s must be a whole number, got: $seed"
RANDOM="$seed"
fi
# Giá trị lặp lại nhiều lần thì có xác suất được chọn cao hơn
ips=(203.0.113.10 203.0.113.10 203.0.113.10 203.0.113.25
198.51.100.7 198.51.100.7 192.0.2.44)
paths=(/ / /login /api/users /api/users /api/orders /static/app.css /admin)
codes=(200 200 200 200 200 200 301 404 404 500)
start=$(( $(date +%s) - lines ))
for (( i = 0; i < lines; i++ )); do
LC_ALL=C printf -v ts '%(%d/%b/%Y:%H:%M:%S %z)T' "$(( start + i ))"
printf '%s - - [%s] "GET %s HTTP/1.1" %s %d "-" "Mozilla/5.0"\n' \
"${ips[RANDOM % ${#ips[@]}]}" \
"$ts" \
"${paths[RANDOM % ${#paths[@]}]}" \
"${codes[RANDOM % ${#codes[@]}]}" \
"$(( RANDOM % 5000 + 200 ))"
done
