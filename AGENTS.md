# rubstack

A Claude Code plugin, distributed through a git marketplace (this repo) and installed through the claude.ai account, so the same plugin loads on the user's machine and in Claude Code cloud sessions. There is no installer script and no build step.

**Everything must work in both places.** A cloud session is a fresh Linux container: no `~/.claude/CLAUDE.md`, no SSH keys, no Homebrew, `gh` unauthenticated, nothing in `$HOME` that the plugin did not create. A convention lives in the skill that applies it, or in `skills/_shared/` when several skills share it. Hooks use bash, `jq` and `python3`, and exit 0 unless they are deliberately blocking a tool call.

**Code is the documentation.** Skills never write engineering docs: a feature's spec is its acceptance tests (`skills/_shared/acceptance-tests.md`), a constraint is a check, and a decision's reason is the body of the commit that made it (`skills/_shared/git-workflow.md`). `.rubstack/product/` holds product intent only, and `skills/_shared/doc-store.md` owns it. This repo follows the same rule: before adding a line here, add a check to `tests/smoke.sh` instead if one can say it.

**Verification contract.** An `/implement` slice is done when the static checks pass and its acceptance tests pass with their marker removed; subagents run those tests but never boot the app. `/qa` drives the real app the way a user does, and is the only one that removes the marker from an end-to-end flow, after it passes there.

## Release

Bump `version` in `.claude-plugin/plugin.json`, add a `CHANGELOG.md` entry, commit, tag `vX.Y.Z` (annotated), and push branch and tag. Accounts that added this repo as a marketplace on claude.ai pick the new version up on their next session (with "Sync automatically" on, or after "Check for updates").
