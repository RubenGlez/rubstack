---
name: migrate-docs
description: Discover all documentation in the repo; move product intent into `.rubstack/product/` and dissolve engineering docs (architecture notes, ADRs, feature specs, QA reports, glossaries) into acceptance tests, checks and commit bodies. Also moves a harness `.harness/` doc store to `.rubstack/` and aligns storage with visibility: plaintext in private repos, doctier encryption only in public ones. Use on any existing project to adopt the rubstack workflow, or on one still carrying `.rubstack/engineering/`, `.rubstack/adr/`, `.rubstack/qa/` or `CONTEXT.md`.
---

# Migrate Docs

**Precondition: a clean working tree.** The migration ends in a commit of everything it changed; unrelated uncommitted changes would be swept into that commit. If `git status --porcelain` is not empty, stop and ask the user to commit or stash first.

## Step 0: Bring the doc store to the rubstack convention

Before discovering anything, check where the docs live and whether their storage matches the repo's visibility ([../_shared/doc-store.md](../_shared/doc-store.md): plaintext in private repos, doctier only in public ones). Find the visibility as that file describes, then:

```bash
if [ -d .harness ]; then echo harness-store
elif [ -d .rubstack ] && [ -z "$(git ls-files .rubstack)" ]; then echo untracked-store
elif [ -f .doctier.yml ]; then echo doctier-store
fi
```

| State | Private repo | Public repo |
|---|---|---|
| `harness-store` — set up with the harness plugin | "Moving a harness `.harness/` store" in [REFERENCE.md](REFERENCE.md), private branch: move it and drop doctier | Same recipe, public branch: move it and keep it encrypted |
| `untracked-store` — `.rubstack/` exists but isn't in git | "Tracking an untracked `.rubstack/` in a private repo" | "Adopting doctier on a public repo with an untracked `.rubstack/`" |
| `doctier-store` | "Dropping doctier from a private repo" | Already correct; nothing to do |

Any change to `.doctier.yml`, `.doctier/recipients.txt` or `.gitattributes` is security-relevant: say so to the user when the recipe touches them.

After the recipe, continue with Step 1 if the repo has docs outside `.rubstack/product/` (scattered docs, or `.rubstack/engineering/`, `.rubstack/adr/`, `.rubstack/qa/`, `.rubstack/product/CONTEXT.md` to dissolve). If not, report what changed — files tracked (`git ls-files .rubstack`), their storage verified (`git show :.rubstack/<file> | head -1` is prose in a private repo, an age envelope in a public one), commit hash — and stop; the migration is complete.

## Step 1: Discover

Scan the entire repo for documentation. Do not limit yourself to obvious locations — check everywhere.

