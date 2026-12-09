#!/usr/bin/env bash
# Feeds scripts/hook.sh the JSON the Antigravity CLI sends and checks that it
# always answers with one explicit decision.
#   bash tests/hooks.sh

set -uo pipefail

plugin="$(cd "$(dirname "$0")/../plugins/love" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
failures=0

pass() { echo "ok   $1"; }
fail() {
  echo "FAIL $1"
  echo "     $2"
  failures=$((failures + 1))
}

# A project set up by love, with the hooks on. Its quick gate fails while
# $tmp/gate-fails exists and logs its arguments.
new_project() {
  repo="$tmp/repo-$RANDOM$RANDOM"
  git init -q -b main "$repo"
  git -C "$repo" config user.email t@example.com
  git -C "$repo" config user.name t
  mkdir -p "$repo/.githooks/lib" "$repo/scripts"
  printf '#!/usr/bin/env bash\nexit 0\n' >"$repo/.githooks/pre-commit"
  printf '#!/usr/bin/env bash\nexit 0\n' >"$repo/.githooks/commit-msg"
  chmod +x "$repo/.githooks/pre-commit" "$repo/.githooks/commit-msg"
  cat >"$repo/.githooks/lib/quick-gate.sh" <<EOF
#!/usr/bin/env bash
echo "\$*" >>"$tmp/gate-args"
[[ -f "$tmp/gate-fails" ]] || exit 0
echo "Quick gate failed. tests broke" >&2
exit 1
EOF
  printf '#!/usr/bin/env bash\necho formatted "$1" >>"%s/formatted"\n' "$tmp" >"$repo/scripts/format.sh"
  git -C "$repo" config core.hooksPath .githooks
}

hook() { # event, payload. Runs from the plugin root, like agy. Sets code, out.
  out="$(cd "$plugin" && printf '%s' "$2" | bash ./scripts/hook.sh "$1" 2>"$tmp/err")"
  code=$?
}
run_command() { # command line
  jq -cn --arg cwd "$repo" --arg c "$1" \
    '{hookEventName: "PreToolUse", cwd: $cwd, workspacePaths: [$cwd], toolCall: {id: "1", name: "run_command", args: {CommandLine: $c}}}'
}
stop() { # continuationActive, terminationReason, conversationId
  jq -cn --arg cwd "$repo" --argjson c "${1:-false}" --arg r "${2:-NO_TOOL_CALL}" --arg id "${3:-conv-1}" \
    '{hookEventName: "Stop", cwd: $cwd, workspacePaths: [$cwd], conversationId: $id, continuationActive: $c, terminationReason: $r}'
}
decision() { jq -r '.decision // "none"' <<<"$out" 2>/dev/null; }

# PreToolUse

new_project
hook pre "$(run_command 'git commit --no-verify -m x')"
if [[ $code == 0 && "$(decision)" == deny && "$out" == *"--no-verify"* ]]; then pass "--no-verify is denied with the reason"; else fail "--no-verify is denied with the reason" "code=$code out=$out"; fi

hook pre "$(run_command 'git -c core.hooksPath=/dev/null commit -m x')"
if [[ "$(decision)" == deny && "$out" == *"core.hooksPath"* ]]; then pass "moving core.hooksPath is denied"; else fail "moving core.hooksPath is denied" "out=$out"; fi

git -C "$repo" config --unset core.hooksPath
hook pre "$(run_command 'git commit -m x')"
if [[ "$(decision)" == deny && "$out" == *"git config core.hooksPath .githooks"* ]]; then pass "a commit with the hooks off is denied with the command that turns them on"; else fail "a commit with the hooks off is denied with the command that turns them on" "out=$out"; fi
git -C "$repo" config core.hooksPath .githooks

hook pre "$(run_command 'git commit -m "feat: x"')"
if [[ $code == 0 && "$(decision)" == allow ]]; then pass "a normal commit is allowed explicitly"; else fail "a normal commit is allowed explicitly" "code=$code out=$out"; fi

bin="$tmp/bin"
mkdir -p "$bin"
printf '#!/usr/bin/env bash\necho "build pending"\nexit 8\n' >"$bin/gh"
chmod +x "$bin/gh"
out="$(cd "$plugin" && run_command 'gh pr merge 3 --squash' | PATH="$bin:$PATH" bash ./scripts/hook.sh pre)"
if [[ "$(decision)" == deny && "$out" == *"still running"* ]]; then pass "a merge with a running check is denied"; else fail "a merge with a running check is denied" "out=$out"; fi

hook pre "$(jq -cn '{toolCall: {name: "read_file", args: {Path: "/etc/hosts"}}}')"
if [[ "$(decision)" == allow ]]; then pass "other tools are allowed explicitly"; else fail "other tools are allowed explicitly" "out=$out"; fi

