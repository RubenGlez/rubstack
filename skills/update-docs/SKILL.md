---
name: update-docs
description: Bring the docs people read up to date with the code (README, CHANGELOG, DESIGN.md, the product roadmap) and cut agent-facing prose down to what no check can enforce. Use after finishing a feature, refactor, or any meaningful change, or whenever docs feel stale.
---

# Update Docs

The code, its tests and its commit history document themselves. This skill keeps up the docs that can't: what users read, the product intent in `.rubstack/product/`, and an `AGENTS.md` that holds only what no check can say.

## Step 1: Find what changed

- `git log --oneline <last docs commit or tag>..HEAD`, and the bodies of the commits that matter.
- The acceptance tests ([acceptance-tests.md](../_shared/acceptance-tests.md)): which features became done (marker removed), which were added, which changed assertions (behavior changes).
- The current README, CHANGELOG, DESIGN.md, AGENTS.md, CLAUDE.md and `.rubstack/product/`.

List each change that a user would notice, and each doc it touches. Skip internal changes: they are in the history.

## Step 2: Product docs

Only where reality moved, in `.rubstack/product/` ([doc-store.md](../_shared/doc-store.md)):

- `roadmap.md`: a feature that was dropped, split, added or moved between phases. Every must-have has its slug, and every acceptance file's slug is on the roadmap: fix whichever side is wrong. Shipped boxes are `/ship`'s, not this skill's.
- `product.md`: the audience, positioning or direction changed; a new product term entered the Vocabulary.
- `ux.md`: a core workflow changed.

Never write implementation detail here: if it can be read from the code, it doesn't go in.

## Step 3: Public docs

Rules for each file in [REFERENCE.md](REFERENCE.md), style in [writing.md](../_shared/writing.md). Update README, CHANGELOG and DESIGN.md only where a user-visible change makes them wrong or incomplete. Never link to `.rubstack/` from a public doc.

## Step 4: Cut agent-facing prose

Read every line of `AGENTS.md` (and any other file written for agents: `CONTRIBUTING.md` sections aimed at agents, `docs/architecture.md`, rules files) and sort each claim:

- **Restates the code, a manifest or an existing check** → delete it.
- **Could be enforced** (a naming rule, a banned import, a layering rule, "always run X before Y") → encode it as a lint, type, test, hook or CI step whose failure names the rule, prove it fails on a violation, then delete the prose ([encode-lessons-in-structure](../_shared/principles/encode-lessons-in-structure.md)). Never keep both.
- **Needs judgment and has no check** (a human decision, an external setup assumption, a workflow convention) → keep it, as short as it can be.

Never delete an operational, security or policy rule on the strength of a check you haven't written and run. An engineering doc that has crept back in (`architecture.md`, ADRs, a spec file) is dissolved with `/migrate-docs`, not updated.

`CLAUDE.md` contains exactly `@AGENTS.md`. Preserve the doc-index block in `AGENTS.md` verbatim; refresh it with [doc-store.md](../_shared/doc-store.md#refresh-the-doc-index-in-agentsmd).

## Step 5: Commit and report

Commit on a branch per [git-workflow.md](../_shared/git-workflow.md): the docs, plus each new check in its own commit with a `Why:` body.

```bash
for f in .rubstack AGENTS.md README.md DESIGN.md CHANGELOG.md CLAUDE.md; do
  [ -e "$f" ] && git add "$f"
done
git commit -m "docs: sync with current state"
```

Report every file changed with one line on what, the prose lines deleted and the checks that replaced them, and the lines kept as judgment calls. Recommend: "/ship if the phase is user-ready, or /implement for the next phase."
