#!/usr/bin/env bash
# logs.sh - tóm tắt access log
# Exit code: 0 = ổn, 1 = lỗi khi chạy, 2 = tỉ lệ 5xx vượt ngưỡng
set -euo pipefail
# shellcheck source=lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
usage(){
cat << 'EOF' 
Usage: opskit logs [-n TOP] [-e PERCENT] FILE
-n TOP Rows per table (default: 5)
-e PERCENT Exit with code 2 if the 5xx rate is above PERCENT
FILE Access log, or - to read stdin
EOF
}
top=5 
max_error=""
tmp=""
cleanup(){
if [[ -n "$tmp" ]]; then rm -f -- "$tmp"; fi
}
trap cleanup EXIT
while getopts ':n:e:h' opt; do
case "$opt" in
n) top="$OPTARG";;
e) max_error="$OPTARG";;
h) usage; exit 0;;
:) die "Option  -$OPTARG needs a value";;
*) die "Unknown option: -$OPTARG";;
esac
done
shift $(( OPTIND - 1 ))
is_uint "$top" || die "-n must be a whole number, got:$top"
if [[ -n "$max_error" ]]; then
is_uint "$max_error" || die "-e must be a whole number, got: $max_error"
fi
(( $# == 1 )) || { usage >&2; die "Expected exactly one FILE"; }

file="$1"
if [[ "$file" == "-" ]]; then
tmp="$(mktemp)"
cat>"$tmp"
file="$tmp"
fi
[[ -r "$file" ]] || die "Cannot read file: $file"
[[ -s "$file" ]] || die "File is empty: $1"
top_by() {
awk -v col="$1" '{ print $col }' "$file" \
  | sort  | uniq -c | sort -k1,1nr -k2,2 \
  | awk -v n="$top" 'NR <= n {printf "%8d %s\n" , $1, $2 }'
}
error_rate(){
awk '$9 ~ /^5[0-9][0-9]$/ { bad++ }
     END { printf "%.1f", bad * 100 / NR }' "$file"
}
total="$(wc -l < "$file")"
rate="$(error_rate)"
printf 'Requests: %d\n' "$total"
printf '5xx rate: %s%%\n' "$rate"
printf '\nTOP IPs\n'; top_by 1
printf '\nTOP paths\n'; top_by 7
printf '\nStatus codes\n'; top_by 9
if [[ -n "$max_error" ]] &&
awk -v r="$rate" -v m="$max_error" 'BEGIN { exit !( r > m ) }'; then
warn "5xx rate ${rate}% is above ${max_error}%"
exit 2
fi
