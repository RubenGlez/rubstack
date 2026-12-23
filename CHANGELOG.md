# Changelog

## 0.4.0 — 2026-12-23

**Breaking: the plugin ships no hooks.** Nothing runs on its own in your sessions any more; each rule moved to the skill that applies it.

- Git commands that throw work away are a rule in [git-workflow.md](skills/_shared/git-workflow.md) for the skills that commit. Nothing blocks them outside those skills.
- `/prototype` gitignores `_prototype-*` and `_spike/` before writing the first file.
- `/dev-plan` adds the `DESIGN.md` lint to the project's own lint step.
- Encrypted `.rubstack/` docs are unlocked by the skill that needs them, with `doctier-unlock.sh` ([doc-store.md](skills/_shared/doc-store.md)). In the cloud it writes `RUBSTACK_DOCTIER_KEY` to `~/.ssh/id_ed25519` when no key is there.
- The session-start status (features done and pending, next skill) is gone: each workflow skill already names the next one.

**Works in Codex too.** Install it with `codex plugin marketplace add RubenGlez/rubstack` and `codex plugin add rubstack@rubstack`, and call skills with `$`.

- Manual skills are manual in Codex as well (`agents/openai.yaml`).
- Skills no longer name Claude Code's tools. Where the agent can't isolate a subagent, `/implement` and `/interrogate` create its worktree with git ([subagent-worktrees.md](skills/_shared/subagent-worktrees.md)).
- `/metrics` stays Claude Code only, because its state lives in a Claude Artifact, and says so.
- The repo's `write-a-skill` moved to `.agents/skills`, linked from `.claude/skills`.

## 0.3.1 — 2026-12-17

- `acceptance-diff.sh` reports a pending test that moved to the runner that can check it as MOVED, not WEAKENED, when its criterion's name is in another acceptance file. A file whose criteria all moved is MOVED too, whatever the runner it leaves (a test, a Maestro flow, a pgTAP assertion). Only a declared name counts: a test's name, a Deno or Maestro `name:`, or a pgTAP description. Its lines leave the comparison only when they are plainly a stub (no check in them) or a pgTAP assertion alone on its lines; anything else stays compared, so an unclear case errs toward WEAKENED. A criterion that vanished, or is covered under another name, still shows as WEAKENED, and pgTAP's `plan(n)` count is no longer compared.
- Test names with an escaped quote (`'the account\'s limit'`) are read whole, so a marker on them is tracked to the right test.
- A Maestro flow holds one test, so a feature takes one flow per criterion: `.maestro/acceptance/<slug>.<criterion>.yaml` ([acceptance-tests.md](skills/_shared/acceptance-tests.md)).

## 0.3.0 — 2026-12-16

Each acceptance criterion lives in the runner that can check it, so a feature whose criteria span the app, the server and the device can be done.

- A feature may have an acceptance file per runner: the test runner, the server's (pgTAP, Deno) and an end-to-end flow (Maestro, Playwright). Status is per feature: pending while any of its files is marked ([acceptance-tests.md](skills/_shared/acceptance-tests.md)).
- Pending markers for runners without a strict one: pgTAP `todo_start('pending')`, Deno `ignore: true`, Maestro `tags: [pending]`. `acceptance-diff.sh` treats removing them as DONE.
- Only `/qa` removes the marker from an end-to-end flow, after it passes on the real app; `/implement` puts back any a slice removed.
- `/dev-plan` and `/migrate-docs` put each criterion in its runner and never park it as a stub in one that can't check it, which left migrated mobile apps showing every feature pending.

## 0.2.1 — 2026-12-16

- Cloud sessions in public repos install doctier again: the SessionStart hook reads the latest release from the git tag list, because the session proxy refuses the GitHub API call the installer used, which left `.rubstack/` encrypted.
- The session status flags only the docs rubstack wrote before 0.2.0 (`features.md` or harness-era `features/`, `architecture.md`, `implementation-plan.md`, `adr/`, `qa/report.md`, `CONTEXT.md`), not every file under `engineering/` or `qa/`, so a runbook or QA accounts file kept on purpose no longer asks for `/migrate-docs` at every session.

## 0.2.0 — 2026-12-16

The code is the documentation, and the plugin gets smaller. Following [pstack](https://github.com/cursor/plugins/tree/main/pstack), skills stop writing engineering docs: what can be checked becomes a check or a script, and why lives in the commit that made the choice. Product intent stays in `.rubstack/product/`.

**Breaking: where knowledge lives**

- Feature specs are acceptance tests, one file per feature in an `acceptance/` folder, with the runner's strict expected-failure marker while pending ([acceptance-tests.md](skills/_shared/acceptance-tests.md)). Status is read from the markers. There are no `Status:` lines, `features.md`, `architecture.md`, `implementation-plan.md`, ADRs, `qa/report.md` or `CONTEXT.md` any more.
- Commits that make a non-obvious choice carry a `Why:` paragraph, and PR bodies gain a `## Why` section. New `/why` reads decisions back from commits, PRs, issues and checks.
- `/dev-plan` encodes the plan as code: the stack with its gates (typecheck, lint, test runner, CI, a check per constraint), domain types, and pending acceptance tests per must-have.
- `/implement` subagents make their feature's acceptance tests pass and remove the marker; they now run those tests. `/qa` runs the suite, drives the real app, and turns every failure into a test. No QA report.
- `/product-plan` writes the vocabulary into `product.md` and phases with feature slugs into `roadmap.md`. AGENTS.md points at `.rubstack/product/` with one static line; there is no managed doc index.
- `/migrate-docs` dissolves existing engineering docs: specs into acceptance tests (each run before deciding its marker), architecture notes and ADRs into checks plus a commit body per ADR, the implementation plan into roadmap phases, the QA report into marked tests, `CONTEXT.md` into the product vocabulary.

**Breaking: fewer skills**

- `/evolve` merges into `/product-plan`, which now interviews on the whole product or on one change.
- `/update-docs` is gone: `/implement` updates user docs in the phase's PR, `/ship` checks them in pre-flight and keeps CHANGELOG and roadmap, and the AGENTS.md prose pass is the new manual `/no-prose`. The chain is `ideate → product-plan → dev-plan → implement → qa → ship`.
- `/review-diff` is gone: `skills/_shared/scripts/acceptance-diff.sh` lists every acceptance-test change since a base ref and fails on a weakening (any removed or changed code line, a skip or expected-failure marker added to a test, a deleted file); `/implement` and `/task` run it. For a code review, use the built-in `/code-review`.
- `/next-step` is gone: the SessionStart status names the next skill, computed from legacy docs, product docs, roadmap slugs without tests and pending markers.
- `/write-a-skill` moves out of the plugin into this repo's `.claude/skills/`.
- Every skill except `/task` and `/why` is user-invoked (`disable-model-invocation`), so the plugin's always-loaded descriptions drop from ~6,500 to ~630 characters per session. Type a skill's name to run it. A scheduled task that runs `/metrics` must start its prompt with `/metrics`.
- The harness migration (`migration/from-harness.sh`, the `.harness/` recipes in `/migrate-docs`) is retired.

**Checks**

- Smoke tests enforce that no skill names the dissolved docs, that every skill has a README row, that skills calling `gh` go through `github-access.md`, that only `/task` and `/why` are model-invoked, and that `acceptance-diff.sh` flags weakenings. CI ShellChecks the shared scripts.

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
