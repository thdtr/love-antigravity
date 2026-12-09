---
name: love-wrap
description: Wraps up the current branch. Folds the spec into docs/PROJECT.md, opens the pull request with a review guide, waits for CI and merges only after the user says so.
disable-model-invocation: true
---

# love-wrap

The target is the text after `/love-wrap`: `prod` to deploy to production after the merge, or nothing. love's scripts are in `~/.gemini/config/plugins/love/scripts/`, or in `.agents/plugins/love/scripts/` when the plugin is installed in the workspace. Below, `<scripts>` is the one that exists.

## 1. Before shipping

Run `bash <scripts>/pr-state.sh`. It reports the branch, the spec's slices and review, the full gate, the issue, the risk and the open PR with its checks. Use its lines instead of looking these up again.

- Do what each `next:` line says first. A feature needs its Review section, written by `/build <slug>` in Claude Code. When `next:` asks for the review, say so and stop.
- On a `fix/` branch, read `git diff <default>...HEAD` as a reviewer looking only for bugs, and fix the real ones with the `love-fix` skill.
- Run `scripts/gate.sh --all` when the `full gate:` line says so.

## 2. Fold the spec (feat/ branches)

Read the spec before changing anything, since the PR body needs it.

Update `docs/PROJECT.md` with what this feature changed for good (scope, business rules, architecture, direction). Rewrite affected lines so the file describes the current state. Don't strike text out and don't keep history, since git has it. Keep it under 16 KB, cutting what the code already says to make room.

Delete `docs/specs/<slug>.md` and commit `docs: fold <slug> into PROJECT.md`.

## 3. Pull request

Without a remote or `gh`, say there will be no CI and offer a local `git switch main` and `git merge --squash <branch>`. Stop until the user answers.

With a remote

1. `git fetch origin` and `git merge origin/<default branch>`. Never rebase, since the branch may already be public. Resolve conflicts keeping both sides' intent, and run the full gate again if the merge brought changes.
2. `git push -u origin HEAD`.
3. Write the PR body to a file outside the repository, then run `gh pr create --title "<effect of the change>" --body-file <file>`. With an open PR, update it with `gh pr edit --body-file <file>`. The body has these parts, in this order.
   ```
   Risk: low | high, and why in one line

   ## Decide
   - each (auto) decision from the spec, for the user to confirm
   - each review suggestion not applied, with the reason

   ## Look at
   - 3 to 5 file:line places where judgment matters most

   ## Evidence
   - gate result line, eval result line

   Closes #<n>
   ```
   Risk comes from the `risk:` line, high when the diff touches auth, payments, permissions or a migration, or changes more than 800 lines of code. Check that a high risk is real before writing it. Leave out empty parts. Add `Closes #<n>` with the `issue:` line, and move that issue's label to `review`.
4. Run `gh pr checks --watch` and wait for it to end. Right after a push, GitHub may not have registered the checks yet and the command ends with "no checks reported". Run it again, a few times at most. If the repository has no CI at all, say so instead of calling the PR green.
5. When CI fails, run `bash <scripts>/ci-log.sh`. It prints the lines around each error and the path of the full log, to read only when those lines aren't enough. Fix it with the `love-fix` skill, push and repeat.
6. When CI is green, share the PR link and stop. The user decides the merge.

Merge only when the user asks, with `gh pr merge --squash --delete-branch`. The hook refuses it while a check is pending or failing. Then `git switch main`, `git pull` and delete the local branch. The next step is a new conversation, then `/love-spec` to see the inbox.

## 4. Production

Only with the target `prod` or an explicit request, after the merge, following the Deploy section of `AGENTS.md`. Migrations go first, then the app, with an explicit confirmation from the user before each production command. Run the health check and show the result. If it fails, offer the rollback from `AGENTS.md` right away, then investigate with the `love-fix` skill.
