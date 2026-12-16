#!/usr/bin/env bash
# List what changed in the acceptance tests since a fixed point, and flag
# anything that weakens them (skills/_shared/acceptance-tests.md).
#
# Usage: acceptance-diff.sh <base-ref>
#   WEAKENED  a code line removed or changed (comments and markers aside;
#             a marked test included), a file deleted or moved out of acceptance/,
#             or a skip/expected-failure marker added to a test
#   DONE      a file lost its marker: the feature now claims to be done
#   ADDED     a new acceptance file
# Exits 1 when anything is WEAKENED. That is legitimate only for a behavior
# change whose commit body says why; otherwise it is a regression.

set -uo pipefail
base="${1:?usage: acceptance-diff.sh <base-ref>}"
# shellcheck source=acceptance-lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/acceptance-lib.sh"

git rev-parse --verify -q "$base^{commit}" >/dev/null || { echo "unknown ref: $base" >&2; exit 2; }

weakened=0
while IFS=$'\t' read -r status path rest; do
  [ -n "$path" ] || continue
  old_path="$path"
  case "$status" in R*) path="$rest" ;; esac
  in_old=0; in_new=0
  grep -qE '(^|/)acceptance/[^/]+$' <<<"$old_path" && in_old=1
  grep -qE '(^|/)acceptance/[^/]+$' <<<"$path" && in_new=1
  [ $((in_old + in_new)) -gt 0 ] || continue
  case "$status" in
    A) echo "ADDED     $path"; continue ;;
    D) echo "WEAKENED  $path: file deleted"; weakened=1; continue ;;
  esac
  if [ "$in_new" = 0 ]; then echo "WEAKENED  $old_path: moved out of acceptance/ to $path"; weakened=1; continue; fi
  if [ "$in_old" = 0 ]; then echo "ADDED     $path"; continue; fi
  old=$(git show "$base:$old_path" 2>/dev/null) || old=""
  new=$(cat "$path" 2>/dev/null) || new=""
  out=$(PENDING_RE="$PENDING_RE" python3 - "$path" "$old" "$new" <<'PY'
import os, re, sys
from collections import Counter
path, old, new = sys.argv[1], sys.argv[2], sys.argv[3]
pending = re.compile(os.environ["PENDING_RE"])
# Every line of an acceptance test is the spec: setup, actions and assertions
# alike. Only blank lines, comments and markers may go.
comment = re.compile(r"^(//|#|/\*|\*|--)")
testdef = re.compile(r"""\b(?:test|it|describe)(?:\.\w+)*\s*\(\s*(['"`])(.+?)\1|def (test_\w+)|fn (\w+)|func (Test\w+)""")
# A marker is a modifier on a test, not part of it: strip it before comparing,
# so removing one is not a removed line and deleting a marked test is.
modifier = re.compile(r"\.(?:fails?|failing|skip)\s*\(")
standalone = re.compile(r"@pytest\.mark\.xfail(?:\([^)]*\))?|(?:pytest\.)?xfail\([^)]*\)|#\[ignore[^\]]*\]|t\.Skip\([^)]*\)"
                        r"|(?:SELECT\s+)?todo_(?:start|end)\([^)]*\)\s*;?|ignore:\s*true\s*,?|tags:\s*\[\s*pending\s*\]")
# Playwright's in-body form, test.fail() or test.skip(cond, 'why'): a statement
# whose first argument is not a test name.
inline = re.compile(r"""^\s*(?:test|it)(?:\.\w+)*\.(?:fails?|skip)\s*\(\s*(?!['"`])""")
def norm(l):
    if inline.search(l):
        return ""
    return " ".join(standalone.sub("", modifier.sub("(", l)).split())

def name(m):
    return next(g for g in m.groups()[1:] if g)

todo_start = re.compile(r"todo_start\s*\(")
todo_end = re.compile(r"todo_end\s*\(")
deno_test = re.compile(r"\bDeno\.test\s*\(")
prop_name = re.compile(r"""\bname\s*:\s*(['"`])(.+?)\1""")

def owner(lines, i):
    """Runners whose marker names no test: a pgTAP TODO block covers the
    assertions up to todo_end, a Deno.test({...}) option belongs to its name."""
    if todo_start.search(lines[i]):
        covered = []
        for x in lines[i + 1:]:
            if todo_end.search(x):
                break
            n = norm(x)
            if n and not comment.match(n):
                covered.append(n)
        return "TODO block: " + " | ".join(covered)
    start = next((j for j in range(i, -1, -1) if deno_test.search(lines[j])), None)
    if start is None or testdef.search(lines[start]):
        return None
    for j in range(start, len(lines)):
        if j > start and deno_test.search(lines[j]):
            break
        m = prop_name.search(lines[j])
        if m:
            return m.group(2)
    return None

def marked(lines):
    """The tests each marker applies to: the test on its line or the next one
    for a decorator, the enclosing test for a call inside a body."""
    ids = Counter()
    for i, l in enumerate(lines):
        if not pending.search(l):
            continue
        own = owner(lines, i)
        if own:
            ids[own] += 1
            continue
        body_call = not testdef.search(l) and not l.lstrip().startswith(("@", "#["))
        span = range(i, -1, -1) if body_call else range(i, min(i + 6, len(lines)))
        m = next((testdef.search(lines[j]) for j in span if testdef.search(lines[j])), None)
        ids[name(m) if m else (norm(l) or l.strip())] += 1
    return ids

old_l, new_l = old.splitlines(), new.splitlines()
kept = Counter(norm(l) for l in new_l)
for l in old_l:
    n = norm(l)
    if kept[n]:
        kept[n] -= 1
    elif n and not comment.match(n):
        print(f"WEAKENED  {path}: removed or changed: {n}")
old_m, new_m = marked(old_l), marked(new_l)
if old_m and not new_m:
    print(f"DONE      {path}: marker removed")
if old_l:
    for t in sorted(new_m - old_m):
        print(f"WEAKENED  {path}: marker added to {t}")
PY
)
  [ -n "$out" ] && echo "$out"
  grep -q '^WEAKENED' <<<"$out" && weakened=1
done < <(git diff --name-status -M "$base" -- 2>/dev/null)

exit "$weakened"
