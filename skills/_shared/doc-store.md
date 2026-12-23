# Doc store: `.rubstack/`

`.rubstack/` holds what the code can't say: the product's intent. Idea and market research, audience and positioning, competitors, roadmap, UX direction, all under `.rubstack/product/`, tracked in git so they are backed up, merged, and visible in every worktree.

Engineering knowledge never goes here. Specs are acceptance tests ([acceptance-tests.md](acceptance-tests.md)), constraints are checks, and decisions are commit bodies ([git-workflow.md](git-workflow.md)). A project that still has `.rubstack/engineering/`, `.rubstack/adr/`, `.rubstack/qa/` or `.rubstack/product/CONTEXT.md` dissolves them with `/migrate-docs`.

How the product docs are stored depends on who can read the repository:

| Repo | Mode | `.rubstack/` in git | doctier |
|---|---|---|---|
| Private | **plain** | Plaintext | Not used. No `.doctier.yml` |
| Public | **encrypted** | age-encrypted blobs | Required: [doctier-bootstrap.md](doctier-bootstrap.md) |

Encryption only exists to keep business strategy and competitor research out of public repos. In a private repo it adds nothing but friction, so it is never used there.

**Which mode is this repo in?** `[ -f .doctier.yml ] && echo encrypted || echo plain`. Skills branch on that file, not on a fresh visibility lookup.

## Unlock before use

Encrypted mode only. A fresh clone holds ciphertext and has no git filter, so a doc written there would be **committed in plaintext to a public repo**. Before reading or writing anything under `.rubstack/`, run [`scripts/doctier-unlock.sh`](scripts/doctier-unlock.sh) from the project (`bash <path to this folder>/scripts/doctier-unlock.sh`). It configures the filter and decrypts the docs, installing doctier and its key first in a cloud session that has `RUBSTACK_DOCTIER_KEY`. In a plain repo it does nothing, and re-running it is safe.

If it exits non-zero, tell the user its message. Go on without the product docs if the task allows it, but don't write or commit anything under `.rubstack/`.

## Setup (once per repo)

Run this before writing the first `.rubstack/` doc. If `.rubstack/` is already tracked (`git ls-files .rubstack` is not empty), skip it and [unlock](#unlock-before-use) instead.

1. **Find the visibility.** With `gh` (see [github-access.md](github-access.md)): `gh repo view --json visibility -q .visibility`. In a cloud session: `gh api -X GET search/repositories -f q="repo:<owner>/<name>" --jq '.items[0].private'`. If the repo has no remote yet, ask the user whether it will be public; default to plain.
2. **Public → encrypted mode.** Run [doctier-bootstrap.md](doctier-bootstrap.md), then go to step 4.
3. **Private → plain mode.** Make sure prototype code can never be committed. Add this block to `.gitignore` if it is missing:

   ```gitignore
   # rubstack:begin — prototype/spike code is throwaway: never committed
   **/_prototype-*
   **/_spike/**
   # rubstack:end
   ```

   Then `git add .gitignore`. The docs themselves are committed as plain files by the calling skill.
4. **Both modes.** [Point AGENTS.md at the product docs](#point-agentsmd-at-the-product-docs) and `git add AGENTS.md`.

## Point AGENTS.md at the product docs

Once per repo, as the last step of Setup: make sure `AGENTS.md` (create it if the repo has none) has this line, and nothing else about `.rubstack/`:

```markdown
Product intent (audience, vocabulary, roadmap, UX) is in `.rubstack/product/`. Read it before product or scope decisions.
```

In encrypted mode, add: `It is encrypted with doctier; run doctier init and doctier unlock once per clone.` There is no index of files to keep in sync: the folder holds a handful of files and an agent lists them itself. A repo with an older managed block (`<!-- rubstack:docs:begin -->` or `<!-- doctier:begin -->`) gets it replaced by this line.

## Changing visibility later

- **Private → public.** Every past commit holds the docs in plaintext, so encrypting from now on is not enough. Before the repo goes public, tell the user: either publish a fresh repository without that history, or remove `.rubstack/` from history (`git filter-repo --path .rubstack --invert-paths`) and then switch to encrypted mode with [doctier-bootstrap.md](doctier-bootstrap.md). Never flip a repo public with plaintext docs in its history.
- **Public → private, or a private repo still on doctier.** Switch to plain mode with "Dropping doctier from a private repo" in [../migrate-docs/REFERENCE.md](../migrate-docs/REFERENCE.md).
