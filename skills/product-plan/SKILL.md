---
name: product-plan
description: Define the full product vision — audience, positioning, features, roadmap, and UX direction — through a structured interview. Use after ideate, or directly when the idea is already validated and you're ready to spec the product.
---

# Product Plan

## Step 1: Read the project

Before asking anything, gather all available context:

**Ideation output** — read `.rubstack/product/idea.md` if it exists:
- Extract: concept, problem, market landscape, competitor list, viability verdict
- These questions are already answered — do not re-ask them in the interview

**Existing product docs** — read `.rubstack/product/` for prior decisions to update rather than re-litigate

**Codebase** — if code already exists:
- Read README.md for stated goals and audience
- Scan the feature surface: routes, screens, commands, or API endpoints
- Check the roadmap or issue tracker if present (`gh issue list`, or `list_issues` via [../_shared/github-access.md](../_shared/github-access.md))
- Note what's implemented, what's stubbed, and what's conspicuously absent

**Starting mid-flow on an existing project**: if code exists but `.rubstack/` is absent, treat this as step 2 — `/ideate` was skipped. Read the codebase and README to reconstruct what `idea.md` would have said, then proceed.

Synthesize into a one-paragraph internal picture. Do not share this — use it to skip already-answered questions and form sharper hypotheses.

## Step 2: Interview

Interview the user relentlessly — one question at a time. For every question, state a concrete recommendation or hypothesis first. Never ask a bare question. Lead with your position — "My read is X. Do you agree?" — so the user reacts to a specific claim.

**Be a realist, not a cheerleader.** Surface the truth, not validation: name failure modes, push back on optimistic answers, make vague audiences concrete, call out weak moats.

Work through these dimensions in order; skip any already answered. See [REFERENCE.md](REFERENCE.md) for detailed questions per dimension:

1. The idea
2. Target audience
3. Market and competition *(skip if idea.md covers it)*
4. Value and differentiation
5. Validation
6. Features
7. UX and design

## Step 3: Report

After the interview, produce a report with these sections:
- **Audience** — who it's for, who the early adopter is, why they care
- **Value Proposition** — for whom, the key benefit, the core differentiator, why users switch (synthesize from dimensions 4 and 5)
- **Market Positioning** — category, differentiation, competitive gap
- **Competitive Analysis** — top 3–5 competitors, strengths, weaknesses
- **Direction Assessment** — go / conditional go / no-go with 2–3 reasons
- **Prioritized Feature Backlog** — must-have / should-have / nice-to-have
- **UX and Design Direction** — core workflow, interaction model, design register
- **Key Risks** — 2–3 assumptions most likely to be wrong and how to test them

## Step 4: Write docs

### Doc store setup (once per repo)

Run "Setup" in [../_shared/doc-store.md](../_shared/doc-store.md): private repos keep `.rubstack/` in plaintext, public repos encrypt it with doctier. Skip it if `.rubstack/` is already tracked. If the repo still has a harness `.harness/` store, or an untracked `.rubstack/`, run `/migrate-docs` first.

### Spawn the doc writer

Spawn a subagent to write all product docs. Pass the full report as context — it cannot read the conversation.


Rules: all files go under `.rubstack/product/`; update existing rather than overwrite; omit sections with no source; never link to `.rubstack/` from public docs. Prefer updating existing docs over creating new ones: do not create a file whose content is only a few lines — fold thin sections into an existing doc instead.

The subagent writes: `product.md` (with its Vocabulary), `roadmap.md`, `competitors.md`, and `ux.md` (if UI discussed). Nothing about architecture or implementation: that becomes code in `/dev-plan`. On a project that already has product docs, update in place and merge overlapping files rather than adding new ones. See [REFERENCE.md](REFERENCE.md) for templates.

After the subagent finishes, confirm every file written. Refresh the doc index ([../_shared/doc-store.md](../_shared/doc-store.md#refresh-the-doc-index-in-agentsmd)) and commit — worktrees and future sessions only see committed `.rubstack/` content:

```bash
git add .rubstack AGENTS.md && git commit -m "docs: product plan"
```

Recommend: "Run /dev-plan to decide the architecture and write the acceptance tests."
