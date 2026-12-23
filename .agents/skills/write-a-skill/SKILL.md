---
name: write-a-skill
description: Create or change a rubstack skill in this repo. Use when adding, renaming or rewriting a skill under skills/.
---

# Write a rubstack skill

This skill lives in the rubstack repo, not in the plugin: only people working on rubstack need it. For general skill-writing guidance (structure, descriptions, progressive disclosure, evals), use the built-in `skill-creator`; this file adds only what is particular to rubstack.

A skill lives in `skills/<name>/SKILL.md`, with `REFERENCE.md` for templates and rare branches, and `scripts/` for anything deterministic. To load a new one, run `/reload-plugins` in `claude --plugin-dir .`, or `codex plugin add rubstack@rubstack` and a new session in Codex.

## Decide before drafting

- **Should it be a skill at all?** A rule that can be checked is a script or smoke test, not a skill ([encode-lessons-in-structure](../../../skills/_shared/principles/encode-lessons-in-structure.md)). `acceptance-diff.sh` replaced a skill that way. The plugin ships no hooks.
- **Who fires it.** Default to user-invoked: `disable-model-invocation: true`, the same for Codex in `agents/openai.yaml` (`policy.allow_implicit_invocation: false`), and a one-line, human-facing description. The plugin loads in every session of the account, in every repo, so a model-invoked description costs context everywhere. Model-invoked is for skills the agent should reach on its own mid-task from the user's ordinary words (`/task`, `/why`); then the description carries the triggers ("Use when...").
- **How other skills reach it.** A skill that needs a user-invoked one reads it by path and follows it (for example, `/qa` says "read interrogate's SKILL.md by its relative path and follow it"), never by invoking it. Telling the user "Run /x" is for the next step.
- **Workflow or standalone.** A workflow skill sits in `ideate → product-plan → dev-plan → implement → qa → ship` and ends by recommending the next one. A standalone skill just reports.

## Conventions

- Works in Claude Code and Codex: say what to do ("launch a subagent", "ask the user"), not the name of one agent's tool. Subagents that write code follow [subagent-worktrees.md](../../../skills/_shared/subagent-worktrees.md).
- Works locally and in a cloud session: no macOS-only commands, nothing under `$HOME` the plugin didn't create, and `gh` through [github-access.md](../../../skills/_shared/github-access.md).
- Project state: product intent in `.rubstack/product/` through [doc-store.md](../../../skills/_shared/doc-store.md); feature specs and status in acceptance tests ([acceptance-tests.md](../../../skills/_shared/acceptance-tests.md)); decisions in commit bodies ([git-workflow.md](../../../skills/_shared/git-workflow.md)). A skill never writes an engineering doc.
- Subagents get file paths, not file contents, and the main thread keeps only their summary ([guard-the-context-window](../../../skills/_shared/principles/guard-the-context-window.md)).
- Prose per [writing.md](../../../skills/_shared/writing.md). Every step ends on something checkable.

## Done

- The README has the skill's row (`tests/smoke.sh` fails otherwise) and the CHANGELOG entry mentions it.
- The name doesn't collide with a built-in command or a common plugin's skill (`/code-review`, `/review`, `/init`, `/simplify`, `/plan`).
- `bash tests/smoke.sh` passes.
