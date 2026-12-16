# Migrate Docs — Reference

## Product file templates

Migrate each file's content into the canonical template for its destination; do not keep a second copy of those templates here (they drift). The owning skills define them; transform the source into those exact sections, preserving ALL information (if something doesn't fit, add it under the closest section; never invent content for an empty one):

| Destination | Canonical template |
|---|---|
| `.rubstack/product/idea.md` | [`/ideate`](../ideate/SKILL.md) — "Write `.rubstack/product/idea.md`" |
| `.rubstack/product/{product,roadmap,competitors,ux}.md` | [`/product-plan` REFERENCE](../product-plan/REFERENCE.md) — "Document Templates" |
| root `DESIGN.md` | [`/dev-plan` REFERENCE](../dev-plan/REFERENCE.md) — "DESIGN.md" |

---

## Dissolving engineering docs

The goal is that nothing an agent needs is lost and nothing it doesn't need survives as prose. Each piece of a doc goes one of three ways: **restates the code** (drop it), **could be enforced** (a test, type or lint that fails on a violation), or **is a reason** (the `Why:` body of the commit that dissolves the doc, [git-workflow.md](../_shared/git-workflow.md)). The deleted doc stays readable in history: `git log --diff-filter=D --name-only -- .rubstack/` finds it, `git show <sha>^:<path>` prints it (in encrypted mode, from a clone with doctier unlocked).

**Before starting:** the project's test runner must work and have an `acceptance/` folder ([acceptance-tests.md](../_shared/acceptance-tests.md)). If it has none, set one up first, as `/dev-plan` Step 4.1 does, in its own commit.

**Public repos:** the docs were encrypted; commit bodies are not. Before writing a reason into a commit body, drop any business strategy, competitor or customer detail from it (that belongs in `.rubstack/product/`), and show the user the bodies before committing.

### Feature specs → acceptance tests

