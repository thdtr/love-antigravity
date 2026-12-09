---
name: love-build
description: Builds an approved spec from docs/specs/, one slice at a time, with a test that fails first and a commit per slice. Picks up where Claude Code stopped, and leaves the final review to /build in Claude Code.
disable-model-invocation: true
---

# love-build

The target is the text after `/love-build`: a spec slug, `#<n>` for an issue, or nothing to use the current `feat/<slug>` branch.

Questions to the user go as plain text, each with your suggested answer. Stop until they're answered.

## 1. Load

- `#<n>` is an issue. Read it with `gh issue view <n> --comments`. The branch is in its `Branch:` line. Fetch and switch to it.
- A slug means `feat/<slug>`. Switch to it if needed.
- With no target, take the slug from the current `feat/<slug>` branch.

Open `docs/specs/<slug>.md`. With no spec, or a spec without slices, point to `/love-spec` and stop. Slices already checked were built, maybe in Claude Code. Skip them.

Copy into Decisions any answer the issue comments hold that the spec doesn't have yet. With an issue, move its label to `building` (`gh issue edit <n> --remove-label ready --add-label building`).

## 2. Each unchecked slice, in order

1. Write or adjust the test for the slice's behavior and watch it fail for the right reason. Keep the command and the failure line.
2. Write the least code that makes it pass, following `AGENTS.md`. The quick gate runs by itself in the commit hook and at the end of each turn. Fix what it reports. If the test turns out wrong, don't bend it to pass. Change it only when the spec says otherwise and record why in Decisions. When the spec doesn't settle it, go to step 3.
3. Run the slice's Verify command. For a slice with UI, also check it in the running app when you can.
4. Check the slice's box and commit `feat(<slug>): <observable effect>` without asking. The body has `Red: <command> → <failure line>` and, for each test that existed before and changed, `Test-change: <why>`. Give the commit up to 5 minutes, since the hooks run the gate. Never use `--no-verify`.

An unexpected bug on the way gets the `love-fix` skill (root cause before the fix), then you return to the slice.

## 3. When the spec isn't enough

- A reversible choice. Take the recommended option and add it to Decisions marked `(auto)`.
- An irreversible choice (data model, permissions, public contract, money, deleting data). Ask, record the answer in Decisions, then go on.
- A slice bigger than expected. Split it in the spec before going on.

## 4. Finish

With every slice checked

1. Run `scripts/gate.sh --all`, then `scripts/gate.sh --eval`. Fix what fails, and commit.
2. Don't write a Review section. The review runs in Claude Code.
3. End with how to try it by hand, as the commands to run it, one per line, with no explanation. Then say the next step is `/build <slug>` in Claude Code, which skips the checked slices and runs the spec review and the code review, then `/wrap`.
