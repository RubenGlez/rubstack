---
name: task
description: Make a small change to a shipped product — a bug fix, behavior tweak, micro-feature, refactor, or perf fix — as one verified slice whose acceptance tests change with the behavior. Use for day-to-day requests like "fix X", "change Y to do Z", or a single small feature that doesn't warrant a full phase of the workflow.
---

# Task

One small change, done end-to-end: classify, fix, verify, encode. No interview, no phase ceremony. The tests stay truthful because changing them is part of the change ([acceptance-tests.md](../_shared/acceptance-tests.md)).

## Step 1: Classify and scope

Restate the request in one sentence. Then classify:

- **Bug**: the product doesn't do what it should. The tests are right (or missing); the code is wrong.
- **Behavior change**: the tests assert one thing, the user now wants another.
- **Micro-feature**: new behavior, small enough that a planning interview would be ceremony.
- **Refactor** — structure changes, behavior stays identical.
- **Perf** — a measured slowness to improve against a baseline.

Find what's affected: the feature's acceptance file, its roadmap entry, `AGENTS.md`, and the code. If the current behavior looks deliberate, run [/why](../why/SKILL.md) on it before changing it.

**Escalate instead of proceeding** if any of these turn out true — recommend the right skill and stop:
- It's a meaningful new feature or behavior change that warrants a product conversation → `/product-plan` (one change)
- It needs an architectural decision the code and its history don't settle → `/dev-plan`
- It spans several features or layers in non-trivial ways → `/dev-plan` for the tests, then `/implement`
- It has security, auth, data-migration, or external-contract implications → surface the question to the user first

**Open the playbook.** Bug, Refactor and Perf each have a playbook that replaces Steps 2 and 3: [bug-fix](playbooks/bug-fix.md), [refactor](playbooks/refactor.md), [perf](playbooks/perf.md). Copy its steps verbatim into your task list before any task-specific items, and follow them in order. A step you skip stays in the list as `skip: <reason>`. Behavior change and Micro-feature use Steps 2 and 3 below. Every class continues with Step 4.

## Step 2: Fix as one vertical slice

Implement only this change, entry point through to storage:
- Match existing conventions and style, and the names in the domain types
- No refactors, no shared infrastructure, no adjacent improvements; mention unrelated dead code instead of deleting it, and remove only what your own change left unused
- Smallest change that solves it: no speculative options, abstractions or error handling for impossible cases ([subtract-before-you-add](../_shared/principles/subtract-before-you-add.md))
- If the request is ambiguous, name the interpretations and ask rather than picking one silently
- For a behavior change, change the acceptance test first, then the code until it passes

## Step 3: Verify

Batch size is one, so verify directly (the /implement-vs-/qa split doesn't apply here):
- Run static checks (typecheck, build, lint)
- Run the narrowest test that covers the change, then the acceptance suite. For a bug, write the failing test first
- Run [`acceptance-diff.sh`](../_shared/scripts/acceptance-diff.sh) against the base branch. A `WEAKENED` line is allowed only for a Behavior change, with the reason in the commit body
- Exercise the change where it runs if a runtime is available: Playwright MCP for web, Argent MCP for an iOS simulator or Android emulator, the shell for a CLI. Passing static checks is not a reason to skip this ([prove-it-works](../_shared/principles/prove-it-works.md))

Not verified → not done. Don't hand unverified changes back.

## Step 4: Encode the change

The tests are the spec, so the change isn't finished until they say what the product now does ([acceptance-tests.md](../_shared/acceptance-tests.md)):

- **Bug**: a test that failed before the fix and passes after, in the feature's acceptance file if a user could see the bug, next to the code otherwise.
- **Refactor** or **Perf**: no test changes. For Perf with a target, a test or CI step that fails over the new budget.
- **Behavior change**: the acceptance test now asserts the new behavior, keeping the Given/When/Then name. Its commit body says what changed and why (`Why: due dates now reset on duplication; users kept shipping stale ones`). This is the only class allowed to change an existing assertion.
- **Micro-feature**: a new acceptance file, or new tests in the closest feature's file, for what you just verified.
- A non-obvious choice gets a `Why:` body ([git-workflow.md](../_shared/git-workflow.md)).
- Touch `.rubstack/product/roadmap.md` only if the change alters something the roadmap states ([unlock them first](../_shared/doc-store.md#unlock-before-use) in a repo with `.doctier.yml`).
- If a README or other public doc describes the old behavior, update it ([writing.md](../_shared/writing.md)).

## Step 5: Report and recommend

Commit on a branch and open a PR per [../_shared/git-workflow.md](../_shared/git-workflow.md). Report: what changed (files), how it was verified, which tests were added or changed.

- User-visible change on a released product → "Run /ship for a patch release."
- Internal-only → done, nothing else needed.
- Found related problems along the way → list them; don't fix them in this task.
