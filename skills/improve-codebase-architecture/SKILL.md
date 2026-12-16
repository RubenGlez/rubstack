---
name: improve-codebase-architecture
description: Find deepening opportunities in a codebase, informed by the domain types, the product's vocabulary, and the decisions recorded in commits and checks. Use when the user wants to improve architecture, find refactoring opportunities, consolidate tightly-coupled modules, or make a codebase more testable and AI-navigable.
---

# Improve Codebase Architecture

Surface architectural friction and propose **deepening opportunities** — refactors that turn shallow modules into deep ones. The aim is testability and AI-navigability.

## Glossary

Use these terms exactly in every suggestion. Consistent language is the point — don't drift into "component," "service," "API," or "boundary." Full definitions in [LANGUAGE.md](LANGUAGE.md).

- **Module** — anything with an interface and an implementation (function, class, package, slice).
- **Interface** — everything a caller must know to use the module: types, invariants, error modes, ordering, config. Not just the type signature.
- **Implementation** — the code inside.
- **Depth** — leverage at the interface: a lot of behaviour behind a small interface. **Deep** = high leverage. **Shallow** = interface nearly as complex as the implementation.
- **Seam** — where an interface lives; a place behaviour can be altered without editing in place. (Use this, not "boundary.")
- **Adapter** — a concrete thing satisfying an interface at a seam.
- **Leverage** — what callers get from depth.
- **Locality** — what maintainers get from depth: change, bugs, knowledge concentrated in one place.

Key principles (see [LANGUAGE.md](LANGUAGE.md) for the full list):

- **Deletion test**: imagine deleting the module. If complexity vanishes, it was a pass-through. If complexity reappears across N callers, it was earning its keep.
- **The interface is the test surface.**
- **One adapter = hypothetical seam. Two adapters = real seam.**

This skill is _informed_ by the project's domain model. The domain types and the product's Vocabulary give names to good seams; past decisions, recorded in commit bodies and enforced by checks, are not re-litigated without reason.

## Process

### 1. Explore

Read the domain types and the Vocabulary in `.rubstack/product/product.md`. For the area you're touching, note the checks that pin its structure (import rules, architecture tests) and run [/why](../why/SKILL.md) on anything that looks deliberately shaped.

Then use the Agent tool with `subagent_type=Explore` to walk the codebase. Don't follow rigid heuristics — explore organically and note where you experience friction:

- Where does understanding one concept require bouncing between many small modules?
- Where are modules **shallow** — interface nearly as complex as the implementation?
- Where have pure functions been extracted just for testability, but the real bugs hide in how they're called (no **locality**)?
- Where do tightly-coupled modules leak across their seams?
- Which parts of the codebase are untested, or hard to test through their current interface?

Apply the **deletion test** to anything you suspect is shallow: would deleting it concentrate complexity, or just move it? A "yes, concentrates" is the signal you want.

### 2. Present candidates

Present candidates directly in the conversation as markdown. For each candidate:

- **Files** — which files/modules are involved
- **Problem** — why the current architecture is causing friction
- **Solution** — plain English description of what would change
- **Benefits** — explained in terms of locality and leverage, and how tests would improve
- **Recommendation strength** — one of `Strong`, `Worth exploring`, or `Speculative`

End with a **Top recommendation**: which candidate you'd tackle first and why.

**Use the domain types and the product's Vocabulary for the domain, and [LANGUAGE.md](LANGUAGE.md) vocabulary for the architecture.** If the domain has an `Order` type, talk about "the Order intake module" — not "the FooBarHandler," and not "the Order service."

**Recorded decisions**: if a candidate contradicts a decision in the record (a commit's `Why:`, a check that forbids it), only surface it when the friction is real enough to reopen it. Mark it clearly (e.g. _"contradicts the layering rule from `a1b2c3d`, but worth reopening because…"_). Don't list every theoretical refactor a recorded decision rules out.

Do NOT propose interfaces yet. After presenting candidates, ask the user: "Which of these would you like to explore?"

### 3. Grilling loop

Once the user picks a candidate, drop into a grilling conversation. Walk the design tree with them — constraints, dependencies, the shape of the deepened module, what sits behind the seam, what tests survive.

Side effects happen inline as decisions crystallize:

- **Naming a deepened module after a new concept, or sharpening a fuzzy one?** The name lives in the type. If it's a product term, add it to the Vocabulary in `.rubstack/product/product.md` too.
- **User rejects the candidate with a load-bearing reason?** Offer to encode it: _"Want me to add a check so future reviews can't re-suggest this?"_ (an import rule or architecture test whose failure message gives the reason), committed with a `Why:` body. Only offer when a future explorer would need it; skip ephemeral reasons ("not worth it right now") and self-evident ones. If no check can express it, it isn't recorded: a re-suggestion later is cheaper than prose that drifts.
- **Want to explore alternative interfaces for the deepened module?** See [INTERFACE-DESIGN.md](INTERFACE-DESIGN.md).