1. For each feature section, take its slug from the roadmap (add the entry if the roadmap lacks it).
2. Spawn one subagent per feature, in parallel, each writing only `acceptance/<slug>.*`, with the acceptance test brief from [`/dev-plan` REFERENCE](../dev-plan/REFERENCE.md#acceptance-test-brief) and the section's criteria as the list, changed in one way: **run each test without the marker first.** A test that passes stays unmarked; a test that fails gets the strict expected-failure marker. A spec's `Status: done` proves nothing; the run decides.
3. A criterion that can't be expressed as a test, or whose test fails on a feature marked `done`, goes in the report for the user: never weaken the test to make it pass.
4. Technical approach, data contracts and implementation notes: drop what the code shows; a contract other code relies on becomes a type; a non-obvious reason goes in the commit body.
5. One commit: `git rm` the spec file(s), add the acceptance files and roadmap change. Subject `test: dissolve feature specs into acceptance tests`, body with any reasons kept from step 4.

### Architecture docs and ADRs → checks and commit bodies

1. Sort every claim (restates / enforceable / reason). For each enforceable one, write the check (import rule, architecture test, type, budget), prove it fails on a deliberate violation, revert the violation.
2. Each ADR becomes one paragraph in the commit body: `ADR NNNN, <title>: decided <decision> over <rejected options> because <reason>. Enforced by <check>.` (or `Not enforceable.`). This keeps `git log --grep "ADR 0007"` working for anyone who remembers the number.
3. One commit per doc kind: `chore: dissolve architecture notes into checks` and `chore: dissolve ADRs into checks and history`, each with `git rm` of the docs.

### Implementation plan → roadmap

Phase order and which feature belongs to which phase go into `roadmap.md`, with slugs. Tasks, estimates and per-task acceptance criteria are dropped (the feature's tests cover the latter). Commit with the roadmap: `docs: fold implementation plan into the roadmap`.

### QA report → marked tests

Each outstanding issue becomes a test in its feature's acceptance file, named as the expected behavior, run to confirm it fails, then marked. Passing runs, history and "architectural gaps" are dropped; a gap someone still cares about goes in the commit body. Commit: `test: dissolve QA report into acceptance tests`.

### CONTEXT.md → Vocabulary

Each term goes into the Vocabulary of `.rubstack/product/product.md`, shortened to one sentence. A term already a type in code with the same meaning needs no entry unless it is ambiguous to the user. Commit with `product.md`: `docs: fold CONTEXT.md into the product vocabulary`.

### Afterwards

Refresh the doc index ([doc-store.md](../_shared/doc-store.md#refresh-the-doc-index-in-agentsmd)) so it no longer lists the deleted docs, and confirm `ls .rubstack` shows only `product/`.

---

## DESIGN.md: public tokens vs. migrated rationale

Use `.rubstack/product/ux.md` for internal design direction: workflow rationale, interaction model, design principles, creative north star, and UX decisions. If an existing `DESIGN.md` is mostly prose about how the product should feel or behave, migrate that content here.

Keep root `DESIGN.md` only for public design-token specifications: exact color, typography, spacing, radius, and component token values plus contributor-facing implementation rules. If a design file mixes token values with UX rationale, split it instead of preserving the mixed file.

---

## Tracking an untracked `.rubstack/` in a private repo

1. `rm -rf .rubstack/.base` — stale seed snapshot from old tooling, if present.
2. Remove any standalone `.rubstack/` (or `.harness/`) line from `.gitignore`, then run "Setup" in [../_shared/doc-store.md](../_shared/doc-store.md) (plain mode).
3. `git add .gitignore .rubstack/`, refresh the doc index ([../_shared/doc-store.md](../_shared/doc-store.md#refresh-the-doc-index-in-agentsmd)) and `git add AGENTS.md`.
4. `git commit -m "chore: track .rubstack/ docs"`

---

## Adopting doctier on a public repo with an untracked `.rubstack/`

The docs already exist on disk; the goal is to start tracking them encrypted without ever committing plaintext.

1. `rm -rf .rubstack/.base` — stale seed snapshot from old tooling, if present.
2. Run the doctier bootstrap in [../_shared/doctier-bootstrap.md](../_shared/doctier-bootstrap.md) (write the manifest, then `doctier init`, then `doctier grant`), including removing any standalone `.rubstack/` line from `.gitignore`.
3. `doctier check` — must pass before tracking anything.
4. `git add .doctier.yml .doctier/ .gitattributes .gitignore .github/CODEOWNERS .rubstack/`
5. Verify encryption: `git show :.rubstack/<any-file> | head -1` must be an age/doctier envelope, not your prose. If it is plaintext, the filter is not active — stop, `git reset`, and re-run `doctier init` before trying again.
6. `doctier agents --write && git add AGENTS.md`
7. `git commit -m "chore: adopt doctier; track .rubstack/ encrypted"`

---

## Moving a harness `.harness/` store

For projects set up with the harness plugin. The docs are already in the right shape; only the path changes, and in private repos the encryption goes away.

1. Make sure the working tree holds plaintext: `head -1 .harness/<any-file>` must be prose, not an age envelope. If it is ciphertext, run `doctier unlock` (needs a granted key; in a cloud session, `RUBSTACK_DOCTIER_KEY` — see the README). Never move ciphertext you cannot decrypt.
2. If `.harness/` was never tracked (`git ls-files .harness` is empty), `mv .harness .rubstack` and switch to the matching untracked-store recipe above. Otherwise `git mv .harness .rubstack`.
3. **Private repo:** follow "Dropping doctier from a private repo" below from its step 2, then come back to step 5 here.
4. **Public repo:** in `.doctier.yml`, change `".harness/**"` to `".rubstack/**"` (a policy-file change: call it out), run `doctier init` to re-sync the managed `.gitattributes` and `.gitignore` blocks, then `git add --renormalize .rubstack && git add .doctier.yml .gitattributes .gitignore`. If `~/.ssh/rubstack_cloud.pub` exists, grant it (`doctier grant "$(cat ~/.ssh/rubstack_cloud.pub)"`) and `git add .doctier/` so cloud sessions can read the docs. Verify `git show :.rubstack/<any-file> | head -1` is an age envelope; if it is plaintext, stop, `git reset`, and re-run `doctier init`.
5. Update every remaining `.harness/` reference outside the store (`AGENTS.md`, `CLAUDE.md`, README, CI): `grep -rn '\.harness' --exclude-dir=.git .` must come back empty. Then refresh the doc index ([../_shared/doc-store.md](../_shared/doc-store.md#refresh-the-doc-index-in-agentsmd)) and `git add AGENTS.md`.
6. `git commit -m "chore: move workflow docs from .harness/ to .rubstack/"`

---

## Dropping doctier from a private repo

Private repos keep `.rubstack/` in plaintext. Older commits keep their ciphertext; that is harmless and needs no rewrite.

1. Make sure the working tree holds plaintext: `head -1 .rubstack/<any-file>` must be prose. If it is ciphertext, run `doctier unlock` first.
2. Remove the managed doctier block (`# doctier:begin` … `# doctier:end`) from `.gitattributes`; delete the file if nothing else is left in it.
3. `git rm -r -q .doctier.yml .doctier/`
4. In `.gitignore`, replace the doctier block with the rubstack block from "Setup" in [../_shared/doc-store.md](../_shared/doc-store.md) (the prototype/spike lines; drop `.doctier/trash/`).
5. In `.github/CODEOWNERS`, remove the entries for `.doctier.yml`, `.doctier/` and `.gitattributes` and their comment; delete the file if nothing else is left.
6. Clean this clone's local git setup, which doctier wrote outside git: `git config --remove-section filter.doctier`, the same for `diff.doctier` and `merge.doctier` (ignore "no such section"), and delete `.git/hooks/pre-commit`, `pre-push` and `post-merge` if they call doctier. Tell the user that other clones need the same cleanup (or a fresh clone): a leftover doctier pre-commit hook fails once `.doctier.yml` is gone.
7. Store the docs as plaintext: `git add --renormalize .rubstack && git add -A .rubstack .gitattributes .gitignore .github`
8. Verify: `git show :.rubstack/<any-file> | head -1` must be prose. If it is still an age envelope, the doctier attributes are still in effect — re-check step 2.
9. In `AGENTS.md`, replace the `<!-- doctier:begin -->` block with the plain-mode doc index ([../_shared/doc-store.md](../_shared/doc-store.md#refresh-the-doc-index-in-agentsmd)), then `git add AGENTS.md`.
10. `git commit -m "chore: drop doctier — .rubstack/ is plaintext in this private repo"` (skip when called from the `.harness/` move, which commits once at the end).
