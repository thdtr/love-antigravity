---
name: love-spec
description: With no argument, shows the inbox (decisions waiting, PRs to review, failing CI, ready work). With a feature or issue, interviews the user and writes docs/specs/<slug>.md with done criteria and verifiable vertical slices, in the same format as love for Claude Code.
disable-model-invocation: true
---

# love-spec

The target is the text after `/love-spec`: a feature description, `#<n>` for an issue, or nothing. love's scripts are in `~/.gemini/config/plugins/love/scripts/`, or in `.agents/plugins/love/scripts/` when the plugin is installed in the workspace. Below, `<scripts>` is the one that exists.

Questions to the user go as plain text: numbered, at most 4 at a time, each with your suggested answer. Stop until they're answered.

## 0. Inbox, with no target

Run `bash <scripts>/inbox.sh`. It gathers everything in one call and leaves out empty sections. Don't run the `gh` commands it already ran. Show its result as short numbered lists with links.

- `Mode: local`. Ask which branch or goal to pick up and stop.
- `Mode: GitHub`. Go through it in this order, asking up to 4 questions at a time.
  1. Each decision, with the recommended answer first. Post the answer as a comment on the issue and move the label from `needs-decision` to `ready`.
  2. Each PR marked `[passing]`: merge now, I'll review it first, or send it back. Merge with `gh pr merge <n> --squash --delete-branch` only when the user says so. To send it back, ask what to change, post it as a comment on its issue and move the issue label to `ready`.
  3. Each PR marked `[failing]`. Offer `/love-fix`.
  4. Offer to spec the next goal in Direction without an open issue, or an issue without a label.

Stop there.

## 1. Context

- `#<n>` is an issue. Read it with `gh issue view <n> --comments`, assign it with `gh issue edit <n> --add-assignee @me` and derive the slug from its title.
- Anything else describes the feature.

Read `docs/PROJECT.md`, `AGENTS.md` and the code the feature touches.

Size the work before asking anything.

- The change fits in one sentence. Say it doesn't need a spec, point to `/love-fix` (with the issue number if there is one) and stop.
- One small change with no decision about data, permissions or what the user sees. Say it doesn't need a spec, suggest just asking for it, and stop.
- Otherwise keep going.

## 2. Interview

Start by playing back your understanding in up to 5 lines (the problem, who has it, what done looks like), with "Is this right?" as the first question.

Then ask only what the code, `PROJECT.md` and `AGENTS.md` can't answer. Look facts up yourself and ask the user only for decisions. 3 rounds at most. Dig into

- what the user sees when it works and when it fails;
- who can do what;
- data changes, migrations and existing data;
- edge cases such as empty states, limits and concurrency;
- what is explicitly left out.

A vague answer on data, permissions or what the user sees gets a second, concrete question. Decide minor details yourself and record them in Decisions.

## 3. Write `docs/specs/<slug>.md`

Short kebab-case slug, under 16 KB. Use this format. The commit hook checks its shape.

```markdown
# <Feature>

Issue: #<n>
Branch: feat/<slug>

## Problem

## Done when

- [ ] <something a user or a test can observe>

## Out of scope

## Decisions

- <data model, contracts, permission rule, migration plan>

## Slices

### 1. <end-to-end behavior>

- [ ] done
- Verify: `<command that fails without this slice>`

## Risks
```

Slice rules.

- Vertical. Each slice cuts through the data, server and UI it needs and delivers behavior that can be tested alone. Never "create tables" or "create endpoints".
- The first slice is the smallest end-to-end version. The next ones extend it.
- Each slice has a Verify command that fails without it.
- A slice that doesn't fit in one work session gets split.
- Record decisions and signatures, not code.

## 4. Check

1. Run `bash .githooks/lib/spec-lint.sh docs/specs/<slug>.md` and fix the shape problems it lists.
2. Read the spec again as the engineer who will build it from the spec alone. List what you'd still need to ask, only where the answer changes what gets built: data and migrations, who can do what, what the user sees, scope, and a slice whose Verify can't prove it works. Settle details yourself in Decisions. Real decisions go to the user in the approval round.

## 5. Approval

Show the file path and a summary of 5 to 10 lines (slices, plus decisions the user didn't make explicitly). In the same message, ask the open decisions and for approval, with these options.

- Approve, and I'll build it now.
- Approve, and leave it for later or for a bot in Claude Code.
- Adjust.

Record answers in the spec. After an adjustment, edit and ask again. A decision the user wants to make later stays as an open question in Decisions.

## 6. After approval

1. `git switch main`, `git pull` when there is a remote, `git switch -c feat/<slug>`, then commit the spec as `docs: spec <slug>`.
2. With a GitHub remote, push the branch with `git push -u origin feat/<slug>`. Create the issue if there isn't one (`gh issue create` with the title and a body holding a one-line problem and `Branch: feat/<slug>`), or add the `Branch:` line to the existing issue's body. Then label it, `needs-decision` if a decision is still open (with the question as a comment), otherwise `ready`.
3. Tell the user the next step. To build now, a new conversation, then `/love-build <slug>`.
