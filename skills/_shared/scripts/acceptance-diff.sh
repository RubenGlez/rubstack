#!/usr/bin/env bash
# List what changed in the acceptance tests since a fixed point, and flag
# anything that weakens them (skills/_shared/acceptance-tests.md).
#
# Usage: acceptance-diff.sh <base-ref>
#   WEAKENED  a code line removed or changed (comments and markers aside;
#             a marked test included), a file deleted or moved out of acceptance/,
#             or a skip/expected-failure marker added to a test
#   DONE      a file lost its marker: the feature now claims to be done
#   MOVED     a pending test (or a whole file of them) left this file, and its
#             criterion, by name, is in another acceptance file: the runner
#             that can check it
#   ADDED     a new acceptance file
# Exits 1 when anything is WEAKENED. That is legitimate only for a behavior
# change whose commit body says why; otherwise it is a regression.

set -uo pipefail
base="${1:?usage: acceptance-diff.sh <base-ref>}"
# shellcheck source=acceptance-lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/acceptance-lib.sh"

git rev-parse --verify -q "$base^{commit}" >/dev/null || { echo "unknown ref: $base" >&2; exit 2; }

# Every acceptance file in the working tree, tracked or new: where a pending
# test moved to another runner is looked up by its criterion's name.
ACCEPTANCE_NOW=$(git ls-files --cached --others --exclude-standard 2>/dev/null | grep -E '(^|/)acceptance/[^/]+$')
export ACCEPTANCE_NOW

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
  esac
  if [ "$in_new" = 0 ]; then echo "WEAKENED  $old_path: moved out of acceptance/ to $path"; weakened=1; continue; fi
  if [ "$in_old" = 0 ]; then echo "ADDED     $path"; continue; fi
  old=$(git show "$base:$old_path" 2>/dev/null) || old=""
  new=""
  [ "$status" = D ] || new=$(cat "$path" 2>/dev/null) || new=""
  out=$(PENDING_RE="$PENDING_RE" python3 - "$path" "$old" "$new" "$status" <<'PY'
import os, re, sys
from collections import Counter
path, old, new, status = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
pending = re.compile(os.environ["PENDING_RE"])
# Every line of an acceptance test is the spec: setup, actions and assertions
# alike. Only blank lines, comments and markers may go.
comment = re.compile(r"^(//|#|/\*|\*|--)")
# pgTAP's plan(n) only counts the assertions, which are compared one by one.
plan = re.compile(r"^select\s+plan\s*\(\s*\d+\s*\)\s*;?$", re.I)
testdef = re.compile(r"""\b(?:test|it|describe)(?:\.\w+)*\s*\(\s*(['"`])((?:\\.|(?!\1).)+)\1|def (test_\w+)|fn (\w+)|func (Test\w+)""")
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
prop_name = re.compile(r"""\bname\s*:\s*(['"`])((?:\\.|(?!\1).)+)\1""")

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

def flat(text):
    """Text as a criterion name appears in any runner: quotes unescaped,
    whitespace collapsed."""
    return " ".join(text.replace("''", "'").replace("\\'", "'").replace('\\"', '"').split())

sql_assertion = re.compile(r"^\s*select\s+\w+\s*\(", re.I)
yaml_name = re.compile(r"^\s*name:\s*(.+?)\s*$", re.M)
def criteria(text, file):
    """The criterion names a file declares, and nothing else it merely
    mentions: a test's name, a Deno test's name:, a Maestro flow's name:, or
    a pgTAP assertion's description (its last string argument)."""
    if file.endswith((".yaml", ".yml")):
        return {flat(m.group(1).strip("'\"")) for m in yaml_name.finditer(text)}
    if file.endswith(".sql"):
        found, statement, args = set(), "", []
        for tok in re.finditer(r"'(?:''|[^'])*'|--[^\n]*|;|[^';-]+|-", text):
            t = tok.group(0)
            if t.startswith("--"):
                continue
            if t == ";":
                if args and sql_assertion.search(statement):
                    found.add(flat(args[-1]))
                statement, args = "", []
                continue
            if t.startswith("'"):
                args.append(t[1:-1])
            statement += t
        return found
    lines = text.splitlines()
    return {flat(n) for _, n in test_starts(lines)}

def elsewhere(name):
    """The other acceptance file that holds exactly this criterion, if any."""
    want = flat(name)
    for f in os.environ.get("ACCEPTANCE_NOW", "").splitlines():
        if f == path:
            continue
        try:
            if want in criteria(open(f, encoding="utf-8", errors="replace").read(), f):
                return f
        except OSError:
            pass
    return None

group = re.compile(r"\bdescribe(?:\.\w+)*\s*\(")
def test_starts(lines):
    """(line, name) of every test, groups (describe) aside: a named call, or a
    Deno.test({ name, ... }) object."""
    starts = []
    for i, l in enumerate(lines):
        m = testdef.search(l)
        if m and not group.search(l):
            starts.append((i, name(m)))
        elif not m and deno_test.search(l):
            for j in range(i, len(lines)):
                if j > i and deno_test.search(lines[j]):
                    break
                n = prop_name.search(lines[j])
                if n:
                    starts.append((i, n.group(2)))
                    break
    return starts

opener, closer = re.compile(r"[({\[]"), re.compile(r"[)}\]]")
# String literals and comments, whose brackets are text, not code.
quoted = re.compile(r"""(['"`])(?:\\.|(?!\1).)*\1|//.*|#.*|/\*.*?\*/""")
def block(lines, i):
    """Line numbers of the test that starts at line i: until its brackets
    close, or its indented body ends, and never past the next test."""
    span, depth, opened = [], 0, False
    indent = len(lines[i]) - len(lines[i].lstrip())
    by_indent = lines[i].rstrip().endswith(":")
    for j in range(i, len(lines)):
        l = lines[j]
        if j > i and (testdef.search(l) or deno_test.search(l)):
            break
        if j > i and by_indent and l.strip() and len(l) - len(l.lstrip()) <= indent:
            break
        span.append(j)
        if by_indent:
            continue
        code = quoted.sub("", l)
        depth += len(opener.findall(code)) - len(closer.findall(code))
        opened = opened or bool(opener.search(code))
        if opened and depth <= 0:
            break
    while span and i > 0 and lines[i - 1].lstrip().startswith(("@", "#[")):
        i -= 1
        span.insert(0, i)
    return span

old_l, new_l = old.splitlines(), new.splitlines()
old_m, new_m = marked(old_l), marked(new_l)

# A pending test that left this file and whose criterion is now in another
# acceptance file moved to the runner that can check it. Its lines are not a
# weakening; a marked test that vanished from every file still is.
def sql_statements(lines):
    """(line numbers, text) of each SQL statement, split on ';' outside quotes."""
    out, span, text, quoted = [], [], "", False
    for i, l in enumerate(lines):
        span.append(i)
        j = 0
        while j < len(l):
            c = l[j]
            if not quoted and l.startswith("--", j):
                break
            text += c
            if c == "'":
                quoted = not quoted
            elif c == ";" and not quoted:
                out.append((span, text))
                span, text = ([i] if l[j + 1:].strip() else []), ""
            j += 1
        text += "\n"
    if text.strip():
        out.append((span, text))
    return out

# A line of a pending stub: nothing that checks anything. Closing brackets, a
# call whose arguments are only strings (pending('...'), test.fail()), and a
# Deno test's options with an empty fn.
stub_line = re.compile(r"""^\s*(?:[)}\];,]*|[\w.]+\(\s*(?:(['"`])(?:\\.|(?!\1).)*\1\s*,?\s*)*\)\s*[;,]?"""
                       r"""|\w+\s*:\s*(?:(['"`])(?:\\.|(?!\2).)*\2|true|false|\[[^\]]*\])\s*,?"""
                       r"""|(?:async\s+)?fn(?:\s*:\s*(?:async\s*)?\(\s*\)\s*=>|\s*\(\s*\))\s*\{\s*\}\s*,?)\s*$""")

def stub_only(lines, span, header):
    """Whether every line of a test's block, its first line aside, is a stub's."""
    return all(stub_line.match(re.sub(r"//.*|/\*.*?\*/", "", lines[j]))
               for j in span if j != header and not lines[j].lstrip().startswith(("@", "#[")))

def sources(lines, file):
    """(line numbers, criterion, pending, plain) of every criterion a file
    declares: a test and its block, a Maestro flow (the whole file), a pgTAP
    assertion (pending inside a TODO block). Plain means its lines hold that
    criterion alone, so they can leave with it: a test that is only a stub,
    an assertion that shares no line with another statement."""
    if file.endswith((".yaml", ".yml")):
        text = "\n".join(lines)
        m = yaml_name.search(text)
        return [(list(range(len(lines))), m.group(1).strip("'\""), bool(pending.search(text)), True)] if m else []
    if file.endswith(".sql"):
        statements = sql_statements(lines)
        uses = Counter(j for span, _ in statements for j in span)
        found, todo = [], False
        for span, text in statements:
            if todo_start.search(text):
                todo = True
            elif todo_end.search(text):
                todo = False
            elif sql_assertion.search(text):
                args = re.findall(r"'((?:''|[^'])*)'", text)
                if args:
                    found.append((span, args[-1], todo, all(uses[j] == 1 for j in span)))
        return found
    marks = old_m if lines is old_l else new_m
    out = []
    for i, t in test_starts(lines):
        span = block(lines, i)
        out.append((span, t, bool(marks[t]), stub_only(lines, span, i)))
    return out

still_here = criteria(new, path)
moved, moved_lines, all_plain = {}, set(), True
for span, t, is_pending, plain in sources(old_l, path):
    if not is_pending or flat(t) in still_here:
        continue
    dest = elsewhere(t)
    if dest:
        moved[t] = dest
        if plain:
            moved_lines.update(span)
        else:
            all_plain = False

if moved and all_plain and not sources(new_l, path) and all(t in moved for _, t, _, _ in sources(old_l, path)):
    print(f"MOVED     {path}: every criterion moved to " + ", ".join(sorted(set(moved.values()))))
    sys.exit(0)
for t, dest in sorted(moved.items()):
    print(f"MOVED     {path}: {flat(t)} -> {dest}")
if status == "D":
    print(f"WEAKENED  {path}: file deleted")
    sys.exit(0)

kept = Counter(norm(l) for l in new_l)
for i, l in enumerate(old_l):
    if i in moved_lines:
        continue
    n = norm(l)
    if kept[n]:
        kept[n] -= 1
    elif n and not comment.match(n) and not plan.match(n):
        print(f"WEAKENED  {path}: removed or changed: {n}")
left_m = old_m - Counter(moved.keys())
if left_m and not new_m:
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
