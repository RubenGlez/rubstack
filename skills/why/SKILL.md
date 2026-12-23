---
name: why
description: Answer "why does X work this way", "why did we pick Y", or "was this on purpose" from the project's record (commits, PRs, issues, product docs), not from the code. Use for design rationale, regressions, and before changing something that looks wrong but might be deliberate. For how code works, use /zoom-out.
---

# Why

rubstack keeps no ADRs or architecture docs. A decision's reason lives in the commit and PR that made it ([git-workflow.md](../_shared/git-workflow.md)), and its constraint, where one could be encoded, lives in a test, type or lint. This skill reads that record back.

1. **Pin the target**: a file, symbol, behavior, dependency or config value. If the question is vague, state your reading of it and go on.
2. **Find the commits that introduced and changed it.** Use what fits: `git log -S'<symbol>' --format='%h %ad %s' --date=short`, `git log -G'<regex>'`, `git log --follow -- <path>`, `git blame -w -C <path>` on the lines in question, then `git show <sha>` for each hit's full message and diff. Read the commit bodies: the `Why:` paragraph is the record.
3. **Read the PR and issue discussion** for those commits ([github-access.md](../_shared/github-access.md)): the PR body's `## Why`, review threads, linked issues. A squash merge keeps the PR number in the subject.
4. **Check the encodings**: a test, type or lint that pins the behavior is a decision someone made enforceable. Its failure message or test name is part of the answer.
5. **Dissolved docs**: a project that used rubstack before 0.2.0 had ADRs and architecture notes. Their reasons went into the dissolving commit's body (`git log --grep 'ADR '`), and the originals stay in history: `git log --diff-filter=D --name-only -- .rubstack/` finds them, `git show <sha>^:<path>` prints one.
6. **Product reasons** live in `.rubstack/product/` (audience, scope, what was ruled out). Read it when the question is about what the product does, not how ([unlock them first](../_shared/doc-store.md#unlock-before-use) in a repo with `.doctier.yml`).
7. **Answer**: the decision, who made it and when, and the reason, each claim citing its source (`a1b2c3d`, `PR #42`, `tests/acceptance/export.spec.ts`). Label anything you inferred as an inference. Say plainly what the record does not answer, and if it is silent, say the behavior looks accidental rather than inventing a reason.
