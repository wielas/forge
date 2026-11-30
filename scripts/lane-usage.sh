#!/usr/bin/env bash
# Best-effort attempt hand-off: ROOT comes from the same resolver as lane.sh.
HERE_USAGE="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd -P)"
if ! command -v python3 >/dev/null 2>&1; then
  echo 'lane usage: python3 unavailable (continuing)' >&2
elif . "$HERE_USAGE/forge-state.sh" 2>/dev/null; then
  python3 "$HERE_USAGE/lane-usage.py" "$(forge_state_root)" "$@" \
    || echo 'lane usage: collector failed (continuing)' >&2
else
  echo 'lane usage: state resolver unavailable (continuing)' >&2
fi
exit 0
