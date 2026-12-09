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
check() { # name, condition result (0 = pass), detail
  if [[ "$2" == 0 ]]; then pass "$1"; else fail "$1" "$3"; fi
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
check "--no-verify is denied with the reason" "$([[ $code == 0 && "$(decision)" == deny && "$out" == *"--no-verify"* ]]; echo $?)" "code=$code out=$out"

hook pre "$(run_command 'git -c core.hooksPath=/dev/null commit -m x')"
check "moving core.hooksPath is denied" "$([[ "$(decision)" == deny && "$out" == *"core.hooksPath"* ]]; echo $?)" "out=$out"

git -C "$repo" config --unset core.hooksPath
hook pre "$(run_command 'git commit -m x')"
check "a commit with the hooks off is denied with the command that turns them on" "$([[ "$(decision)" == deny && "$out" == *"git config core.hooksPath .githooks"* ]]; echo $?)" "out=$out"
git -C "$repo" config core.hooksPath .githooks

hook pre "$(run_command 'git commit -m "feat: x"')"
check "a normal commit is allowed explicitly" "$([[ $code == 0 && "$(decision)" == allow ]]; echo $?)" "code=$code out=$out"

bin="$tmp/bin"
mkdir -p "$bin"
printf '#!/usr/bin/env bash\necho "build pending"\nexit 8\n' >"$bin/gh"
chmod +x "$bin/gh"
out="$(cd "$plugin" && run_command 'gh pr merge 3 --squash' | PATH="$bin:$PATH" bash ./scripts/hook.sh pre)"
check "a merge with a running check is denied" "$([[ "$(decision)" == deny && "$out" == *"still running"* ]]; echo $?)" "out=$out"

hook pre "$(jq -cn '{toolCall: {name: "read_file", args: {Path: "/etc/hosts"}}}')"
check "other tools are allowed explicitly" "$([[ "$(decision)" == allow ]]; echo $?)" "out=$out"

hook pre 'not json'
check "a payload it can't read still gets a decision" "$([[ $code == 0 && "$(decision)" == allow ]]; echo $?)" "code=$code out=$out"

# PostToolUse

rm -f "$tmp/formatted"
echo 'x = 1' >"$repo/app.py"
hook post "$(jq -cn --arg cwd "$repo" --arg p "$repo/app.py" '{hookEventName: "PostToolUse", cwd: $cwd, toolCall: {name: "write_file", args: {Path: $p}}, error: ""}')"
check "an edited file is formatted with the project's format.sh" "$([[ $code == 0 && "$out" == "{}" && "$(cat "$tmp/formatted" 2>/dev/null)" == "formatted $repo/app.py" ]]; echo $?)" "code=$code out=$out formatted=$(cat "$tmp/formatted" 2>/dev/null)"

rm -f "$tmp/formatted"
hook post "$(jq -cn --arg cwd "$repo" '{cwd: $cwd, toolCall: {name: "edit_file", args: {Path: "app.py"}}, error: ""}')"
check "a relative path is resolved from cwd" "$([[ -f "$tmp/formatted" ]]; echo $?)" "out=$out"

rm -f "$tmp/formatted"
hook post "$(jq -cn --arg cwd "$repo" --arg p "$repo/app.py" '{cwd: $cwd, toolCall: {name: "edit_file", args: {Path: $p}}, error: "target not found"}')"
check "a failed edit is not formatted" "$([[ "$out" == "{}" && ! -f "$tmp/formatted" ]]; echo $?)" "out=$out"

# Stop

: >"$tmp/gate-fails"
hook stop "$(stop false)"
check "a failed gate keeps the turn going with the failure as the reason" "$([[ "$(decision)" == continue && "$out" == *"Quick gate failed. tests broke"* ]]; echo $?)" "out=$out"

: >"$tmp/gate-args"
hook stop "$(stop true)"
check "a continuation passes --repeat-ok, so the same failure can't loop" "$([[ "$(cat "$tmp/gate-args")" == "--repeat-ok" ]]; echo $?)" "args=$(cat "$tmp/gate-args")"

: >"$tmp/gate-args"
hook stop "$(stop false USER_CANCELED)"
check "a canceled turn is not gated" "$([[ "$out" == "{}" && ! -s "$tmp/gate-args" ]]; echo $?)" "out=$out"

: >"$tmp/gate-args"
hook stop "$(stop false)"
check "the conversation already sent back gets --repeat-ok, since agy leaves continuationActive false" "$([[ "$(cat "$tmp/gate-args")" == "--repeat-ok" ]]; echo $?)" "args=$(cat "$tmp/gate-args")"

: >"$tmp/gate-args"
hook stop "$(stop false NO_TOOL_CALL conv-2)"
check "another conversation is gated in full" "$([[ "$(decision)" == continue && "$(cat "$tmp/gate-args")" == "" ]]; echo $?)" "args=$(cat "$tmp/gate-args") out=$out"

rm -f "$tmp/gate-fails"
hook stop "$(stop false)"
check "a passing gate lets the turn end" "$([[ "$out" == "{}" ]]; echo $?)" "out=$out"

repo="$tmp/plain"
git init -q "$repo"
hook stop "$(stop false)"
check "a project without love's hooks is left alone" "$([[ "$out" == "{}" ]]; echo $?)" "out=$out"

# Without jq

nojq="$tmp/nojq"
mkdir -p "$nojq"
for tool in bash cat dirname git; do ln -s "$(command -v "$tool")" "$nojq/$tool"; done
out="$(cd "$plugin" && echo '{}' | PATH="$nojq" bash ./scripts/hook.sh pre)"
check "without jq it still answers, and the git hooks stay as the check" "$([[ "$out" == '{"decision":"allow"}' ]]; echo $?)" "out=$out"

echo
if ((failures == 0)); then echo "all passed"; else
  echo "$failures failed"
  exit 1
fi
