---
name: next-step
description: Recommends the next rubstack skill to use by inspecting the repo, docs, git state, and recent work. Use when asking what to do next, which skill comes next, or when the workflow phase is unclear.
---

# Next Step

## Purpose

Recommend the most likely next rubstack skill, with a short explanation and confidence level. Do not carry out the recommended skill unless the user explicitly asks you to switch to it.

## What to inspect

Read the smallest set of sources that can explain the current project state:
- `AGENTS.md`
- `README.md`
- `.rubstack/product/` if it exists
- The acceptance tests ([acceptance-tests.md](../_shared/acceptance-tests.md)): which features are pending (marked) and which are done
- `git status`, recent commits, open branches and PRs
- package or build files that describe the current stack

If the repo has no `.rubstack/product/`, infer the phase from the codebase and README.

Feature status is read from the tests, not from any doc: a roadmap slug with no acceptance file is unplanned, a marked file is pending, an unmarked passing file is done. Run the acceptance suite if it's cheap; a failing test on an unmarked file is a regression.

## Recommendation rules

Prefer the lowest unfinished step in the rubstack workflow:
- No validated idea or target user -> `/ideate`
- Idea exists, but vision is missing -> `/product-plan`
- Vision exists, but the stack isn't set up or the roadmap's must-haves have no acceptance tests -> `/dev-plan`
- Architecture is unclear only for one risky choice -> `/prototype`
- The current phase has pending acceptance tests -> `/implement`
- Features went from pending to done and nobody has driven the real app since -> `/qa`
- Marked tests on features that are otherwise done (open QA failures), or a regression -> `/task` if small and contained, else `/dev-plan` then `/implement`
- Public docs or the roadmap lag the code -> `/update-docs`
- QA passed and docs are current, but the phase isn't released -> `/ship`
- Shipped product needs a meaningful new feature, behavior change, or extension (not a small tweak) -> `/evolve`
- Shipped product needs a small fix, tweak, micro-feature, refactor, or perf fix -> `/task`
- A risky or contested change is about to ship and nobody has tried to break it -> `/interrogate`
- A branch or PR needs review against the repo's conventions and its acceptance tests -> `/review-diff`
- Someone asks why the code is the way it is -> `/why`
- Existing docs are scattered or outside rubstack structure -> `/migrate-docs`
- `.rubstack/engineering/`, `.rubstack/adr/`, `.rubstack/qa/` or `.rubstack/product/CONTEXT.md` exists -> `/migrate-docs` to dissolve them into tests, checks and commits
- `.harness/` exists, or `.rubstack/` exists but isn't git-tracked, or a private repo still has `.doctier.yml` -> `/migrate-docs` to bring the doc store to the rubstack convention
- Context is fragmented and a fresh agent would struggle -> `/handoff`
- You need a broader map of the area before changing code -> `/zoom-out`
- Stable codebase with architectural friction — tight coupling, shallow modules, hard-to-test seams -> `/improve-codebase-architecture`

If multiple skills fit, choose the one that removes the biggest blocker first.

## Output format

Return:
1. Recommended skill
2. Why it is the best next step
3. Evidence that led to the recommendation
4. Confidence: high / medium / low
5. One fallback skill if the recommendation is uncertain

Keep the answer short and direct.

## Example

> **Recommended**: `/qa`
> **Why**: Phase 1's three features lost their expected-failure markers in the last `/implement` merge, and nobody has driven the real app since.
> **Evidence**: `tests/acceptance/` has no marked files for Phase 1 slugs; `git log` shows the `/implement` merge 8 commits ago and no QA commit after it.
> **Confidence**: high
> **Fallback**: `/implement` for Phase 2 if the user already checked the app by hand.
