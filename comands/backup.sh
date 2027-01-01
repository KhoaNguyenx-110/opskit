#!/usr/bin/env bash
# backup.sh - nén một thư mục, kiểm tra, rồi xóa bản quá cũ
set -euo pipefail
#shellcheck source=lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
usage(){
cat<<'EOF'
Usage:opskit backup -s SOURCE -d DEST [-k DAYS] [-n]
-s SOURCE Directory to backup
-d DEST Directory that stores the archives
-k DAYS Delete archives older than DAYS days (default:7)
-n Dry run: show what would happen, change nothing
EOF
}
src="" dest="" keep_days=7 dry_run=0
partial=""
cleanup(){
if [[ -n "$partial" ]]; then rm -f -- "$partial"; fi
}
trap cleanup EXIT
while getopts ':s:d:k:nh' opt; do
case "$opt" in
s) src="$OPTARG" ;;
d) dest="$OPTARG" ;;
k) keep_days="$OPTARG" ;;
n) dry_run=1 ;;
h) usage; exit 0 ;;
:) die "Option -$OPTARG needs a value" ;;
*) die "Unknown option: -$OPTARG" ;;
esac
done
[[ -n "$src" && -n "$dest" ]] || { usage >&2; die "-s and -d are required"; }
[[ -d "$src" ]] || die "Source is not a  directory: $src"
is_uint "$keep_days" || die "-k must be a whole number, got: $keep_days"
require_cmd tar flock sha256sum find
src="$(readlink -f "$src")"
dest="$(readlink -m "$dest")"
[[ "$dest/" != "$src/"* ]] || die "DEST must not be inside SOURCE"
name="$(basename "$src")"
[[ "$name" =~ ^[A-Za-z0-9._-]+$ ]] || die "Unsupported directory name: @name"
digit='[0-9]'
day="$digit$digit$digit$digit$digit$digit$digit$digit"
time="$digit$digit$digit$digit$digit$digit"
pattern="$name-$day-$time.tar.gz"
archive="$dest/$name-$(date '+%Y%m%d-%H%M%S').tar.gz"
find_old(){
if [[ -d "$dest" ]]; then
find "$dest" -maxdepth 1 -type f -name "$pattern" \
-mtime +"$keep_days" -print0
fi
}
if (( dry_run )); then
info "Would create:$archive"
find_old | while IFS= read -r -d '' old; do
info "Would delete: $old"
done
exit 0
fi
mkdir -p "$dest"
exec 9> "$dest/.opskit-$name.lock"
flock -n 9 || die "Another backup of $name is already running"
partial="$archive.partial"
info "Backing up $src"
tar -C "$(dirname "$src")" -czf "$partial" -- "$name"
tar -tzf "$partial" > /dev/null
mv -- "$partial" "$archive"
partial=""
( cd "$dest" && sha256sum "$(basename "$archive")" > "$archive.sha256" )
info "Created $archive ($(du -h "$archive"  | cut -f1))"
find_old | while IFS= read -r -d '' old; do
rm -f -- "$old" "$old.sha256"
info "Delete old archive: $old"
done

