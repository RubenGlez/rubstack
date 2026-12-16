# Changelog

## 0.2.0 — 2026-12-16

The code is the documentation. Following [pstack](https://github.com/cursor/plugins/tree/main/pstack), skills stop writing engineering docs: what can be checked becomes a check, and why lives in the commit that made the choice. Product intent stays in `.rubstack/product/`.

- **Breaking:** feature specs are acceptance tests, one file per feature in an `acceptance/` folder, with the runner's strict expected-failure marker while pending ([acceptance-tests.md](skills/_shared/acceptance-tests.md)). Status is read from the markers; there are no `Status:` lines, `features.md`, `architecture.md`, `implementation-plan.md`, ADRs, `qa/report.md` or `CONTEXT.md` any more.
- `/dev-plan` encodes the plan as code: the stack with its gates (typecheck, lint, test runner, CI, a check per constraint), domain types, and pending acceptance tests per must-have, with the decisions in commit bodies.
- `/implement` subagents make their feature's acceptance tests pass and remove the marker; they now run those tests. `/qa` runs the suite, drives the real app, and turns every failure it finds into a test (marked if not fixed now). No QA report.
- `/review-diff` flags weakened acceptance tests, markers removed without the behavior, and non-obvious commits without a `Why:` body. `/task` and `/prototype` record their changes as tests and commit bodies.
- New `/why`: answers why the code is the way it is from commits, PRs, issues and checks.
- Commits that make a non-obvious choice carry a `Why:` paragraph, and PR bodies gain a `## Why` section.
- `/product-plan` writes the domain vocabulary into `product.md` and phases with feature slugs into `roadmap.md`. `/update-docs` keeps README, CHANGELOG and the roadmap current and cuts `AGENTS.md` to what no check can say.
- `/migrate-docs` dissolves existing engineering docs: specs into acceptance tests (each run before deciding its marker), architecture notes and ADRs into checks plus a commit body per ADR, the implementation plan into roadmap phases, the QA report into marked tests, `CONTEXT.md` into the product vocabulary.
- The SessionStart status shows features done and pending from the acceptance tests and flags pre-0.2.0 engineering docs.
- Smoke tests now enforce that no skill names the dissolved docs, that every skill has a README row, and that skills calling `gh` go through `github-access.md`.

## 0.1.3 — 2026-11-27

- `/metrics` reads what users say: a new "User voice" step (Step 5) counts in-app survey and feedback responses per product since the last read (choice distributions, "ticked everything" and single-pick counts, segment splits, the shown → opened → submitted funnel, paraphrased free-text themes), drops test answers, and compares against the previous read. It counts the app's own capture event when the config names one, since the analytics tool's survey view can hold fewer rows. Only counts and paraphrased themes are stored, and survey demand can back a bet's rationale but never be its metric. It also reads a per-product feedback mailbox through the Gmail connector when the config sets `feedback_email`, and reports each channel separately. The dashboard gets a "Voz del usuario" section per product. Later steps are renumbered.
- `/metrics` config takes an optional per-product `posthog` block (project, app filter, dashboards, sources of truth, exclusions, past reads) and a `queued_bets` list of ideas held until the product's live bet settles. PostHog is read through its MCP server when connected, the browser otherwise.
- `collect.py --init` keeps config keys it does not own, per product and at the top level, instead of dropping them, and a same-day collector rerun keeps the snapshot's user-voice read.

## 0.1.2 — 2026-11-08

- The dangerous-git hook checks force-push flags and `+refspec` per shell segment, so a flag from another command in the chain (`rm -f x && git push`) no longer blocks an ordinary push. A force push anywhere in a chain is still blocked.

## 0.1.1 — 2026-11-08

- `/metrics` state moves from this repo's `metrics-data` branch, now deleted, to the database of a private Artifact titled "rubstack metrics", so rubstack can be public. The skill pulls it to `~/.rubstack/metrics` (`state/`, `snapshots/`) and pushes changes back with ArtifactData; `weekly.sh` only runs the collector, and `collect.py` reads `state/config.json`. The weekly Routine's prompt has to do the pull and push.
- The smoke test's key-permission check runs on macOS as well as Linux.

## 0.1.0 — 2026-11-08

First version, derived from the [harness](https://github.com/RubenGlez/harness) plugin (v0.3.2) and reshaped to run the same way locally and in Claude Code cloud sessions.

- Claude Code only: Codex and OpenCode support, the installer/updater scripts, and the status line are gone. The plugin is installed through the claude.ai account.
- Project docs move from `.harness/` to `.rubstack/`; `/migrate-docs` moves existing projects.
- No global rules file: harness's `rules.md` is split into the skills that apply each rule (`_shared/git-workflow.md`, `_shared/writing.md`, `/task`, `/implement`, `/dev-plan`, `/qa`). Rules no skill applies are dropped.
- doctier is for public repos only: private repos keep `.rubstack/` as plain files, with no setup, and `/migrate-docs` drops doctier from private repos that still use it.
- Cloud sessions can read encrypted docs in public repos: the SessionStart hook installs doctier and unlocks `.rubstack/` with a dedicated key from `RUBSTACK_DOCTIER_KEY`.
- Skills that used `gh` fall back to GitHub MCP tools when `gh` is not authenticated.
- `/metrics` state moves from `~/.harness/metrics` to the `metrics-data` branch, and weekly collection runs as a cloud Routine (`skills/metrics/scripts/weekly.sh`) instead of a macOS launchd job. Cloud runs skip GitHub sources.
