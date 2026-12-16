# Writing docs

Rules for any skill that writes or updates documentation: README, CHANGELOG, AGENTS.md, DESIGN.md, `.rubstack/product/` docs, commit bodies, release notes, announcements.

**Style**
- Simple language and a casual tone. No em-dashes; use commas or semicolons.
- Clear and direct; no intros or outros.
- Write as a human author would: no internal reasoning, conversation context, or agent decision-making.

**What to document**
- Before writing a sentence for agents, ask whether a test, type or lint could say it instead ([encode-lessons-in-structure](principles/encode-lessons-in-structure.md)). If one could, write the check and not the sentence. Never keep both.
- Never write down what the code already says: structure, stack, file layout, commands in a manifest, what a function does. Agents read the code.
- A decision's reason goes in its commit body ([git-workflow.md](git-workflow.md)), not in a doc. Comments in code are for constraints the code can't express and can't enforce (a workaround for an external bug, a vendor limit), not for narration.
- After a user-facing change, update the docs users read: README, CHANGELOG, `docs/` or a wiki.
- Say each thing once; don't duplicate what another doc already covers. Don't add new doc files unless asked.

**AGENTS.md and CLAUDE.md**
- `AGENTS.md` holds only what an agent needs and can't get from the code, the tests, the git history or `.rubstack/product/`: human decisions with no check behind them, external setup assumptions, workflow conventions. Shorter is better; every line is read on every task.
- A project's `CLAUDE.md` contains only `@AGENTS.md`, so every agent reads the same source.
