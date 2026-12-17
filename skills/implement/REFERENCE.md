# Implement — Reference

## Subagent prompt contents

Subagents run in an **isolated git worktree** created from HEAD, so anything they must see has to be committed first (Step 3 guarantees it for HITL answers). Give them paths, never pasted files. Each prompt includes:

**1. The spec, by path**
"Your feature is `[slug]`. Its spec is `[test tree]/acceptance/[slug].[ext]`: every test there is a criterion. Read it first. Its roadmap entry in `.rubstack/product/roadmap.md` says why the feature exists."

**2. Context, by path**
```
Read before writing any code:
- skills/_shared/acceptance-tests.md in the rubstack plugin ([absolute path]): the rules for acceptance tests
- The domain types in [path], and the Vocabulary in .rubstack/product/product.md: use these names
- AGENTS.md: conventions that no check enforces
```

**3. Codebase orientation** (a short paragraph, not file contents)
Which directories the feature touches, what already exists to reuse, and which files siblings in this phase are likely to modify.

**4. Instructions**
```
Implement the feature as a vertical slice:
- Start from the user-facing entry point (UI, CLI command, or API endpoint) and trace
  the path through to the data layer, implementing only what this feature needs
- No shared infrastructure unless this feature requires it, no refactors unless the
  feature cannot work without them
- Touch only what the feature needs: match existing style, don't improve adjacent
  code, comments or formatting, and remove only what your own change left unused
- No speculative abstractions, options or configurability the tests don't ask for
- When adding a library, use its latest stable version and the repo's package
  manager (pnpm for new JavaScript projects); check its current API with Context7
  if available
- Read any file before modifying it: other agents may be working in parallel
- If you make a non-obvious choice (a library, a data shape, an approach you
  rejected), commit it with a body that has a Why: paragraph

Done means, in this order:
1. The static checks pass (typecheck, build, lint).
2. Every test in your acceptance files that runs here (the test runner, the
   server's runner) passes with its pending marker removed. An end-to-end flow
   that needs a simulator or a browser keeps its marker: /qa removes it after it
   passes on the real app. Removing the marker is the only change you may make:
   never edit, loosen, skip or delete an assertion or a test. If a test looks
   wrong, stop and report it as blocked with the test name and why.
3. The unit and integration tests near the code you touched still pass.
Do not boot the whole app or walk user flows: /qa does that.

If static checks or unrelated tests fail for reasons outside your change, say so
and continue. Never edit anything under .rubstack/.

Final message: `done` or `blocked`; the files you changed; for blocked, exactly
what is missing or which test you believe is wrong.
```

Do not hand a subagent other features' acceptance files unless its feature depends on them.
