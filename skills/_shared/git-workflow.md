# Git workflow

Every skill that commits, pushes or opens a pull request follows these rules.

- Never push to the default branch unless the user explicitly asks; work on a branch and open a PR. A `/ship` release is that explicit ask for its version bump and tag.
- Never run a git command that throws work away unless the user asked for that exact operation: a force push (`--force`, `-f`, a `+refspec`), `reset --hard`, `clean -f`, `branch -D`, `checkout .`, `restore .`, `stash drop` or `clear`, `reflog expire`. If one looks necessary, say what it would discard and ask.
- Never commit prototype code (`_prototype-*`, `_spike/`): `/prototype` gitignores it and deletes it.
- Never add `Co-Authored-By` lines to commit messages or PR descriptions.
- Merge a PR only after its checks pass: `gh pr checks <number> --watch --fail-fast`, or the GitHub MCP route in a cloud session ([github-access.md](github-access.md)). Never use `gh pr merge --admin` or `git push --no-verify`.

## The record

rubstack keeps no ADRs or architecture docs. A decision is recorded in two places, and [/why](../why/SKILL.md) reads them back:

- **What can be checked is a check.** A constraint someone could break by accident (a layering rule, a banned import, a performance budget, a behavior) becomes a test, type or lint in the same change, with a failure message that names the rule. Never write it down as prose instead.
- **Why lives in the commit.** A commit that makes a non-obvious choice (picked one library or shape over another, kept something that looks wrong, ruled an approach out) has a body with a `Why:` paragraph: what was chosen, what was rejected and the constraint or evidence that decided it. Obvious commits need no body.

The commit body is the durable copy; a PR body can be lost to a squash or a host move. In a public repo both are public: product strategy and competitor research stay in `.rubstack/product/`, never in a commit.

## PR bodies

Four sections, brief and without preamble:

- `## Why`: the goal and the decisions the change makes, copied from the commit bodies.
- `## Summary`: the smallest visual that makes the change clear (a `diff` of a file or call tree, pseudocode, a Mermaid diagram), with a line or two of text.
- `## Evidence`: before and after (a screenshot for visual changes, otherwise the test or command that failed and now passes).
- `## Merge danger`: one-way or two-way door (can it be rolled back cheaply?) and the blast radius (who or what could break).
