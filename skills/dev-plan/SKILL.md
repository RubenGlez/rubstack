---
name: dev-plan
description: Decide architecture, tech stack and data shapes through an interview, then encode the plan in code — the stack and its gates (typecheck, lint, test runner, CI), the domain types, and pending acceptance tests for every must-have feature — with the reasons in commit bodies. Use after product-plan or evolve to turn the product vision into a buildable, checkable plan.
---

# Dev Plan

The output is code, not documents. Architecture is the scaffold, constraints are checks, feature specs are pending acceptance tests ([acceptance-tests.md](../_shared/acceptance-tests.md)), and every decision's reason is in the body of the commit that encodes it ([git-workflow.md](../_shared/git-workflow.md)). Nothing is written under `.rubstack/` except feature slugs in the roadmap.

## Step 1: Read the context

Before asking anything, gather context from three sources.

**Product docs**: `.rubstack/product/product.md` (what's being built, for whom, and its Vocabulary), `roadmap.md` (must-haves per phase), `ux.md` (workflows and design direction), `competitors.md` (technical benchmarks).

**Codebase**: README.md and AGENTS.md; the manifests and the stack already in use; what's built, stubbed or absent; the test runner and any `acceptance/` folder; the static checks and CI that already gate the code.

**The record**: decisions already made live in commit bodies, PRs and checks. Before re-deciding anything that already exists in the code, run [/why](../why/SKILL.md) on it.

Synthesize into an internal picture: what needs to be built, what constraints exist, where the real decisions are. Do not share this; use it to skip obvious questions.

## Step 2: Interview

Interview the user one question at a time. For every question, lead with your recommendation first: state what you'd choose and why, then ask if they agree. Never ask a bare question.

Be direct about tradeoffs. When a choice has real costs, name them. When a popular tool is the wrong fit, say so. When the user's preference conflicts with what the product needs, surface that conflict.

If a question can be answered by reading the codebase or product docs, answer it yourself and move on. If a fork can be settled by running something, recommend `/prototype` instead of debating it.

Work through these dimensions in order; skip or combine when the answer is already clear. See [REFERENCE.md](REFERENCE.md) for detailed questions per dimension:

1. Architecture
2. Tech stack
3. Key libraries and tools
4. Data model
5. Implementation approach
6. Constraints
7. Visual design *(UI projects only)*
8. Key tradeoffs

For every decision, note the alternatives you rejected and why: those notes become commit bodies in Step 4.

## Step 3: Engineering summary

Show the user, and get a yes before writing code:

- **Decisions**: each choice with the rejected alternatives and the reason, one line each. These become `Why:` paragraphs.
- **Gates**: every constraint from the interview as the check that will enforce it (a lint rule, an architecture test, a type, a performance budget). A constraint with no possible check is listed as a judgment call for AGENTS.md, and there should be very few.
- **Domain types**: the core entities and their states, named after the Vocabulary.
- **Features**: each must-have's slug and its acceptance criteria, phrased Given/When/Then, one line each.
- **Open questions**: anything unresolved. A feature that depends on one gets no tests yet; `/implement` treats a must-have without tests as needing a human.

## Step 4: Encode the plan

Work on a branch ([git-workflow.md](../_shared/git-workflow.md)). Each part is one commit whose body carries the `Why:` for its decisions.

1. **Stack and gates** (you, sequentially). Greenfield or missing pieces only: manifests, typecheck, lint, the test runner with its `acceptance/` folder, and a CI workflow that runs them all. Then encode each gate from Step 3 and prove it fails on a deliberate violation before keeping it. UI projects also get `DESIGN.md` at the repo root (template in [REFERENCE.md](REFERENCE.md)). Commit: `chore: stack and gates`.
2. **Domain types** (you). The entities and states from Step 3 as types, with no logic behind them. Commit: `feat: domain model`.
3. **Acceptance tests** (one subagent per must-have feature, in parallel; each writes only its own file). Brief in [REFERENCE.md](REFERENCE.md). Then add each feature's slug to its roadmap entry in `.rubstack/product/roadmap.md` if it isn't there, so `/implement` can match roadmap to tests. Commit the tests and the roadmap change together: `test: pending acceptance tests for phase [N]`.

## Step 5: Verify and hand off

Run the static checks and the whole test suite. It must be green, with every new acceptance test reported as an expected failure. A test that passes before any implementation is testing nothing: fix it. Open the PR with every decision in `## Why`.

Report the commits, the gates and what each enforces, the pending features per phase, and the open questions. Recommend: "Run /implement to build Phase 1."
