<div align="center">
  <img src="assets/logo.svg" width="240" alt="love-antigravity">
  <p>love's workflow on the Antigravity CLI.</p>
  <p><a href="README.pt-BR.md">Português</a> · <a href="CHANGELOG.md">Changelog</a> · <a href="https://github.com/thdtr/love">love</a></p>
  <p>
    <a href="https://github.com/thdtr/love-antigravity/actions/workflows/ci.yml"><img src="https://github.com/thdtr/love-antigravity/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
    <a href="https://github.com/thdtr/love-antigravity/releases/latest"><img src="https://img.shields.io/github/v/release/thdtr/love-antigravity?include_prereleases" alt="Release"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License"></a>
  </p>
</div>

love-antigravity runs [love](https://github.com/thdtr/love)'s workflow on the [Antigravity CLI](https://antigravity.google/cli) (`agy`). It's made for the CLI only. The Antigravity IDE and desktop app aren't supported.

Use it when your Claude Code quota runs out. Both read and write the same project files, so you stop in one and go on in the other.

## Requirements

- Linux
- Antigravity CLI, logged in
- git, bash 5 and jq
- [GitHub CLI](https://cli.github.com/), logged in with `gh auth login`
- [gitleaks](https://github.com/gitleaks/gitleaks), if you want secrets caught before each commit
- A project set up by love 0.5.0 or newer with `/kickoff` in Claude Code

## Install

```sh
agy plugin install https://github.com/thdtr/love-antigravity/tree/main/plugins/love
```

Open `agy` in a project set up by love and run `/love-kickoff`. To update, run the install command again.

## Commands

| Command | What it does |
|---|---|
| `/love-spec` | Alone, shows your inbox. With a description or `#42`, interviews you and writes the spec to `docs/specs/` |
| `/love-build` | Builds the spec slice by slice, each with a test that fails first and a commit |
| `/love-fix` | Finds the cause of a bug before touching the code |
| `/love-wrap` | Opens the pull request and waits for CI. Merges only when you say so |
| `/love-kickoff` | Checks that your machine and the project are ready, and turns on the project's git hooks in this clone. It changes no file |

The commands start with `love-` because the Antigravity CLI names a command after its skill, with no plugin prefix.

## Switching tools

Commit before you switch. The spec, with its checked slices, and the commits are all the other tool needs.

```text
claude  > /spec "customers can save products to a wishlist"
agy     > /love-build wishlist
claude  > /build wishlist
claude  > /wrap
```

The last `/build` in Claude Code skips the slices already checked in the spec and runs the final review.

## What's different from love

| love on Claude Code | love-antigravity |
|---|---|
| `/kickoff` sets up the project | `/love-kickoff` only checks. Set up in Claude Code |
| Two reviewers at the end of `/build` | No review yet. Run `/build <slug>` in Claude Code |
| Questions come with clickable answers and quick mockups | Questions come as text, each with a suggested answer |
| Bots | None |

The checks are the same. Before each commit they run as your project's git hooks in `.githooks/`, so they don't depend on Antigravity's hooks, and at the end of each answer the plugin runs the same quick gate. Antigravity lets an action through when a hook crashes, so love-antigravity's hooks always return an explicit decision, refuse `--no-verify` and any change to `core.hooksPath`, and CI runs `gate.sh --all` before any merge.

The steps that only gather facts run as one script each, the same scripts love uses in Claude Code: `doctor.sh`, `inbox.sh`, `pr-state.sh` and `ci-log.sh`.

## License

[MIT](LICENSE)
