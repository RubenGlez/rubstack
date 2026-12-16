---
name: review-diff
description: Two-axis review of the changes since a fixed point (commit, branch, tag, merge-base). Standards checks the diff against the repo's conventions and recording rules plus a code-smell baseline; Spec checks it against the acceptance tests of the features it claims to implement. Both run as parallel subagents and are reported side by side. Use when the user wants to review a branch, a PR, work in progress, or "review since X", and when /implement closes a phase.
---

# Review diff

Two separate questions about one diff:

- **Standards**: does the code follow this repo's documented conventions?
- **Spec**: does the code do what its feature's acceptance tests and roadmap entry ask, no more and no less, and are those tests still honest?

A change can pass one and fail the other, so they run in separate subagents and are never merged into one ranked list. This is a read-only review: it reports, it doesn't fix. For behavioral bugs, use [/interrogate](../interrogate/SKILL.md).

## Step 1: Pin the fixed point

Use what the user named. Otherwise use the merge base with the default branch. Resolve it (`git rev-parse <ref>`) and confirm `git diff <ref>...HEAD` is non-empty before spawning anything; a bad ref or empty diff stops here. Note the diff command and `git log <ref>..HEAD --oneline`.

## Step 2: Find the sources

**Spec**, in order: a path the user passed; the acceptance files ([acceptance-tests.md](../_shared/acceptance-tests.md)) whose slug matches the commit messages, branch name or touched files, at the fixed point and at HEAD (the reviewer compares them); their entries in `.rubstack/product/roadmap.md`; issue references in commit messages (`#123`). None found → the Spec axis reports "no spec available".

**Standards**: `AGENTS.md`, `CONTRIBUTING.md`, `CODING_STANDARDS.md`, and any other file that says how code here should be written; the domain types and the Vocabulary in `.rubstack/product/product.md` for names; the recording rules in [git-workflow.md](../_shared/git-workflow.md) and [writing.md](../_shared/writing.md). On top, always apply the smell baseline in [REFERENCE.md](REFERENCE.md). Repo standards override the baseline, and anything a linter or typechecker already enforces is skipped.

## Step 3: Spawn both reviewers in parallel

One message, two Agent calls (`subagent_type: general-purpose`), each with a fresh context and file paths rather than pasted files. Each gets the diff command, the commit list and its sources, plus its brief from [REFERENCE.md](REFERENCE.md). Tell both: read-only, don't edit files.


## Step 4: Report

Present the two reports under `## Standards` and `## Spec`, lightly cleaned, not merged or re-ranked. End with one line: findings per axis and the worst one within each axis. Don't name a single worst finding across both axes.

A weakened acceptance test, or one whose marker was removed while the behavior it names isn't there, is the most important output: it means a feature reads as done and isn't. When a calling skill says what to do with it (`/implement` reverts the feature), follow the caller. Run on its own, route findings: small and contained → `/task`; unclear criteria → `/evolve` or `/dev-plan`.

Example: `/review-diff main` on a branch that adds CSV export ends with "Standards: 2 findings, worst: possible Duplicated Code in `export.ts` and `report.ts`. Spec: 1 finding, worst: the test 'given an empty table, when exporting, then a header-only file downloads' lost its header assertion in `a1b2c3d`."
