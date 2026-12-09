---
name: love-kickoff
description: Checks that this machine and the current project are ready for love's workflow, and turns on the project's git hooks in this clone. It sets up nothing else. Projects are set up by love's /kickoff in Claude Code.
disable-model-invocation: true
---

# love-kickoff

love's scripts are in `~/.gemini/config/plugins/love/scripts/`, or in `.agents/plugins/love/scripts/` when the plugin is installed in the workspace. Below, `<scripts>` is the one that exists.

1. Run `bash <scripts>/doctor.sh --fix`. It checks the platform, the tools and the project, and turns on the git hooks in this clone.
2. Report its result in a short list. For each `miss` line, give its fix command. Don't run install commands yourself.
3. When it says the project isn't set up by love, or has no `.githooks/`, say the setup happens in Claude Code with `/kickoff`, then stop.
4. When everything is ready, say the next step is `/love-spec` to see the inbox.

Change no file in the project.