**Root-level files**: `README.md`, `CHANGELOG.md`, `HISTORY.md`, `CONTRIBUTING.md`, `CONTRIBUTION.md`, `DESIGN.md`, `SPEC.md`, `PRD.md`, `ROADMAP.md`, `ARCHITECTURE.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, and any other `.md` files at the root.

**Common doc directories** — scan recursively: `docs/`, `documentation/`, `wiki/`, `spec/`, `specs/`, `notes/`, `planning/`, `design/`, `.github/`

**Package manifests** — check for usable product context: `package.json` (description, keywords), `pyproject.toml`, `go.mod`, `Cargo.toml`

**Existing rubstack structure** — read `.rubstack/` if present: `product/` is already in place; `engineering/`, `adr/`, `qa/` and `product/CONTEXT.md` are from rubstack before 0.2.0 and get dissolved.

**Agent-facing prose** — `AGENTS.md`, `CLAUDE.md`, rules files: they get the same sort as Step 4 of [/update-docs](../update-docs/SKILL.md) after the migration.

Build a complete inventory: path, one-line description, approximate size. Include everything — classify in the next step.

## Step 2: Classify

For each file, assign one classification:

**`keep-public`** — stays at repo root, no content changes: `README.md`, `CHANGELOG.md`/`HISTORY.md`, `LICENSE`, `CONTRIBUTING.md`/`CONTRIBUTION.md`, `DESIGN.md` when it is a public design-token specification, `SECURITY.md`, `CODE_OF_CONDUCT.md`

**`clean-public`** — stays at repo root but contains internal content to extract: a README mixing architecture decisions, competitive analysis, or internal strategy with public content.

**`migrate`** — product intent, moved to `.rubstack/product/`:

| Content type | Destination |
|---|---|
| Product vision, purpose, audience | `.rubstack/product/product.md` |
| Domain glossary, entity definitions (including `CONTEXT.md`) | the Vocabulary in `.rubstack/product/product.md` |
| Roadmap, backlog, feature lists, implementation phases | `.rubstack/product/roadmap.md` (phases and slugs) |
| Competitive analysis, market research | `.rubstack/product/competitors.md` |
| UX flows, interaction design | `.rubstack/product/ux.md` |
| Idea notes, viability research | `.rubstack/product/idea.md` |

**`dissolve`** — engineering knowledge, turned into code and history and then deleted ("Dissolving engineering docs" in [REFERENCE.md](REFERENCE.md)):

| Content type | Becomes |
|---|---|
| Feature specs, acceptance criteria (`features.md`, `features/*.md`, `SPEC.md`, PRDs' criteria) | Acceptance tests ([acceptance-tests.md](../_shared/acceptance-tests.md)) |
| Architecture, stack, layering (`architecture.md`, `ARCHITECTURE.md`) | Checks for its constraints; commit body for its reasons; the rest is dropped |
| Architecture Decision Records | Checks for their consequences; commit body for context, options and decision |
| Implementation plans, task lists | Phases in the roadmap; tasks dropped |
| QA reports, test results | Marked acceptance tests for the open failures; the rest dropped |

**`split`** — file covers more than one rubstack destination. List each destination and which portion maps there.

**`ignore`** — generated files, lock files, READMEs inside dependency folders.

### Path-referenced docs

Before classifying a file as `migrate`, check whether anything reads it by path: skills, scripts, validators, CI, or links from a public doc (`grep -r "<filename>" --include='*.md' --include='*.yml' -l`, plus the obvious code extensions). A doc that tooling consumes or a public README links to is a functional input — classify it `keep-public` no matter how internal its content looks, and note why in the plan. Moving it breaks the tool or leaves a dangling link, and Step 8 cannot fix a reference that lives inside a skill or script.

### DESIGN.md special case

Do not assume every `DESIGN.md` should stay public. Classify by content:

- Public token/spec file — keep as `DESIGN.md`. It should contain concrete design tokens and contributor-facing implementation rules: colors, typography, spacing, radius, and component tokens.
- UX rationale, product design direction, design principles, interaction model, creative north star, or internal rationale — migrate to `.rubstack/product/ux.md`.
- Mixed token spec and UX rationale — split it: keep only the public token/spec material in `DESIGN.md`, and move the UX/design-rationale material to `.rubstack/product/ux.md`.

Never link public `DESIGN.md` to `.rubstack/`, and never keep internal design strategy public just because the filename is `DESIGN.md`.

## Step 3: Show the plan and confirm

Present a table:

```
| Current path            | Action        | Destination                              |
|-------------------------|---------------|------------------------------------------|
| docs/vision.md          | migrate       | .rubstack/product/product.md              |
| .rubstack/adr/          | dissolve      | 2 lint rules, 1 commit body (5 ADRs)     |
| .rubstack/engineering/features.md | dissolve | tests/acceptance/ (7 files, 31 tests) |
| README.md               | clean-public  | README.md (extract strategy to .rubstack) |
| CHANGELOG.md            | keep-public   | CHANGELOG.md                             |
```

For each `dissolve` row, list what it becomes: the tests per feature, each check with the rule it enforces, and the reasons that go into commit bodies. Also list the product files with no source content (they will **not** be created; `/product-plan` writes them) and files being ignored and why. Never invent content: a rubstack file only exists if real source material migrated into it.

Ask: "Does this migration plan look right? Anything to change before I proceed?"

Wait for explicit confirmation. Do not write any files until the user approves.

## Step 4: Migrate product docs — spawn parallel subagents

### Doc store setup (once per repo)

Run "Setup" in [../_shared/doc-store.md](../_shared/doc-store.md) unless `.rubstack/` is already tracked (Step 0 handled legacy layouts): plain mode for private repos, doctier encryption for public ones.

### Spawn the migration subagents


Spawn one subagent per destination product file **that has source content** — destinations with nothing to migrate are not created (see Step 3). Each writes a different destination file — two subagents must never edit the same `.rubstack/` file (one writer per doc — concurrent edits merge byte-wise but conflict semantically).

Each receives: full source content, destination path, the canonical template for that destination (mapped in [REFERENCE.md](REFERENCE.md) — the subagent reads the owning skill's template file), and these instructions:

> Transform the source content into the rubstack template format. Preserve ALL information — do not discard or summarise away anything from the original. Restructure into template sections; if content doesn't fit, add it under the closest match. Do not invent content for empty sections. Write the result to the destination path.

## Step 5: Dissolve engineering docs

Follow "Dissolving engineering docs" in [REFERENCE.md](REFERENCE.md), after Step 4 so the roadmap and its slugs exist. Each source gets its own commit, which deletes the doc and adds what replaced it. Stage only that commit's paths (`git rm <doc>`, `git add <tests and checks>`), never `git add -A`: the product docs from Step 4 and the public-file edits go in Step 9's commit.

## Step 6: Handle clean-public files

For `clean-public` files: extract internal content to the appropriate `.rubstack/` file (via the relevant subagent), then edit the public file to remove the extracted sections. Ensure what remains reads cleanly. Never leave a dangling reference.

## Step 7: Confirm deletion

List every original that was fully migrated (dissolved docs are already deleted, in their own commits). Ask: "All content has been written to its rubstack location. Delete the originals?"

Wait for confirmation. If confirmed: delete each original and remove empty directories.

**Never delete an original if there is any doubt that its content was fully captured.**

## Step 8: Fix broken references

Scan every public doc for references to paths that no longer exist. For each: if content moved to `.rubstack/`, remove the reference entirely (never replace with a `.rubstack/` link); if merged into a public doc, update the reference. Do not leave this step until `grep -r "docs/" *.md` returns no matches in public docs.

## Step 9: Commit and report

Refresh the doc index ([../_shared/doc-store.md](../_shared/doc-store.md#refresh-the-doc-index-in-agentsmd)) and commit the migration in one commit — the migrated `.rubstack/` docs together with the cleaned public files (worktrees and future sessions only see committed `.rubstack/` content):

```bash
git add -A && git commit -m "docs: migrate documentation to rubstack layout"
```

```
## Migration complete

### Written to .rubstack/product/
- [path] — migrated from [source]

### Dissolved
- [source] — [N tests in K files (M marked) / checks added / commit <sha>]

### Public docs (kept or cleaned)
- [path] — kept unchanged / internal content extracted

### Originals deleted
- [path]

### Not created (no source content)
- [path] — produce it with /[skill-name] when needed

### Suggested next step
```

Suggest based on state: thin or missing product docs → `/product-plan`; roadmap must-haves without acceptance tests → `/dev-plan`; marked acceptance tests → `/implement` or `/task`; everything passing → `/qa`, then `/update-docs` for the AGENTS.md prose pass.

## Fleet mode

When asked to migrate many repos (or "all my repos"), run the sweep as a structured batch instead of improvising per repo:

1. **Enumerate** — `gh repo list --limit 200 --json name,isPrivate,isArchived,url` (in a cloud session, `list_repos` and `add_repo`; see [../_shared/github-access.md](../_shared/github-access.md)). Drop archived repos, apply the visibility filter the user asked for, and add any repos they named explicitly.
2. **Ask the scope questions once**, up front, for the whole fleet: adoption-only vs full doc migration, commit-only vs push, and which edge-case repos to include or skip. Do not re-ask per repo.
3. **Locate or clone** each repo locally. `git pull --ff-only` any that are behind; a repo with a dirty working tree pauses that repo (see the precondition), not the fleet.
4. **Classify each repo** by visibility and Step 0 state. Store-only changes (`harness-store`, `untracked-store`, a private `doctier-store`) need no per-repo plan confirmation — they move storage, not content. Repos with no `.rubstack/`, scattered docs, or engineering docs to dissolve get full Steps 1–9, and the Step 3 plan confirmation still applies per repo (batch the plans into one message where practical). A public repo already on doctier, on `.rubstack/`, and with nothing to dissolve is skipped and reported as such.
5. **Prove the flow on one repo of each kind first** (private and public: migrate, commit, push, verify the stored blobs on the remote), then batch the rest with the same recipe. Verify every repo independently — prose in private repos, ciphertext plus `doctier check` in public ones — never assume a repeat run worked because the first one did.
6. **Report one summary table**: repo, visibility, action taken, storage (plain/encrypted) and file count, sync state, and anything skipped with the reason.
