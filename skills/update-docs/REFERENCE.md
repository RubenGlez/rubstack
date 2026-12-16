# Update Docs — Reference

## Public docs

These files are visible on GitHub and to anyone who reads the repository. No links to `.rubstack/`, no internal strategy, no implementation details.

### README.md

Audience: GitHub visitors and potential users evaluating the project. The README is a public landing page, not a developer guide.

**Include:**
- What the product is and the problem it solves (one paragraph)
- Who it's for
- Key features (user-facing, not architectural)
- How to install and get started
- Basic usage examples

**Never include:**
- Internal architecture decisions
- Implementation details (which library handles what)
- Agent-specific context or conventions
- Developer or contributor content: dev-environment setup, build-from-source steps, how to run tests, contribution guidelines, release process. If a setup fact is durable and an agent needs it, it belongs in `AGENTS.md`, not the README.
- Anything from `.rubstack/`

Keep it short. A README that requires scrolling to find the install command has failed.

### DESIGN.md *(only if UI design tokens changed)*

Uses the [DESIGN.md format](https://github.com/google-labs-code/design.md). YAML front matter holds exact token values; markdown prose explains rationale. Validate: `npx @google/design.md@0.2.0 lint DESIGN.md`

**Include:** color palette, typography, spacing, border-radius, key component tokens.

**Never include:** UX rationale from `.rubstack/product/ux.md`, competitive positioning, or references to `.rubstack/`. Keep the prose to a few lines; the reasons behind token choices are in the commit that set them.

### CHANGELOG.md *(only if new features or fixes were shipped)*

Follow [Keep a Changelog](https://keepachangelog.com) format. Add a new version entry at the top. List user-facing changes only — no internal refactors or doc-only changes.

### CLAUDE.md

Must contain exactly one line: `@AGENTS.md`. If it doesn't exist, create it. If it has content beyond `@AGENTS.md`, replace it.

### AGENTS.md

Only what an agent needs and can't get from the code, the tests, the git history or a check. Good candidates: human decisions with no check behind them, external setup assumptions, workflow conventions. A constraint a check could enforce is a check, not a line here (SKILL.md Step 4).

**Never include:** commands from package.json, architecture descriptions, file structure, or links to `.rubstack/` files. AGENTS.md is a public committed file — hand-written references to private content don't belong there.

**Exception:** the doc-index block (`<!-- doctier:begin -->`…`<!-- doctier:end -->` in encrypted mode, `<!-- rubstack:docs:begin -->`…`<!-- rubstack:docs:end -->` in plain mode) is managed by the doc-index refresh — preserve it verbatim, never hand-edit or delete it. (Its `.rubstack/` paths are valid in every clone; the files exist as encrypted blobs.)

If nothing qualifies, leave AGENTS.md empty or with a single blank line. Every line is read on every task: shorter wins.

### Project sync standard

Verify: `CLAUDE.md` contains only `@AGENTS.md`, and `AGENTS.md` contains only judgment calls no check can enforce (or nothing). If either file drifts, restore it.

