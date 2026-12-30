# shellcheck shell=bash
# common.sh - hàm dùng chung, được "source" chứ không chạy trực tiếp
# log LEVEL MESSAGE... : ghi ra stderr kèm thời gian
log() {
local level="$1"
shift
printf '%s [%-5s] %s\n' "$(date '+%F %T')" "$level" "$*" >&2
}
info() { log INFO "$@"; }
warn() { log WARN "$@"; }
error() { log ERROR "$@"; }
# die MESSAGE... : báo lỗi rồi thoát với mã 1
die() {
error "$@"
exit 1
}
# require_cmd CMD... : dừng sớm nếu máy thiếu công cụ
require_cmd() {
local cmd
for cmd in "$@"; do
command -v "$cmd" >/dev/null 2>&1 || die "Missing command: $cmd"
done
}
# is_uint VALUE : đúng nếu là số nguyên không âm, không có số 0 đứng đầu
is_uint() {
[[ "$1" =~ ^(0|[1-9][0-9]*)$ ]]
}
