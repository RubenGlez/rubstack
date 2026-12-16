# Review diff reference

## Smell baseline

From Fowler's *Refactoring* (ch. 3). Always a judgement call, labelled "possible X", never a hard violation. A documented repo standard that endorses the pattern suppresses it.

| Smell | What it is | Fix |
|---|---|---|
| Mysterious Name | Name doesn't reveal what it does or holds | Rename; if no honest name comes, the design is murky |
| Duplicated Code | Same logic shape in more than one hunk or file | Extract the shared shape |
| Feature Envy | Function reaches into another object's data more than its own | Move it onto that data |
| Data Clumps | Same few fields or params keep travelling together | Bundle them into one type |
| Primitive Obsession | A string or number standing in for a domain concept | Give the concept its own small type |
| Repeated Switches | Same `switch`/`if` cascade on the same type in several places | One shared map, or polymorphism |
| Shotgun Surgery | One logical change forces edits across many files | Gather what changes together into one module |
| Divergent Change | One module edited for several unrelated reasons | Split so each changes for one reason |
| Speculative Generality | Params, hooks or abstractions the spec doesn't need | Delete; inline until a real need shows |
| Message Chains | Long `a.b().c().d()` navigation | Hide the walk behind one method |
| Middle Man | Function or class that mostly delegates | Call the real target directly |
| Refused Bequest | Subclass ignores most of what it inherits | Use composition |

## Standards brief

> Review this diff for conformance only. Report, per file and hunk: (a) every place it breaks a documented standard, citing the file and the rule, (b) any baseline smell, named and with the hunk quoted, and (c) the record: a non-obvious choice (a new dependency, a rejected approach, code that looks wrong on purpose) whose commit has no `Why:` body; new prose (a doc, an AGENTS.md line, a comment) stating a rule a test, type or lint could enforce; a comment that narrates what the code does. Mark documented-standard breaches as hard or judgement; baseline smells are always judgement. A documented standard overrides the baseline. Skip anything a linter or typechecker enforces. Don't comment on whether the feature is correct. Read-only: don't edit files. Under 400 words.

Paste the smell table above into the brief; the subagent can't see this file otherwise.

## Spec brief

> Review this diff against the spec only. The spec is the feature's acceptance tests at the fixed point plus its roadmap entry. Report: (a) a test that was weakened between the fixed point and HEAD (an assertion loosened or removed, a test deleted or skipped, a "then" changed) without a commit body explaining a behavior change, (b) a test whose expected-failure marker was removed but that passes without the behavior it names (it asserts on a stub, a mock or an internal), (c) roadmap behavior no test asserts, (d) behavior in the diff that no test or roadmap entry asked for (scope creep). Quote the test name or roadmap line for each finding. Don't comment on style. Read-only: don't edit files. Under 400 words.
