#!/usr/bin/env bash
# Frees disk space by clearing download caches. Run INSIDE the VM.
#
#   ./free-space.sh --dry-run    show what it would clear, and the sizes
#   ./free-space.sh              clear it
#
# Everything it clears is downloaded again when next needed, except old system
# logs. It never touches projects, node_modules, Docker volumes or containers.
# Don't run it while an install or build is running.
set -uo pipefail

DRY=0
case "${1:-}" in
  "") ;;
  --dry-run) DRY=1 ;;
  -h | --help) sed -n '2,9p' "$0"; exit 0 ;;
  *) echo "unknown option: $1" >&2; exit 2 ;;
esac

[ "$(uname)" = Linux ] || { echo "Run this in the VM, not on the Mac." >&2; exit 1; }
# pnpm reads the current directory's package.json, which can pin another version.
cd "${HOME:?}" || exit 1

failed=0

# clear_cache <label> <size> <command...>
clear_cache() {
  local label="$1" size="$2"
  shift 2
  printf '==> %-34s %s\n' "$label" "$size"
  if [ "$DRY" = 1 ]; then
    printf '    would run: %s\n' "$*"
  elif ! "$@"; then
    echo "! $label failed" >&2
    failed=1
  fi
}

size_of() { du -shc "$@" 2>/dev/null | tail -1 | cut -f1; }
free_space() { df -h --output=avail,pcent "$HOME" | tail -1 | awk '{print $1 " free, " $2 " used"}'; }

echo "Before: $(free_space)"

clear_cache "uv cache" "$(size_of .cache/uv)" uv cache clean
clear_cache "npm cache" "$(size_of .npm/_cacache)" rm -rf "$HOME/.npm/_cacache"
clear_cache "Electron downloads" "$(size_of .cache/electron)" rm -rf "$HOME/.cache/electron"
clear_cache "SDKMAN installers" "$(size_of .sdkman/tmp)" find "$HOME/.sdkman/tmp" -mindepth 1 -delete
clear_cache "pnpm store, unused packages" "part of $(size_of .local/share/pnpm/store)" pnpm store prune
# -a: also tagged images that no container uses, such as Testcontainers' ones.
clear_cache "Docker images without a container" \
  "up to $(docker system df --format '{{.Type}} {{.Reclaimable}}' | awk '/^Images/ {print $2}')" \
  docker image prune -af
clear_cache "System logs, all but 100 MB" "part of $(size_of /var/log/journal)" \
  sudo journalctl --vacuum-size=100M

[ "$DRY" = 1 ] || echo "After:  $(free_space)"
exit "$failed"
