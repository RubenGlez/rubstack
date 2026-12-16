#!/usr/bin/env bash
# Show rubstack workflow state at session start.
# SessionStart — no stdin. Exits 0 always.
#
# Feature status is read from the acceptance tests, never from a doc:
# a file still carrying an expected-failure marker is pending
# (skills/_shared/acceptance-tests.md keeps the same pattern).

DOCS=".rubstack"
PENDING_RE='test\.fail\(|\.failing\(|\.fails\(|xfail|#\[ignore|\.skip\(|t\.Skip\('

if [ -d .harness ] && [ ! -d "$DOCS" ]; then
  echo "rubstack: this repo still uses the harness layout (.harness/) — run /migrate-docs to move it to .rubstack/"
  exit 0
fi

in_git=0
git rev-parse --is-inside-work-tree &>/dev/null && in_git=1

acceptance=""
[ "$in_git" = 1 ] && acceptance=$(git ls-files 2>/dev/null | grep -E '(^|/)acceptance/[^/]+$')

[ ! -d "$DOCS" ] && [ -z "$acceptance" ] && exit 0

echo "┌─ rubstack ──────────────────────────────────────────────┐"

if [ -n "$acceptance" ]; then
  total=$(printf '%s\n' "$acceptance" | wc -l | tr -d ' ')
  pending=$(printf '%s\n' "$acceptance" | while IFS= read -r f; do
    [ -f "$f" ] && grep -lE "$PENDING_RE" "$f" 2>/dev/null
  done | wc -l | tr -d ' ')
  echo "│  Features : $((total - pending)) done · ${pending} pending (acceptance tests)"
fi

legacy=""
for d in engineering adr qa product/CONTEXT.md; do
  [ -e "$DOCS/$d" ] && legacy="$legacy $DOCS/$d"
done
[ -n "$legacy" ] && echo "│  ⚠ engineering docs to dissolve:${legacy} — run /migrate-docs"

# .rubstack/ must be git-tracked (plaintext in private repos, doctier in public ones)
if [ "$in_git" = 1 ] && [ -d "$DOCS" ]; then
  if git check-ignore -q "$DOCS" 2>/dev/null || [ -z "$(git ls-files "$DOCS" 2>/dev/null)" ]; then
    echo "│  ⚠ .rubstack/ not git-tracked — run /migrate-docs to track it"
  fi
fi

echo "└─────────────────────────────────────────────────────────┘"
exit 0
