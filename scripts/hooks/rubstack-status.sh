#!/usr/bin/env bash
# Show rubstack workflow state and the next skill at session start.
# SessionStart — no stdin. Exits 0 always.
#
# Everything is read from the repo, never from a status doc: feature status
# from acceptance test markers (skills/_shared/acceptance-tests.md), planned
# features from the roadmap's slugs.

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
# shellcheck source=../../skills/_shared/scripts/acceptance-lib.sh
. "$PLUGIN_ROOT/skills/_shared/scripts/acceptance-lib.sh" 2>/dev/null || exit 0

DOCS=".rubstack"
ROADMAP="$DOCS/product/roadmap.md"

git rev-parse --is-inside-work-tree &>/dev/null || exit 0
acceptance=$(acceptance_files)
[ ! -d "$DOCS" ] && [ -z "$acceptance" ] && exit 0

next=""
suggest() { [ -z "$next" ] && next="$1"; }

echo "┌─ rubstack ──────────────────────────────────────────────┐"

# The docs rubstack (and harness before it) wrote before 0.2.0, and an untracked
# doc store. Only these:
# other files under engineering/ or qa/ may be operational references a project
# keeps on purpose (a release runbook, QA accounts, data a script reads).
legacy=""
for d in engineering/features.md engineering/features engineering/architecture.md engineering/implementation-plan.md \
         adr qa/report.md product/CONTEXT.md; do
  [ -e "$DOCS/$d" ] && legacy="$legacy $DOCS/$d"
done
if [ -n "$legacy" ]; then
  echo "│  ⚠ engineering docs to dissolve:${legacy}"
  suggest "/migrate-docs"
fi
if [ -d "$DOCS" ] && { git check-ignore -q "$DOCS" 2>/dev/null || [ -z "$(git ls-files "$DOCS" 2>/dev/null)" ]; }; then
  echo "│  ⚠ .rubstack/ not git-tracked"
  suggest "/migrate-docs"
fi

# Product docs
if [ -d "$DOCS" ] && [ ! -f "$DOCS/product/product.md" ]; then
  if [ -f "$DOCS/product/idea.md" ]; then suggest "/product-plan"; else suggest "/ideate, or /product-plan if the idea is settled"; fi
fi

# Features: done and pending from the tests, unplanned from the roadmap
# A feature may have a file per runner; it is pending while any of them is marked.
pending=0; total=0; slugs=""
if [ -n "$acceptance" ]; then
  counts=$(while IFS= read -r f; do
    m=0; [ -f "$f" ] && grep -qE "$PENDING_RE" "$f" 2>/dev/null && m=1
    echo "$(acceptance_slug "$f") $m"
  done <<< "$acceptance" | awk '{ if (!($1 in s) || $2 > s[$1]) s[$1] = $2 }
    END { t = 0; p = 0; for (k in s) { t++; p += s[k]; printf "%s ", k }; print "|" t "|" p }')
  slugs=${counts%%|*}
  total=$(cut -d'|' -f2 <<<"$counts"); pending=$(cut -d'|' -f3 <<<"$counts")
fi
unplanned=0
if [ -f "$ROADMAP" ] && ! head -c 40 "$ROADMAP" | grep -q 'AGE ENCRYPTED'; then
  for s in $(sed -nE 's/^[[:space:]]*- \[ \] `([a-z0-9_-]+)`.*/\1/p' "$ROADMAP" | tr '_' '-'); do
    case " $slugs " in *" $s "*) ;; *) unplanned=$((unplanned + 1)) ;; esac
  done
fi
if [ "$total" -gt 0 ] || [ "$unplanned" -gt 0 ]; then
  echo "│  Features : $((total - pending)) done · ${pending} pending · ${unplanned} without tests"
fi
[ "$unplanned" -gt 0 ] && suggest "/dev-plan"
if [ "$pending" -gt 1 ]; then suggest "/implement"
elif [ "$pending" -eq 1 ]; then suggest "/implement, or /task if it is small"
fi
[ "$total" -gt 0 ] && suggest "/qa on the real app if nobody has since the last merge, then /ship"

[ -n "$next" ] && echo "│  Next     : $next"
echo "└─────────────────────────────────────────────────────────┘"
exit 0
