# Acceptance tests

A feature's spec is its acceptance tests. There is no spec document: what a feature must do is what its tests assert, and whether it is done is whether they pass. Every skill that plans, builds, checks or changes a feature follows this file.

## Where they live

One file per feature, named after the feature's slug in `.rubstack/product/roadmap.md`, in an `acceptance/` folder inside the project's test tree: `tests/acceptance/csv-export.spec.ts`, `tests/acceptance/test_csv_export.py`, `e2e/acceptance/csv-export.spec.ts`. Use the project's test runner. A project with none gets one when `/dev-plan` sets up the stack.

The file has no prose header. The roadmap entry says why the feature exists; the tests say what it does.

## What a test looks like

- One test per criterion, named as the criterion: `given an empty table, when exporting, then a header-only file downloads`.
- Drive the public surface the user touches: the CLI, the HTTP API, the UI through a browser driver, the library's exported API. Never internal functions, private state or the database directly, unless the criterion is about that state.
- Assert only the observable outcome in the "then". Setup is the "given", the action the "when".
- Edge cases and error states are criteria too: give each its own test.

## Pending, done, blocked

Status is read from the tests, never written down:

| Status | In the code |
|---|---|
| **pending** | The tests exist and carry the runner's expected-failure marker |
| **done** | No marker, and the tests pass |
| **blocked** | Still marked, and the reason is in the PR or issue that tried it |

Use a strict expected-failure marker, which runs the test and fails the suite once the test starts passing, so a finished feature can't stay marked: `test.fail()` (Playwright), `test.failing` (Jest), `test.fails` (Vitest), `@pytest.mark.xfail(strict=True)` (pytest). A runner with no strict marker uses its skip marker (`t.Skip`, `#[ignore]`, `it.skip`) with the reason `pending`. The suite stays green while features are pending, so CI can gate on it from day one.

To list pending features: `grep -rlE 'test\.fail\(|\.failing\(|\.fails\(|xfail|#\[ignore|\.skip\(|t\.Skip\(' <test tree>/acceptance`. [`scripts/acceptance-lib.sh`](scripts/acceptance-lib.sh) holds the same pattern for the SessionStart status and `acceptance-diff.sh`.

## Rules for whoever touches them

- **Never weaken a test to make it pass.** Changing an assertion, deleting a test or loosening a "then" is a behavior change: only `/task` (behavior change), `/product-plan` + `/dev-plan`, or an explicit user decision may do it, and the commit body says why. [`scripts/acceptance-diff.sh <base>`](scripts/acceptance-diff.sh) flags every removed or changed code line since a base ref (comments and markers aside) and exits 1 when there is one.
- **Implementing a feature** means making its tests pass and removing the marker, nothing else in the test file.
- **A failure found outside the tests** (in `/qa`, a bug report, a review) becomes a new test in the feature's file before or with the fix. If it isn't fixed now, it lands marked, so the backlog lives in code.
- **Unit and integration tests** stay wherever the project keeps them. Only the user-facing criteria live in `acceptance/`.
