#!/usr/bin/env bash
# List what changed in the acceptance tests since a fixed point, and flag
# anything that weakens them (skills/_shared/acceptance-tests.md).
#
# Usage: acceptance-diff.sh <base-ref>
#   WEAKENED  a test or assertion line removed or changed, a file deleted,
#             or a skip/expected-failure marker added to an existing file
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
  case "$status" in R*) path="$rest" ;; esac
  grep -qE '(^|/)acceptance/[^/]+$' <<<"$path" || continue
  case "$status" in
    A) echo "ADDED     $path"; continue ;;
    D) echo "WEAKENED  $path: file deleted"; weakened=1; continue ;;
  esac
  old=$(git show "$base:$path" 2>/dev/null) || old=""
  new=$(cat "$path" 2>/dev/null) || new=""
  out=$(PENDING_RE="$PENDING_RE" python3 - "$path" "$old" "$new" <<'PY'
import os, re, sys
from collections import Counter
path, old, new = sys.argv[1], sys.argv[2], sys.argv[3]
pending = re.compile(os.environ["PENDING_RE"])
keyline = re.compile(r"\b(test|it|describe)\s*\(|def test_|fn \w+|func Test|expect\s*\(|assert|\.to[A-Z]\w*\(|should")
norm = lambda l: " ".join(l.split())
old_l, new_l = old.splitlines(), new.splitlines()
added = Counter(norm(l) for l in new_l)
for l in old_l:
    n = norm(l)
    if added[n]:
        added[n] -= 1
    elif keyline.search(l) and not pending.search(l):
        print(f"WEAKENED  {path}: removed or changed: {n}")
old_marked = any(pending.search(l) for l in old_l)
new_marked = any(pending.search(l) for l in new_l)
if old_marked and not new_marked:
    print(f"DONE      {path}: marker removed")
old_count = sum(1 for l in old_l if pending.search(l))
new_count = sum(1 for l in new_l if pending.search(l))
if new_count > old_count and old_l:
    print(f"WEAKENED  {path}: {new_count - old_count} skip or expected-failure marker(s) added")
PY
)
  [ -n "$out" ] && echo "$out"
  grep -q '^WEAKENED' <<<"$out" && weakened=1
done < <(git diff --name-status -M "$base" -- 2>/dev/null)

exit "$weakened"
