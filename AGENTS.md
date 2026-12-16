# rubstack

A Claude Code plugin, distributed through a git marketplace (this repo) and installed through the claude.ai account, so the same plugin loads on the user's machine and in Claude Code cloud sessions. There is no installer script and no build step.

**Everything must work in both places.** A cloud session is a fresh Linux container: no `~/.claude/CLAUDE.md`, no SSH keys, no Homebrew, `gh` unauthenticated, nothing in `$HOME` that the plugin did not create. So:

- There are no global rules injected into every session. A convention lives in the skill that applies it, or in `skills/_shared/` when several skills share it (`git-workflow.md`, `writing.md`, `principles/`).
- GitHub access goes through `skills/_shared/github-access.md`: `gh` when authenticated, GitHub MCP tools otherwise.
- Hooks are bash + `jq` + `python3` only, and every hook exits 0 unless it is deliberately blocking a tool call.
- Nothing macOS-only (launchd, `pbcopy`, `~/Library`); `tests/smoke.sh` enforces it.

**Doc store.** Skills keep product docs in `.rubstack/product/`, always tracked in git. Private repos store them as plain files and never use doctier; public repos encrypt them with doctier. `skills/_shared/doc-store.md` is the single place that decides the mode, sets it up and refreshes the AGENTS.md doc index; skills must not call doctier directly (`tests/smoke.sh` enforces it). In a cloud session the SessionStart hook decrypts a public repo's docs when `RUBSTACK_DOCTIER_KEY` (a dedicated, base64-encoded ed25519 key granted with `doctier grant`) is set on the environment. Projects still on the harness layout (`.harness/`) move with `/migrate-docs`.

**Code is the documentation.** Skills never write engineering docs: a feature's spec is its acceptance tests (`skills/_shared/acceptance-tests.md`), a constraint is a test, type or lint, and a decision's reason is the body of the commit that made it (`skills/_shared/git-workflow.md`), read back by `/why`. `.rubstack/` holds product intent only.

**Verification contract.** An `/implement` slice is done when the static checks pass and its acceptance tests pass with their marker removed; subagents run those tests but never boot the app. `/qa` drives the real app the way a user does.

**README.** It is the user-facing map: when a skill, hook or setup step is added, renamed or removed, update its line there in the same change.

**Tests.** `bash tests/smoke.sh` covers the manifests, skill structure and links, and every hook's behavior (doctier is stubbed). CI also runs ShellCheck.

## Release

Bump `version` in `.claude-plugin/plugin.json`, add a `CHANGELOG.md` entry, commit, tag `vX.Y.Z` (annotated), and push branch and tag. Accounts that added this repo as a marketplace on claude.ai pick the new version up on their next session (with "Sync automatically" on, or after "Check for updates").
