# Dev Plan — Reference

## Interview Dimensions

### 1. Architecture
- What's the right high-level structure? (monolith, client-server, CLI, library, services, etc.)
- Where does state live and how does it flow through the system?
- What are the system boundaries — in scope vs. delegated to external services?

### 2. Tech stack
- What language(s) and runtime? Why — performance, ecosystem, team familiarity, product constraints? Defaults unless the product needs otherwise: Node.js on the current LTS, pnpm as the package manager.
- What framework, if any? Does the product's scale and complexity warrant one?
- What storage layer? Relational, document, key-value, file-based, or none?

### 3. Key libraries and tools
- For each major product feature in the roadmap, what specific library or tool handles it? Pick its latest stable version, and check its current official docs.
- What's the testing approach: which runner, and which driver reaches the user-facing surface for acceptance tests (Playwright for web, a PTY or plain process for a CLI, HTTP for an API, the exported API for a library)? Which criteria need another runner: the server's (pgTAP, Deno) for database rules and functions, an end-to-end one (Maestro for mobile, Playwright for web) for what only the running app shows? Set up each runner a must-have needs ([acceptance-tests.md](../_shared/acceptance-tests.md#where-they-live)).
- What build, bundling, or deployment tooling is needed?

### 4. Data model
- What are the core entities and their relationships? Encode business rules in structures (enums, state machines, tables, typed models), not scattered conditionals ([model-the-domain](../_shared/principles/model-the-domain.md)).
- What operations need to be fast? What can be slow?
- What's the expected data volume and growth trajectory?

### 5. Implementation approach
- Is this greenfield, extending existing code, or refactoring?
- What can be reused from the current codebase as-is?
- What needs to be removed, replaced, or significantly changed?
- What's the right order — what must exist before other things can be built?

### 6. Constraints
- What's the timeline or scope constraint?
- Solo or team? If team, what are the skill or ownership boundaries?
- What infrastructure is already in place and must be respected?

### 7. Visual design *(only if the product has a UI)*
- What is the color palette? Lead with a concrete proposal derived from `.rubstack/product/ux.md` — name the primary, secondary, accent, and neutral hex values.
- What is the type system? Propose specific font families and a scale (h1, body, label at minimum).
- What are the spacing and border-radius scales?
- Are there key components (button, card, input) whose token values should be pinned now?
- Does the stack export to Tailwind v4 CSS, Tailwind v3 JSON, or W3C DTCG format?

### 8. Key tradeoffs
- What's the highest-risk architectural decision, most likely to require revisiting? Can a check catch drift from it?
- Where is complexity being traded for simplicity (or vice versa), and is that the right call?
- What would you design differently with 10× the time or 10× the users?

---

## Gates

Each constraint from the interview becomes the cheapest check that fails on a violation, with an error that names the rule ([encode-lessons-in-structure](../_shared/principles/encode-lessons-in-structure.md)):

| Constraint | Check |
|---|---|
| Layering ("UI never imports the DB layer") | A lint import rule (`no-restricted-imports`, eslint-plugin-boundaries, import-linter, `depguard`) or an architecture test |
| A shape or state rule | A type that makes the bad state unrepresentable |
| One way to do X ("all dates through `formatDate`") | A lint rule banning the other ways |
| A performance budget | A test or CI step that measures it and fails over the budget |
| A dependency choice ("no moment.js") | A lint or a package-manager rule that rejects it |

Prove each check: introduce a violation, see it fail with the named rule, revert.

## DESIGN.md *(UI projects only)*

Written to the **repo root**, in the [DESIGN.md format](https://github.com/google-labs-code/design.md). The YAML front matter holds the exact token values and is what code and tools read; keep the prose to a few lines on the visual register. The reasons behind the palette and type go in the commit body.

```
---
name: [Product name]
colors:
  primary: "#..."
  secondary: "#..."
  accent: "#..."
  neutral: "#..."
typography:
  h1:
    fontFamily: ...
    fontSize: ...
  body-md:
    fontFamily: ...
    fontSize: ...
rounded:
  sm: ...
  md: ...
spacing:
  sm: ...
  md: ...
components:
  button-primary:
    backgroundColor: "{colors.accent}"
    textColor: "#..."
    rounded: "{rounded.sm}"
---

## Overview
One paragraph on the visual register.
```

Validate after writing: `npx --yes @google/design.md@0.2.0 lint DESIGN.md`, and add that command to the project's lint step so CI checks every later edit. If the stack has a token format (Tailwind theme, CSS variables), generate it from DESIGN.md rather than keeping two copies by hand.

## Acceptance test brief

One subagent per must-have feature. Give it the paths, not the contents, and this brief:

> Write the acceptance tests for the feature `[slug]` following `skills/_shared/acceptance-tests.md` in the rubstack plugin [absolute path]. The criteria, one test each: [the feature's Given/When/Then lines from the summary]. The domain types are in [path]; the product's vocabulary is in `.rubstack/product/product.md`. Put each criterion in the runner that can check it, per "Where they live" in that file: write only `[runner tree]/acceptance/[slug].[ext]` files, one per runner you use, drive the feature through [the surface: CLI, HTTP, browser, simulator, exported API], and mark every test with that runner's pending marker. Never write a stub for a criterion in a runner that can't check it. Run each file you can (an end-to-end flow needs a simulator or browser; if none is available, say so): every test must be reported as an expected failure, for the reason that the feature doesn't exist yet (a missing route, command or export), not a syntax or setup error. Do not write implementation code. Report the file path, the test names, and any criterion you couldn't express as a test, with why.

Do not write tests for should-have or nice-to-have features unless a must-have needs them.
