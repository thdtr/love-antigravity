#!/usr/bin/env bash
# tools/sync-shared.sh <love checkout> [--check]
# Copies the scripts shared with love (Claude Code) from a checkout of
# https://github.com/thdtr/love. With --check, only reports the ones that differ.

set -euo pipefail

love="${1:?usage: tools/sync-shared.sh <love checkout> [--check]}"
check=0
[[ "${2:-}" == --check ]] && check=1
here="$(cd "$(dirname "$0")/.." && pwd)"
shared=(commit-check merge-check doctor inbox pr-state ci-log)

differ=0
for name in "${shared[@]}"; do
  src="$love/plugins/love/scripts/$name.sh"
  dst="$here/plugins/love/scripts/$name.sh"
  [[ -f "$src" ]] || { echo "missing in love: $name.sh" >&2; exit 2; }
  cmp -s "$src" "$dst" && continue
  differ=1
  if ((check)); then
    echo "differs from love: plugins/love/scripts/$name.sh"
  else
    cp "$src" "$dst"
    echo "updated plugins/love/scripts/$name.sh"
  fi
done
((check == 0 || differ == 0)) || exit 1
