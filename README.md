# rubstack

Rubén's software factory for Claude Code: a chain of skills that takes a product from idea to shipped release, plus guard hooks. The code is the documentation: specs are acceptance tests, constraints are checks, and every decision's reason is in the commit that made it. It runs the same on your machine and in [Claude Code cloud sessions](https://code.claude.com/docs/en/claude-code-on-the-web). It started as a Claude Code–only rework of [harness](https://github.com/RubenGlez/harness).

## Install

1. In [claude.ai → Customize → Plugins](https://claude.ai/customize/plugins), choose **Add → Add marketplace** and enter `RubenGlez/rubstack`.
2. Add the `rubstack` plugin and turn on **Sync automatically**.
3. Start a new session. It loads as `rubstack@synced` locally (Claude Code v2.1.273+, signed in with claude.ai) and in the cloud. Run `/reload-plugins` if it synced mid-session.

Signed in with an API key instead? Install per machine: `/plugin install rubstack --marketplace RubenGlez/rubstack`.

Call skills by name (`/implement`); use `/rubstack:implement` only on a name clash. To work on rubstack itself, run `claude --plugin-dir /path/to/rubstack`.

## Workflow

```mermaid
flowchart TD
    ideate["/ideate"] --> productPlan["/product-plan"] --> devPlan["/dev-plan"]
    evolve["/evolve"] --> devPlan
    devPlan --> prototype["/prototype"]
    devPlan --> implement["/implement"]
    prototype -. optional .-> implement
    implement --> qa["/qa"] --> updateDocs["/update-docs"] --> ship["/ship"]
    ship -->|next phase| implement
```

Where to start:

- **New product:** `/ideate`.
- **Code but no docs:** `/product-plan` (it reads the codebase first). Scattered docs: `/migrate-docs` first.
- **New feature on a shipped product:** `/evolve`, then `/dev-plan`.
- **Bug fix, tweak, small feature:** `/task`. It escalates to `/evolve` if the change is bigger than it looked.
- **Not sure:** `/next-step`.

| Skill | What it does | Writes |
|---|---|---|
| `/ideate` | Researches the market and decides whether to pursue the idea | `product/idea.md` |
| `/product-plan` | Interviews you on audience, positioning, features, roadmap and UX | `product/*.md` |
| `/evolve` | Product interview for a change to a shipped product | updates `product/*.md` |
| `/dev-plan` | Interviews you on architecture and stack, then encodes it: stack and gates, domain types, pending acceptance tests | code, tests |
| `/prototype` | Optional: throwaway code to answer one design question | a check and a commit with the finding |
| `/implement` | Implements the current phase as parallel vertical slices, each making its acceptance tests pass | code |
| `/qa` | Runs the suite, drives the real app, fixes simple failures and turns the rest into marked tests | tests, PR evidence |
| `/update-docs` | Syncs README, CHANGELOG and the roadmap; cuts AGENTS.md to what no check can say | public docs, roadmap |
| `/ship` | Pre-flight, version and tag, changelog, deploy, live check | release, roadmap |

`product/` paths are under `.rubstack/`. `/implement → /qa → /update-docs` repeats per roadmap phase; `/ship` closes a phase.

### Other skills

| Skill | What it does |
|---|---|
| `/task` | One small change as a verified slice, with its tests changed alongside; playbooks for bugs, refactors and perf |
| `/review-diff` | Reviews a diff against repo standards and against the feature's acceptance tests |
| `/interrogate` | Adversaries try to break a change; only findings proven by a run count |
| `/next-step` | Recommends the next skill from the repo, tests and docs |
| `/why` | Answers why the code is the way it is from commits, PRs and checks |
| `/migrate-docs` | Moves product docs into `.rubstack/product/` and dissolves engineering docs into tests, checks and commits; fleet mode for many repos |
| `/handoff` | Writes a handoff document so the next session can continue |
| `/zoom-out` | Maps the modules and callers in an unfamiliar area |
| `/improve-codebase-architecture` | Finds refactors that turn shallow modules into deep ones |
| `/address-cves` | Finds and fixes high and critical dependency CVEs across all your repos |
| `/metrics` | Fleet-wide traction, user-voice and discoverability review; scores last run's recommendations |
| `/write-a-skill` | Creates a new rubstack skill |

## Where knowledge lives

| What | Where |
|---|---|
| A feature's spec and status | Acceptance tests, one file per feature; pending ones carry the runner's expected-failure marker ([acceptance-tests.md](skills/_shared/acceptance-tests.md)) |
| A constraint | A test, type or lint that fails with the rule's name |
| Why something is the way it is | The `Why:` body of the commit that did it ([git-workflow.md](skills/_shared/git-workflow.md)); `/why` reads it back |
| Product intent: idea, audience, roadmap, UX | `.rubstack/product/`, tracked in git ([doc-store.md](skills/_shared/doc-store.md)) |

There are no architecture docs, ADRs, spec files or QA reports. Projects that have them (rubstack before 0.2.0, or their own) dissolve them with `/migrate-docs`.

`.rubstack/product/` storage:

- **Private repos:** plain files, nothing to set up.
- **Public repos:** encrypted with [doctier](https://github.com/RubenGlez/doctier); `/ideate`, `/product-plan` and `/migrate-docs` set it up. A fresh clone needs `doctier init` and `doctier unlock` once.

Before making a private repo public, purge `.rubstack/` from its history: old commits hold it in plaintext. In a public repo, commit bodies are public too: product strategy stays in `.rubstack/product/`.

## Hooks

- **Guards:** block irreversible git commands and commits of prototype code.
- **Design lint:** checks `DESIGN.md` after each edit.
- **Session start:** shows features done and pending (from acceptance tests), flags old engineering docs, and, in the cloud, decrypts `.rubstack/` in public repos.

## Cloud sessions

`gh` is not authenticated in the cloud, so skills use the GitHub MCP tools instead ([github-access.md](skills/_shared/github-access.md)). Fleet-wide skills only reach repos attached to the session, and Dependabot alerts are unavailable.

Public repos only: to read encrypted docs in the cloud, give it a dedicated key.

```bash
ssh-keygen -t ed25519 -N "" -f ~/.ssh/rubstack_cloud -C rubstack-cloud
base64 < ~/.ssh/rubstack_cloud | tr -d '\n'   # paste as RUBSTACK_DOCTIER_KEY
```

```bash
doctier grant "$(cat ~/.ssh/rubstack_cloud.pub)"   # in each public repo, then commit and push
```

In claude.ai/code → environment → Edit, on a **personal** environment:

- Set `RUBSTACK_DOCTIER_KEY` to the value above. Any process in the session can read it, so use the key for nothing else. To revoke it, delete its line from `.doctier/recipients.txt` and run `doctier grant` (protects later commits only).
- Add `curl -fsSL https://raw.githubusercontent.com/RubenGlez/doctier/main/install.sh | sh` to the setup script, so doctier is cached instead of downloaded each session.

## Metrics

`/metrics` keeps its state (config, bets, weekly snapshots) in the database of a private Artifact titled "rubstack metrics", never in a repo. Each run pulls it to `~/.rubstack/metrics` with ArtifactData, runs `skills/metrics/scripts/weekly.sh`, and pushes the new snapshot and any state changes back. A weekly cloud Routine whose prompt does that pull and push runs it without GitHub access; run `/metrics` locally at least every 14 days so GitHub traffic data isn't lost.

## Migrating from harness

1. On your machine, run `bash migration/from-harness.sh` from a clone of this repo. It copies harness metrics state to `~/.rubstack/metrics` for the next `/metrics` run to upload, uninstalls harness, and creates the cloud key. Safe to re-run.
2. In each project, run `/migrate-docs` (or its fleet mode from your workspace).

## Credits

- [Matt Pocock's skills](https://github.com/mattpocock/skills): HITL/AFK slices in `/implement` (`to-issues`), the feedback loop in `/qa` (`diagnose`), `CONTEXT.md` and ADRs (`grill-with-docs`), the `/task` bug-fix loop (`diagnosing-bugs`), `/review-diff` (`code-review`), `/write-a-skill` guidance (`writing-for-agents`), the PR body shape in `_shared/git-workflow.md` (`pr`, after Dex Horthy's `show-me`), and `/prototype`, `/handoff` and `/zoom-out`.
- [Andrej Karpathy's CLAUDE.md](https://github.com/multica-ai/andrej-karpathy-skills/blob/main/CLAUDE.md): behavioral guidelines folded into the skills and `_shared/principles/`.
- [pstack](https://github.com/cursor/plugins/tree/main/pstack) by Lauren Tan: `_shared/principles/`, the `/task` playbooks, `/interrogate`, `/why`, and the code-is-the-documentation direction of 0.2.0 (`no-prose`, `no-comments`).
