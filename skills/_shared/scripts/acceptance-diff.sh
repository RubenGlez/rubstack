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
# A file is pending while it carries the runner's expected-failure marker
# (skills/_shared/acceptance-tests.md).
PENDING_RE='test\.fail\(|\.failing\(|\.fails\(|xfail|#\[ignore|\.skip\(|t\.Skip\(|todo_start\(|ignore: *true|tags: *\[ *pending *\]'

git rev-parse --verify -q "$base^{commit}" >/dev/null || { echo "unknown ref: $base" >&2; exit 2; }

# Every acceptance file in the working tree, tracked or new: where a pending
# test moved to another runner is looked up by its criterion's name.
ACCEPTANCE_NOW=$(git ls-files --cached --others --exclude-standard 2>/dev/null | grep -E '(^|/)acceptance/[^/]+$')
export ACCEPTANCE_NOW

diff_acceptance_file() {
  PENDING_RE="$PENDING_RE" python3 - "$1" "$2" "$3" "$4" <<'PY'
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
    """Runners whose marker names no test: a Deno.test({...}) option belongs
    to its name."""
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

def marked(lines, file):
    """The tests each marker applies to: the test on its line or the next one
    for a decorator, the enclosing test for a call inside a body, or each
    statement inside a pgTAP TODO block."""
    if file.endswith(".sql"):
        return marked_sql(lines)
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
        for tok in re.finditer(r"'(?:''|[^'])*'|--[^\n]*|/\*[\s\S]*?\*/|;|[^';/-]+|-|/", text):
            t = tok.group(0)
            if t.startswith(("--", "/*")):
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
    return {flat(n) for _, n in test_starts(lines, file.endswith(".py"))}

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

def code_lines(lines, is_py=False):
    """Lines with comments stripped outside string literals, preserving indices."""
    out, in_block = [], False
    for l in lines:
        res, j, n = [], 0, len(l)
        while j < n:
            if in_block:
                end = l.find("*/", j)
                if end == -1:
                    j = n
                else:
                    in_block = False
                    j = end + 2
                continue
            c = l[j]
            if c in ("'", '"', "`"):
                k = j + 1
                while k < n:
                    if l[k] == "\\":
                        k += 2
                        continue
                    if l[k] == c:
                        k += 1
                        break
                    k += 1
                res.append(l[j:k])
                j = k
                continue
            if not is_py and l.startswith("//", j):
                break
            if is_py and c == "#":
                break
            if not is_py and l.startswith("/*", j):
                in_block = True
                j += 2
                continue
            res.append(c)
            j += 1
        out.append("".join(res))
    return out

group = re.compile(r"\bdescribe(?:\.\w+)*\s*\(")
def test_starts(lines, is_py=False):
    """(line, name) of every test, groups (describe) aside: a named call, or a
    Deno.test({ name, ... }) object."""
    clean = code_lines(lines, is_py)
    starts = []
    for i, l in enumerate(clean):
        m = testdef.search(l)
        if m and not group.search(l):
            starts.append((i, name(m)))
        elif not m and deno_test.search(l):
            for j in range(i, len(clean)):
                if j > i and deno_test.search(clean[j]):
                    break
                n = prop_name.search(clean[j])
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

def sql_assertion_name(text):
    if not sql_assertion.search(text):
        return None
    args = re.findall(r"'((?:''|[^'])*)'", text)
    return args[-1] if args else None

def marked_sql(lines):
    """Markers in a pgTAP file, keyed by criterion description when an assertion
    inside a TODO block declares one, matching sources()."""
    ids, todo, had = Counter(), False, False
    for _, text in sql_statements(lines):
        if todo_start.search(text):
            todo, had = True, False
        elif todo_end.search(text):
            if todo and not had:
                ids["TODO block: "] += 1
            todo = False
        elif todo:
            desc = sql_assertion_name(text)
            if desc:
                ids[desc] += 1
                had = True
                continue
            n = " ".join(norm(x) for x in text.splitlines() if norm(x) and not comment.match(norm(x)))
            if n and not plan.match(n):
                ids[n] += 1
                had = True
    if todo and not had:
        ids["TODO block: "] += 1
    return ids

# Only known stub/marker calls with string-only arguments count as stubs;
# unrecognized calls like setMode('strict') stay compared.
str_lit = r"""(?:'(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*"|`(?:\\.|[^`\\])*`)"""
stub_call = re.compile(
    rf"""(?:pending|(?:test|it)(?:\.\w+)*\.(?:fails?|failing|skip|fixme)|t\.Skip(?:Now)?|(?:pytest\.)?(?:xfail|skip)|(?:todo|unimplemented)!)"""
    rf"""\(\s*(?:{str_lit}\s*(?:,\s*{str_lit}\s*)*)?\)"""
)
deno_opt = (
    rf"""(?:\w+\s*:\s*(?:{str_lit}|true|false|\[[^\]]*\])"""
    r"""|(?:async\s+)?fn(?:\s*:\s*(?:async\s*)?\(\s*\)\s*=>|\s*\(\s*\))\s*\{\s*\})"""
)
stub_line = re.compile(
    rf"""^\s*(?:[)\}}\];,]*|{stub_call.pattern}\s*[;,]?|pass|\.\.\.|{deno_opt}\s*,?)\s*$"""
)
stub_stmt = re.compile(rf"^{stub_call.pattern}\s*;?$")

def strip_comments(line, is_py=False):
    return code_lines([line], is_py)[0]

js_header = re.compile(
    rf"""^(?:Deno\.)?(?:test|it)(?:\.\w+)*\s*\(\s*{str_lit}\s*,\s*"""
    r"""(?:\{[^}]*\}\s*,\s*)?(?:(?:async\s+)?(?:\([^)]*\)|[\w$]+)\s*=>|(?:async\s+)?function\s*\([^)]*\))\s*(.*)$"""
)
deno_obj_header = re.compile(r"^Deno\.test\s*\(\s*\{\s*(.*)$")
deno_opts_re = re.compile(rf"^\s*{deno_opt}(?:\s*,\s*{deno_opt})*\s*,?\s*$")
py_header = re.compile(r"^(?:async\s+)?def\s+test_\w+\s*\([^)]*\)\s*(?:->\s*[^:]+)?\s*:\s*(.*)$")
brace_header = re.compile(r"^(?:(?:pub\s+)?(?:async\s+)?fn\s+\w+|func\s+Test\w+)\s*\([^)]*\)\s*(?:->\s*[^{]+)?\s*\{\s*(.*)$")

def header_plain(line, is_py=False):
    """Whether the header line of a test contains only the test wrapper and,
    if inline, a stub body."""
    s = strip_comments(line, is_py).strip()
    m = deno_obj_header.match(s)
    if m:
        rest = m.group(1).strip()
        if not rest:
            return True
        if rest.endswith(",") and deno_opts_re.match(rest):
            return True
        m2 = re.match(r"^(.*?)\}\s*\)\s*;?$", rest)
        if not m2:
            return False
        inner = m2.group(1).strip()
        return not inner or bool(deno_opts_re.match(inner))
    m = js_header.match(s)
    if m:
        rest = m.group(1).strip()
        if not rest:
            return True
        if rest.startswith("{"):
            inner = rest[1:].strip()
            if not inner or re.match(r"^\}\s*\)\s*;?$", inner):
                return True
            m2 = re.match(r"^(.*?)\}\s*\)\s*;?$", inner)
            if m2:
                inner = m2.group(1).strip()
                return not inner or bool(stub_stmt.match(inner))
            return bool(stub_stmt.match(inner))
        m2 = re.match(r"^(.*?)\)\s*;?$", rest)
        return bool(m2 and stub_call.fullmatch(m2.group(1).strip()))
    if is_py:
        m = py_header.match(s)
        if m:
            rest = m.group(1).strip()
            return not rest or bool(stub_line.match(rest))
    m = brace_header.match(s)
    if m:
        rest = m.group(1).strip()
        if rest in ("", "}"):
            return True
        if rest.endswith("}"):
            rest = rest[:-1].strip()
        return bool(stub_line.match(rest))
    return False

def stub_only(lines, span, header, file):
    """Whether every line of a test's block, pending markers and header wrapper
    aside, is a stub's."""
    is_py = file.endswith(".py")
    if not header_plain(lines[header], is_py):
        return False
    for j in span:
        if j == header:
            continue
        s = strip_comments(lines[j], is_py)
        if lines[j].lstrip().startswith(("@", "#[")):
            if norm(s):
                return False
            continue
        if not stub_line.match(s):
            return False
    return True

pending_import = re.compile(
    rf"^(?:import\s+(?:\{{\s*pending\s*\}}|pending)\s+from\s+{str_lit}\s*;?"
    r"|import\s+pytest|from\s+pytest\s+import\s+(?:xfail|mark))$"
)
group_opener = re.compile(
    rf"^(?:describe|context|suite)(?:\.\w+)*\s*\(\s*{str_lit}\s*,\s*"
    r"(?:(?:async\s+)?\(\s*\)\s*=>|(?:async\s+)?function\s*\(\s*\))\s*\{\s*$"
)
group_closer = re.compile(r"^\}\s*\)\s*;?$")

def uncovered_lines(lines, skip):
    """Non-boilerplate lines outside moved test blocks in a deleted file."""
    uncovered, wrappers = [], 0
    for i, l in enumerate(lines):
        if i in skip:
            continue
        n = norm(l)
        if not n or comment.match(n) or plan.match(n) or pending_import.match(n):
            continue
        if group_opener.match(n):
            wrappers += 1
            continue
        if wrappers > 0 and group_closer.match(n):
            wrappers -= 1
            continue
        uncovered.append(n)
    return uncovered

old_m, new_m = marked(old_l, path), marked(new_l, path)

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
            else:
                desc = sql_assertion_name(text)
                if desc:
                    found.append((span, desc, todo, all(uses[j] == 1 for j in span)))
        return found
    marks = old_m if lines is old_l else new_m
    out = []
    for i, t in test_starts(lines, file.endswith(".py")):
        span = block(lines, i)
        out.append((span, t, bool(marks[t]), stub_only(lines, span, i, file)))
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

if status == "D" and moved and all_plain and all(t in moved for _, t, _, _ in sources(old_l, path)):
    if not uncovered_lines(old_l, moved_lines):
        print(f"MOVED     {path}: every criterion moved to " + ", ".join(sorted(set(moved.values()))))
        sys.exit(0)
for t, dest in sorted(moved.items()):
    print(f"MOVED     {path}: {flat(t)} -> {dest}")
if status == "D":
    for u in uncovered_lines(old_l, moved_lines):
        print(f"WEAKENED  {path}: removed or changed: {u}")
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
}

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
  out=$(diff_acceptance_file "$path" "$old" "$new" "$status")
  [ -n "$out" ] && echo "$out"
  grep -q '^WEAKENED' <<<"$out" && weakened=1
done < <(git diff --name-status -M "$base" -- 2>/dev/null)

exit "$weakened"
