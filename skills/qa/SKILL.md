---
name: qa
description: Run the suite and drive the real app like a user; every failure becomes a test.
disable-model-invocation: true
---

# QA

## Core principle

Tests verify behavior through public interfaces, not implementation details. Code can be refactored entirely; tests should not break unless behavior changes. If a test breaks when you rename an internal function but the user-facing behavior is unchanged, the test was wrong.

When writing test steps or evaluating failures, always ask: "Is this testing what the user experiences, or what the code looks like inside?"

## Step 1: Read the context

Read:
- The acceptance tests ([acceptance-tests.md](../_shared/acceptance-tests.md)): every unmarked file in `acceptance/` is a feature that claims to be done
- The product docs below; [unlock them first](../_shared/doc-store.md#unlock-before-use) in a repo with `.doctier.yml`
- `.rubstack/product/roadmap.md`: which features the phase covers
- `.rubstack/product/ux.md`: the core user workflows to walk end-to-end
- `AGENTS.md` and `README.md`: how to install and run the project
- `package.json` / `pyproject.toml` / `Makefile` / `go.mod`: the test and run commands

Determine:
- **Project type**: web app, CLI, REST API, library, mobile
- **How to start the app**: the exact command(s)
- **What testing tools are available**: existing test suite, Playwright MCP, shell

## Step 2: Build a feedback loop

Before driving anything, pick the fastest, most deterministic way to observe each feature in the real app. A good feedback loop is fast (seconds, not minutes), deterministic (same result every run), and sharp (clearly signals pass or fail).

Work through this list in order; use the first approach that fits:

1. **The acceptance test itself**: if it drives the real surface, run it against the real build, not a test double.
2. **curl / HTTP script** — for API features, a one-liner that hits the endpoint and checks the response
3. **CLI with fixtures** — for CLI features, run the command with a known input and diff the output
4. **Headless browser** — for web features, Playwright with the shortest possible script
5. **Minimal harness** — write a 10-line script that exercises the specific behavior in isolation

For each feature, decide which approach gives the clearest signal before proceeding to Step 3.

If a check is flaky (non-deterministic), it is not passing. Investigate the source of flakiness — it is almost always a real bug or missing synchronisation, not noise to ignore.

## Step 3: Run the whole suite

Run every test, acceptance included (`npm test`, `pytest`, `go test ./...`, `cargo test`, ..., and the server's runner if the project has one). Record total, passing, failing and still-marked per feature. A failing acceptance test on a feature with no marker is a regression: it goes to Step 5 first.

A green suite is where this skill starts, not where it ends. The tests only check what someone thought to write down.

## Step 4: Drive the real app

Boot the app the way a user gets it (the real start command, a fresh data dir, the real build) and walk each done feature's flow from `ux.md`. Then go off the script: the inputs, orders and states the tests don't try (empty, huge, repeated, interrupted, offline, a second tab, back button, bad input).

Run the end-to-end acceptance flows (`acceptance/` under `.maestro/`, `e2e/` or the project's equivalent) against this real app, marked ones included. A marked flow that now passes is done: remove its marker, the only change to the file. A flow without a marker that fails is a regression for Step 5. You are the only one who removes these markers ([acceptance-tests.md](../_shared/acceptance-tests.md#pending-done-blocked)).

Each feature's acceptance test names are the minimum to see working with your own eyes; check that what the test asserts is what a user actually sees, since a test can pass against a surface the user never reaches.

**Web app — use Playwright:**
- Start the app
- Walk through the user flow from `.rubstack/product/ux.md` relevant to this feature
- Verify behavior through the UI, not by inspecting internal state or database records directly
- Check the empty states, error states and validation messages, including the ones no test names

**Mobile app — use Argent MCP:**
- Run the app on an iOS simulator or Android emulator
- Walk through the user flow and verify behavior through the UI, as for the web

**CLI — use shell:**
- Run the commands with the inputs a user would give, and the ones they shouldn't
- Verify stdout/stderr matches expected output for both happy path and error paths
- Do not test by reading internal files the user wouldn't access

**REST API — use shell / curl:**
- Make requests to each endpoint the feature exposes
- Verify status codes, response shapes, and error responses through the API surface only
- Do not verify by querying the database directly unless the feature's acceptance criterion explicitly requires it

**Library — write and run a usage script:**
- Exercise each public API the feature exposes through its public interface
- Do not call private methods or inspect internal state

Record each check as ✅ or ❌ with a one-line note on what you observed, and keep the evidence (screenshot, transcript, response body) for the PR.

**Adversarial pass for risky features.** Acceptance criteria only cover the paths someone thought of. For features that touch auth, payments, data migration, concurrency or external contracts, or that the user flags as contested, read [interrogate](../interrogate/SKILL.md) and follow it, scoped to that feature's commits. Each verified finding becomes a ❌ for Step 5; skip this for everything else.

## Step 5: Encode every failure, fix the simple ones

Every ❌ becomes a test first: add it to the feature's acceptance file, named as the Given/When/Then of what should have happened, and watch it fail ([acceptance-tests.md](../_shared/acceptance-tests.md)). A failure that only shows up in the real app (a missing build step, a config the tests stub) gets the cheapest check that catches it: a smoke test that boots the real build, a CI step. When the same kind of failure shows up twice, fix the class with a type or lint ([encode-lessons-in-structure](../_shared/principles/encode-lessons-in-structure.md)).

Then fix it if ALL of these hold:
- The fix touches fewer than ~30 lines in one or two files
- The cause is clear (wrong condition, missing null check, typo, off-by-one)

Re-run the new test and the whole suite to confirm. Anything else stays open: leave its new test marked with the expected-failure marker, so the open issue lives in code and the suite stays green.

**Never fix a failure by weakening, skipping or deleting a test.**

## Step 6: Commit and report

There is no QA report file. Commit the new tests and fixes on a branch with a `Why:` body naming what QA found ([git-workflow.md](../_shared/git-workflow.md)), and put the run in the PR body's `## Evidence`: per feature, what you drove and what you saw, with screenshots or transcripts. The open issues are the tests you left marked; list them by test name.

If several failures share one root cause (a missing abstraction, a seam nobody owns, an untested boundary), say so in the PR's `## Why` and recommend `/improve-codebase-architecture` on it.

## Step 7: Recommend next step

Route each open failure by size:

- **Small and contained** (one feature, clear cause, no design decision): "Run /task to fix [test name]." Re-run /qa after.
- **Cross-cutting or needs design** (spans features, missing abstraction, the criterion itself is in question): "Re-plan [feature] via /dev-plan (or /product-plan first if the behavior itself is in question), then /implement it." Don't hand a vague failure straight to /implement: it will guess.
- An open failure never reaches /ship silently: shipping with marked tests on a done feature is a decision /ship makes you take.

Then:

- **Everything passed**: "QA passed. Run /ship."
- **Failures fixed, none open**: "Fixed [N] failures. Run /qa again to confirm."
