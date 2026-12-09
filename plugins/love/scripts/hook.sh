#!/usr/bin/env bash
# hook.sh pre|post|stop
# Antigravity CLI adapter for love's hooks. agy runs it from the plugin root
# with the event's JSON on stdin. It always prints one explicit decision and
# exits 0, since agy lets an action through when a hook fails. The commit
# checks themselves are the project's git hooks, which don't depend on agy.

set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
event="${1:-}"
input="$(cat)"

allow() {
  if [[ "$event" == pre ]]; then echo '{"decision":"allow"}'; else echo '{}'; fi
  exit 0
}

command -v jq >/dev/null 2>&1 || allow

field() { jq -r "$1 // empty" <<<"$input" 2>/dev/null; }
cwd="$(field '.cwd')"
[[ -n "$cwd" ]] || cwd="$(field '.workspacePaths[0]')"

case "$event" in
  pre)
    [[ "$(field '.toolCall.name')" == run_command ]] || allow
    cmd="$(field '.toolCall.args.CommandLine')"
    [[ -n "$cmd" ]] || allow
    dir="${cwd:-$PWD}"
    for check in commit-check.sh merge-check.sh; do
      if ! reason="$(bash "$here/$check" "$dir" "$cmd" 2>&1)"; then
        jq -cn --arg r "$reason" '{decision: "deny", reason: $r}'
        exit 0
      fi
    done
    allow
    ;;

  post)
    [[ -z "$(field '.error')" ]] || allow
    file="$(field '.toolCall.args.Path')"
    [[ -n "$file" ]] || file="$(field '.toolCall.args.TargetFile')"
    [[ -n "$file" && "$file" != /* && -n "$cwd" ]] && file="$cwd/$file"
    [[ -n "$file" && -f "$file" ]] || allow
    root="$(git -C "$(dirname "$file")" rev-parse --show-toplevel 2>/dev/null)" || allow
    [[ -f "$root/scripts/format.sh" ]] || allow
    (cd "$root" && bash scripts/format.sh "$file") >/dev/null 2>&1
    allow
    ;;

  stop)
    # Only a turn that ended normally is checked, not a cancel or an error.
    reason="$(field '.terminationReason')"
    [[ -z "$reason" || "$reason" == NO_TOOL_CALL ]] || allow
    root="$(git -C "${cwd:-.}" rev-parse --show-toplevel 2>/dev/null)" || allow
    gate="$root/.githooks/lib/quick-gate.sh"
    [[ -f "$gate" ]] || allow
    # agy doesn't set continuationActive after a "continue", so the
    # conversation that was already sent back is kept in .git. The same
    # failure then lets that conversation end, and a new one blocks again.
    marker="$(git -C "$root" rev-parse --absolute-git-dir)/love-agy-stop"
    conversation="$(field '.conversationId')"
    args=()
    if [[ "$(field '.continuationActive')" == true ]] ||
      [[ -n "$conversation" && "$conversation" == "$(cat "$marker" 2>/dev/null)" ]]; then
      args+=(--repeat-ok)
    fi
    if ! out="$(cd "$root" && bash "$gate" "${args[@]}" 2>&1)"; then
      [[ -n "$conversation" ]] && echo "$conversation" >"$marker"
      jq -cn --arg r "$out" '{decision: "continue", reason: $r}'
      exit 0
    fi
    rm -f "$marker"
    allow
    ;;
esac
allow
