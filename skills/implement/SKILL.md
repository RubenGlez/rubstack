---
name: implement
description: Classify the current phase's pending features as autonomous or human-approval-required, then implement them as parallel vertical slices — one subagent per feature, each making its pending acceptance tests pass. Use after dev-plan (and optionally prototype) has written the pending acceptance tests.
---

# Implement

A feature's spec is its acceptance tests ([acceptance-tests.md](../_shared/acceptance-tests.md)). Implementing it means making them pass and removing their marker. Status is never written down: it is read from the tests.

## Step 1: Read the context

Subagents start with no conversation context but have full repo access. Your job is to orient them with pointers, not to transcribe files into their prompts.

- `.rubstack/product/roadmap.md`: the phases and each must-have's slug. The current phase is the lowest one with a pending feature.
- The acceptance tests: `[test tree]/acceptance/<slug>.*` for each feature in the phase. Pending = still marked.
- `.rubstack/product/product.md` (Vocabulary) and the domain types in code: the names to use.
- `AGENTS.md`, the manifests, and the static checks and test commands the project gates on.
- Recent history (`git log`), and [/why](../why/SKILL.md) on anything a slice will change that looks deliberate.

Build a dependency map: which pending features in the phase need another one first (a shared entity, an endpoint another feature calls)?

## Step 2: Classify features as HITL or AFK

**AFK** (autonomous): ALL must be true:
- The feature has an acceptance file whose tests cover its roadmap entry
- The stack and data shapes it needs exist in code
- No security, authentication or authorisation decision remains open
- No irreversible data migration with loss risk
- No external contract that downstream consumers depend on changes

**HITL** (needs a human first): ANY one is enough:
- A roadmap must-have with no acceptance file, or tests that leave its main behavior unasserted
- An architectural choice the code and its history don't settle
- Security, auth or data-loss risk
- An external contract change (public API, a schema other systems use)

For each HITL feature, state the specific question that blocks it.

## Step 3: Confirm scope with the user

Present the phase, the AFK features (parallel), the HITL features with their question, and any ordering inside the AFK batch.

> "Phase 1 — Foundation:
> - **AFK (parallel)**: user-authentication, project-creation
> - **HITL — blocked**: database-schema → the tests delete a project and expect it gone, but the roadmap says deleted projects are restorable for 30 days. Soft or hard delete?
>
> I'll implement the AFK features in parallel. database-schema needs your answer first. Proceed?"

Wait for confirmation and for answers to the blocking questions.

**Encode every answer before implementing.** An answer left in chat never reaches the subagent and is re-asked next session. Turn it into code in your own checkout: a missing or vague criterion becomes a test (marked pending) in the feature's acceptance file; an architectural or security choice becomes a type, lint or test where it can, and the reason goes in the commit body. Commit (`test: encode HITL resolutions` with a `Why:` body) before Step 4: worktrees are created from HEAD.

## Step 4: Implement as vertical slices

Each subagent implements ONE feature end-to-end, from the user-facing entry point (UI, CLI command, API endpoint) to storage, and only what this feature needs at each layer. Each feature is demoable the moment its agent finishes.

Subagent worktrees go under `.claude/worktrees/`. Before spawning, make sure that path is gitignored (`grep -qxF '.claude/worktrees/' .gitignore || echo '.claude/worktrees/' >> .gitignore`) so an interrupted run can't leave worktrees for a later `git add`.

Spawn one subagent per AFK feature with the prompt in [REFERENCE.md](REFERENCE.md). Blocking features go first, sequentially; the rest run in parallel.

## Step 5: Merge

Run the phase on a feature branch, never the default branch, and publish it as a PR per [git-workflow.md](../_shared/git-workflow.md) once Step 7 is done.

Merge one branch at a time so each conflict is attributable: `git merge <worktree-branch> --no-edit`.

**If a merge conflicts**, resolve it so both features' intent survives; never drop a sibling's change to make the conflict go away. A shared list or registry (routes, exports, schema fields) keeps both additions. The same line changed two ways is settled by both features' acceptance tests: the merged code must pass both. If you can't resolve it confidently, `git merge --abort` and leave that feature blocked with the conflict as the reason.

## Step 6: Integration check

Each slice passed alone; the merged tree hasn't been run. Run the static checks and the whole test suite on it.

- Green → continue.
- A merge broke something the slices didn't (a duplicate symbol, a type mismatch across the seam, a missing import, a sibling's acceptance test) → fix it minimally, at the seam. Don't redesign a feature here.
- The breakage needs real design work → revert that feature's merge, leaving its tests marked, and report it blocked.

Then check that no slice bought its pass by weakening a test: run [`acceptance-diff.sh`](../_shared/scripts/acceptance-diff.sh) with the commit you were on before Step 5's first merge (`bash <path to this skill>/../_shared/scripts/acceptance-diff.sh <base>`). Any `WEAKENED` line means that feature isn't done: revert its merge. For each `DONE` line, read the file and confirm its tests drive the real surface, not a stub or an internal; if one doesn't, revert that merge too. For a second opinion on the code itself, the built-in `/code-review` reads the diff for bugs and broken AGENTS.md rules; its findings don't block, list them in Step 8.

Booting the real app and walking the user's flows stays with `/qa`.

## Step 7: Clean up worktrees

There is nothing to write back: a done feature is one whose marker is gone and whose tests pass, and a blocked one still carries its marker. Remove every worktree and merged branch:

```bash
git worktree remove .claude/worktrees/<agent-id>   # repeat for each
git branch -d <worktree-branch>                    # merged branches only
```

Keep the branch of a blocked or aborted feature: deleting it needs `git branch -D`, which the block-dangerous-git hook stops, and would strand the work. Name it in the report.

## Step 8: User docs and report

If the phase changed what a user sees, does or installs, update the README or other user docs in the same PR ([writing.md](../_shared/writing.md)); you write them, not the subagents, so parallel slices can't collide there.

Write the report as the PR body's `## Why` and `## Evidence`, and show it to the user:

- Every feature: done or blocked, and the files it touched
- Blocked: the exact reason (unclear criterion, merge conflict, integration failure, review finding) and what would unblock it
- Seam fixes from the integration check
- `/code-review` findings, if you ran it, as follow-ups

Recommend: all AFK done → "Run /qa to verify Phase [N] on the real app." HITL pending → "Answer [question] to unblock [feature]." Blocked → "Resolve the blockers above first."
