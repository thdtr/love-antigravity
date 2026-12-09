# Changelog

Each version is the `version` in `plugins/love/plugin.json`. Installed copies only update when that number changes. Version 0.0.0 means nothing has been released yet.

## 0.1.1 - 2026-12-08

### Fixed

- The merge guard reads the checks of the pull request the command names. It follows `-R`/`--repo`, a PR URL, and a `cd` earlier in the command, instead of always using the agent's folder. When gh can't find the PR, the refusal says how to name its repository. Same fix as love 0.5.1.

## 0.1.0 - 2026-12-08

The first version that does something. Needs a project set up by love 0.5.0 or newer.

### Added

- `/love-kickoff`, `/love-spec`, `/love-build`, `/love-fix` and `/love-wrap`, ported from love's skills. They read and write the same project files, so a feature can move between Claude Code and the Antigravity CLI at any commit.
- Hooks that keep the project's git hooks on: commands with `--no-verify`, or that change `core.hooksPath`, are denied, and so is a commit while the hooks are off in that clone. `gh pr merge` is denied while a check is pending or failing.
- The quick gate at the end of each answer, with the failure sent back to the agent, and the format script after each edit.
- `doctor.sh`, `inbox.sh`, `pr-state.sh` and `ci-log.sh`, shared with love. Each skill runs one of them instead of many tool calls.

### Changed

- The manifest uses Antigravity's own `$schema` and shows the plugin's icon.