hook pre 'not json'
if [[ $code == 0 && "$(decision)" == allow ]]; then pass "a payload it can't read still gets a decision"; else fail "a payload it can't read still gets a decision" "code=$code out=$out"; fi

# PostToolUse

rm -f "$tmp/formatted"
echo 'x = 1' >"$repo/app.py"
hook post "$(jq -cn --arg cwd "$repo" --arg p "$repo/app.py" '{hookEventName: "PostToolUse", cwd: $cwd, toolCall: {name: "write_file", args: {Path: $p}}, error: ""}')"
if [[ $code == 0 && "$out" == "{}" && "$(cat "$tmp/formatted" 2>/dev/null)" == "formatted $repo/app.py" ]]; then pass "an edited file is formatted with the project's format.sh"; else fail "an edited file is formatted with the project's format.sh" "code=$code out=$out formatted=$(cat "$tmp/formatted" 2>/dev/null)"; fi

rm -f "$tmp/formatted"
hook post "$(jq -cn --arg cwd "$repo" '{cwd: $cwd, toolCall: {name: "edit_file", args: {Path: "app.py"}}, error: ""}')"
if [[ -f "$tmp/formatted" ]]; then pass "a relative path is resolved from cwd"; else fail "a relative path is resolved from cwd" "out=$out"; fi

rm -f "$tmp/formatted"
hook post "$(jq -cn --arg cwd "$repo" --arg p "$repo/app.py" '{cwd: $cwd, toolCall: {name: "edit_file", args: {Path: $p}}, error: "target not found"}')"
if [[ "$out" == "{}" && ! -f "$tmp/formatted" ]]; then pass "a failed edit is not formatted"; else fail "a failed edit is not formatted" "out=$out"; fi

# Stop

: >"$tmp/gate-fails"
hook stop "$(stop false)"
if [[ "$(decision)" == continue && "$out" == *"Quick gate failed. tests broke"* ]]; then pass "a failed gate keeps the turn going with the failure as the reason"; else fail "a failed gate keeps the turn going with the failure as the reason" "out=$out"; fi

: >"$tmp/gate-args"
hook stop "$(stop true)"
if [[ "$(cat "$tmp/gate-args")" == "--repeat-ok" ]]; then pass "a continuation passes --repeat-ok, so the same failure can't loop"; else fail "a continuation passes --repeat-ok, so the same failure can't loop" "args=$(cat "$tmp/gate-args")"; fi

: >"$tmp/gate-args"
hook stop "$(stop false USER_CANCELED)"
if [[ "$out" == "{}" && ! -s "$tmp/gate-args" ]]; then pass "a canceled turn is not gated"; else fail "a canceled turn is not gated" "out=$out"; fi

: >"$tmp/gate-args"
hook stop "$(stop false)"
if [[ "$(cat "$tmp/gate-args")" == "--repeat-ok" ]]; then pass "the conversation already sent back gets --repeat-ok, since agy leaves continuationActive false"; else fail "the conversation already sent back gets --repeat-ok, since agy leaves continuationActive false" "args=$(cat "$tmp/gate-args")"; fi

: >"$tmp/gate-args"
hook stop "$(stop false NO_TOOL_CALL conv-2)"
if [[ "$(decision)" == continue && "$(cat "$tmp/gate-args")" == "" ]]; then pass "another conversation is gated in full"; else fail "another conversation is gated in full" "args=$(cat "$tmp/gate-args") out=$out"; fi

rm -f "$tmp/gate-fails"
hook stop "$(stop false)"
if [[ "$out" == "{}" ]]; then pass "a passing gate lets the turn end"; else fail "a passing gate lets the turn end" "out=$out"; fi

repo="$tmp/plain"
git init -q "$repo"
hook stop "$(stop false)"
if [[ "$out" == "{}" ]]; then pass "a project without love's hooks is left alone"; else fail "a project without love's hooks is left alone" "out=$out"; fi

# Without jq

nojq="$tmp/nojq"
mkdir -p "$nojq"
for tool in bash cat dirname git; do ln -s "$(command -v "$tool")" "$nojq/$tool"; done
out="$(cd "$plugin" && echo '{}' | PATH="$nojq" bash ./scripts/hook.sh pre)"
if [[ "$out" == '{"decision":"allow"}' ]]; then pass "without jq it still answers, and the git hooks stay as the check"; else fail "without jq it still answers, and the git hooks stay as the check" "out=$out"; fi

echo
if ((failures == 0)); then echo "all passed"; else
  echo "$failures failed"
  exit 1
fi
