# Acceptance tests

A feature's spec is its acceptance tests. There is no spec document: what a feature must do is what its tests assert, and whether it is done is whether they pass. Every skill that plans, builds, checks or changes a feature follows this file.

## Where they live

A feature's tests are named after its slug in `.rubstack/product/roadmap.md` and sit in an `acceptance/` folder. Each criterion goes in the runner that can check it, so one feature may have a file in more than one runner:

| The criterion is about | Runner and file |
|---|---|
| What the code does through a surface the test runner reaches (CLI, HTTP, exported API, a component, a hook) | The project's test runner: `tests/acceptance/csv-export.spec.ts`, `tests/acceptance/test_csv_export.py` |
| The server: database rules, policies, functions | The server's runner: `supabase/tests/acceptance/csv-export.sql` (pgTAP), `supabase/functions/tests/acceptance/csv-export.test.ts` (Deno) |
| What only the running app shows: gestures, camera, native sheets, notifications, a real build | An end-to-end flow: `.maestro/acceptance/csv-export.yaml` (Maestro, mobile), `e2e/acceptance/csv-export.spec.ts` (Playwright, web) |

A runner whose file holds a single test, as a Maestro flow does, takes one file per criterion: `.maestro/acceptance/csv-export.empty-table.yaml`, with the criterion in the flow's `name:`. Everything before the first dot is the slug, so every file counts for the feature.

Never park a criterion as a stub in a runner that can't check it (a test whose body only says what to verify elsewhere): it reads as pending forever and hides whether the feature works. A project missing the runner a criterion needs gets it when `/dev-plan` sets up the stack.

The files have no prose header. The roadmap entry says why the feature exists; the tests say what it does.

## What a test looks like

- One test per criterion, named as the criterion: `given an empty table, when exporting, then a header-only file downloads`.
- Drive the public surface the user touches: the CLI, the HTTP API, the UI through a browser driver, the library's exported API. Never internal functions, private state or the database directly, unless the criterion is about that state.
- Assert only the observable outcome in the "then". Setup is the "given", the action the "when".
- Edge cases and error states are criteria too: give each its own test.

## Pending, done, blocked

Status is read from the tests, never written down, per feature: a feature is pending while any of its files carries a marker, and done when none does.

| Status | In the code |
|---|---|
| **pending** | The tests exist and carry the runner's expected-failure marker |
| **done** | No marker, and the tests pass |
| **blocked** | Still marked, and the reason is in the PR or issue that tried it |

Use a strict expected-failure marker, which runs the test and fails the suite once the test starts passing, so a finished feature can't stay marked: `test.fail()` (Playwright), `test.failing` (Jest), `test.fails` (Vitest), `@pytest.mark.xfail(strict=True)` (pytest). A runner with no strict marker uses its own way to set a test aside, with the reason `pending`:

| Runner | Pending marker |
|---|---|
| Go, Rust, Mocha, node:test | `t.Skip("pending")`, `#[ignore]`, `it.skip`, `test.skip` |
| pgTAP | `SELECT todo_start('pending');` … `SELECT todo_end();` around the tests |
| Deno | `ignore: true` in the test's options |
| Maestro | `tags: [pending]` in the flow header; CI runs flows with `--exclude-tags pending` |

The suite stays green while features are pending, so CI can gate on it from day one.

**Who removes a marker.** Whoever ran the test and saw it pass. The project's test runner and the server's runner run in CI and in `/implement`. An end-to-end flow that CI can't run (no simulator, no deployed build) is run by `/qa` against the real app, and only `/qa` removes its marker.

To list pending files: `grep -rlE 'test\.fail\(|\.failing\(|\.fails\(|xfail|#\[ignore|\.skip\(|t\.Skip\(|todo_start\(|ignore: *true|tags: *\[ *pending *\]' $(git ls-files | grep -E '(^|/)acceptance/[^/]+$')`. [`scripts/acceptance-lib.sh`](scripts/acceptance-lib.sh) holds the same pattern for the SessionStart status and `acceptance-diff.sh`.

## Rules for whoever touches them

- **Never weaken a test to make it pass.** Changing an assertion, deleting a test or loosening a "then" is a behavior change: only `/task` (behavior change), `/product-plan` + `/dev-plan`, or an explicit user decision may do it, and the commit body says why. [`scripts/acceptance-diff.sh <base>`](scripts/acceptance-diff.sh) flags every removed or changed code line since a base ref (comments and markers aside) and exits 1 when there is one.
- **Moving a criterion to the runner that can check it** keeps its name word for word (the test name, the flow's `name:`, the pgTAP assertion's description): `acceptance-diff.sh` then reports the old test as MOVED, not WEAKENED. A criterion already covered by an existing test under another name still shows as WEAKENED, and the PR says which test covers it.
- **Implementing a feature** means making its tests pass and removing the marker, nothing else in the test file.
- **A failure found outside the tests** (in `/qa`, a bug report, a review) becomes a new test in the feature's file before or with the fix. If it isn't fixed now, it lands marked, so the backlog lives in code.
- **Unit and integration tests** stay wherever the project keeps them. Only the user-facing criteria live in `acceptance/`.
