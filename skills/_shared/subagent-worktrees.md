# Subagents in their own worktree

For skills whose subagents write or run code at the same time. Each one works in its own git worktree, so they can't touch each other's files or yours.

- **The runtime isolates subagents** (Claude Code: `isolation: worktree`): use that.
- **It doesn't** (Codex): create one per subagent before launching it, `git worktree add .claude/worktrees/<name> -b <name>`, and tell the subagent its absolute path and to read, write and run commands only there.
- **No subagents, or fewer slots than you need:** do the work in batches, or one piece at a time yourself, with the same brief.

Either way:

- Worktrees go under `.claude/worktrees/`. Make sure it is gitignored first (`grep -qxF '.claude/worktrees/' .gitignore || echo '.claude/worktrees/' >> .gitignore`), so an interrupted run can't leave them for a later `git add`.
- A worktree starts from HEAD: commit whatever the subagent must see, or give it a patch to apply.
- Remove each one when its work is merged or reported: `git worktree remove <path>`, then `git branch -d <branch>`.
