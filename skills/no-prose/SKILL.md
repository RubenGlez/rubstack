---
name: no-prose
description: Cut agent-facing prose (AGENTS.md, rules files, architecture notes) down to what no check can enforce.
disable-model-invocation: true
---

# No prose

Every line written for agents is read on every task and enforces nothing. This skill turns what can be enforced into checks and deletes the rest unless it is a judgment call. After [pstack's `no-prose`](https://github.com/cursor/plugins/tree/main/pstack/skills/no-prose).

## 1. Inventory

Scope: what the user named, else every file written for agents: `AGENTS.md`, `CLAUDE.md`, rules files, agent-facing sections of `CONTRIBUTING.md`, and any architecture or spec doc. Note each file's size before you start.

An engineering doc (architecture notes, ADRs, specs, QA reports) isn't trimmed here: dissolve it with `/migrate-docs`.

## 2. Sort every claim

- **Restates the code, a manifest or an existing check** → delete it.
- **Could be enforced** (a naming rule, a banned import, a layering rule, "always run X before Y") → encode it as a lint, type, test, hook or CI step whose failure names the rule. Prove it fails on a deliberate violation, revert the violation, then delete the prose. Never keep both ([encode-lessons-in-structure](../_shared/principles/encode-lessons-in-structure.md)).
- **Needs judgment and has no check** (a human decision, an external setup assumption, a workflow convention) → keep it, as short as it can be.

Never delete an operational, security or policy rule on the strength of a check you haven't written and run.

`CLAUDE.md` contains exactly `@AGENTS.md`.

## 3. Commit and report

One commit per new check, with a `Why:` body naming the rule it replaces ([git-workflow.md](../_shared/git-workflow.md)), then one for the deleted prose. Work on a branch.

Report each file's size before and after, every check added with the rule it enforces, every line deleted as restating something, and every line kept as a judgment call.
