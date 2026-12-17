#!/usr/bin/env bash
# Smoke tests for the rubstack plugin: manifest, skills, and hooks.
# Runs in isolated temp dirs — nothing in your real HOME is touched.
#
# Usage: bash tests/smoke.sh
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOKS="$ROOT/scripts/hooks"

PASS=0; FAIL=0
CLEANUP_DIRS=()
trap 'rm -rf "${CLEANUP_DIRS[@]:-}"' EXIT

_green() { printf '\033[32m%s\033[0m' "$*"; }
_red()   { printf '\033[31m%s\033[0m' "$*"; }
pass() { printf '  %s  %s\n' "$(_green ✓)" "$1"; PASS=$((PASS+1)); }
fail() { printf '  %s  %s\n' "$(_red   ✗)" "$1"; FAIL=$((FAIL+1)); }
section() { echo ""; echo "$1"; printf '─%.0s' $(seq 1 ${#1}); echo; }
check() {
  local desc="$1"; shift
  if "$@" >/dev/null 2>&1; then pass "$desc"; else fail "$desc"; fi
}
tmpdir() { local d; d=$(mktemp -d); CLEANUP_DIRS+=("$d"); echo "$d"; }

# Feed a Bash tool call to a PreToolUse hook; returns the hook's exit code.
bash_hook() { printf '%s' "{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":$(python3 -c 'import json,sys; print(json.dumps(sys.argv[1]))' "$2")}}" | bash "$HOOKS/$1" 2>/dev/null; }

# ── 1. Manifests ───────────────────────────────────────────────────────────────

section "1. Manifests"

t_json_valid() { python3 -c "import json,sys; [json.load(open(f)) for f in sys.argv[1:]]" \
  "$ROOT/.claude-plugin/plugin.json" "$ROOT/.claude-plugin/marketplace.json"; }

t_names_match() {
  python3 - "$ROOT" <<'PY'
import json, sys
from pathlib import Path
r = Path(sys.argv[1]) / '.claude-plugin'
p = json.loads((r / 'plugin.json').read_text())
m = json.loads((r / 'marketplace.json').read_text())
assert p['name'] == m['name'] == m['plugins'][0]['name'] == 'rubstack'
PY
}

t_hook_scripts_exist() {
  python3 - "$ROOT" <<'PY'
import json, re, sys
from pathlib import Path
root = Path(sys.argv[1])
plugin = json.loads((root / '.claude-plugin' / 'plugin.json').read_text())
for entries in plugin['hooks'].values():
    for e in entries:
        for h in e['hooks']:
            m = re.search(r'scripts/hooks/(\S+\.sh)', h['command'])
            assert m and (root / 'scripts/hooks' / m.group(1)).exists(), h['command']
PY
}

check "plugin.json and marketplace.json are valid JSON" t_json_valid
check "Plugin and marketplace are both named rubstack"  t_names_match
check "Every hook command points at an existing script" t_hook_scripts_exist

# ── 2. Skills ──────────────────────────────────────────────────────────────────

section "2. Skills"

t_frontmatter() {
  python3 - "$ROOT" <<'PY'
import sys
from pathlib import Path
for p in [*Path(sys.argv[1], 'skills').rglob('SKILL.md'), *Path(sys.argv[1], '.claude', 'skills').rglob('SKILL.md')]:
    head = p.read_text().split('---')[1]
    assert 'name:' in head and 'description:' in head, p
PY
}

t_workflow_chain() {
  for s in ideate product-plan dev-plan prototype implement qa ship; do
    [ -f "$ROOT/skills/$s/SKILL.md" ] || return 1
  done
}

t_relative_links_resolve() {
  python3 - "$ROOT" <<'PY'
import re, sys
from pathlib import Path
bad = []
for md in [*Path(sys.argv[1], 'skills').rglob('*.md'), *Path(sys.argv[1], '.claude', 'skills').rglob('*.md')]:
    text = re.sub(r'```.*?```', '', md.read_text(), flags=re.S)  # skip example templates
    for target in re.findall(r'\]\(([^)#\s]+\.md)(?:#[^)]*)?\)', text):
        if target.startswith('http'):
            continue
        if not (md.parent / target).resolve().exists():
            bad.append(f'{md}: {target}')
if bad:
    print('\n'.join(bad)); sys.exit(1)
PY
}

# Claude Code only, and the doc store is .rubstack/.
t_no_stale_refs() {
  ! grep -rniE 'codex|opencode|runtime-parallelism|update\.sh|setup\.sh|\.harness/' "$ROOT/skills" "$ROOT/scripts"
}

t_no_macos_only() { ! grep -rnE 'launchctl|launchd|pbcopy|osascript|/Library/' "$ROOT/skills" "$ROOT/scripts"; }

# doctier is for public repos only: skills must reach it through doc-store.md,
# never call it unconditionally.
t_doctier_only_via_doc_store() {
  ! grep -rln 'doctier agents --write\|doctier-bootstrap.md' "$ROOT/skills" \
      | grep -v -e '_shared/doc-store.md' -e '_shared/doctier-bootstrap.md' -e 'migrate-docs/REFERENCE.md'
}

# Code is the documentation: specs are acceptance tests, decisions are commit
# bodies. Only the skills that dissolve or detect the old engineering docs may
# name them.
t_no_engineering_docs() {
  ! grep -rnE '\.rubstack/(engineering|adr|qa)|CONTEXT\.md' "$ROOT/skills" \
      | grep -v -e 'skills/migrate-docs/' -e '_shared/doc-store.md'
}

# The scripts and the acceptance-test convention must agree on what a
# pending test looks like.
t_pending_pattern_shared() {
  local re
  re=$(sed -n "s/^PENDING_RE='\(.*\)'$/\1/p" "$ROOT/skills/_shared/scripts/acceptance-lib.sh")
  [ -n "$re" ] && grep -qF "grep -rlE '$re'" "$ROOT/skills/_shared/acceptance-tests.md"
}

# README is the user-facing map: every skill has a row, every row a skill.
t_readme_lists_skills() {
  python3 - "$ROOT" <<'PY'
import re, sys
from pathlib import Path
root = Path(sys.argv[1])
skills = {p.name for p in (root / 'skills').iterdir() if p.is_dir() and not p.name.startswith('_')}
readme = (root / 'README.md').read_text()
rows = set(re.findall(r'^\| `/([a-z0-9-]+)`', readme, flags=re.M))
missing, stale = skills - rows, rows - skills
if missing or stale:
    print('missing from README:', sorted(missing), 'not a skill:', sorted(stale)); sys.exit(1)
PY
}

# gh is unauthenticated in the cloud: a skill that calls it must route through
# github-access.md for the MCP fallback.
t_gh_via_github_access() {
  local d
  for d in "$ROOT"/skills/*/; do
    case "$d" in */_shared/) continue ;; esac
    if grep -rqE '\bgh (api|repo|pr|issue|run|release|search)' "$d"; then
      grep -q 'github-access.md' "$d/SKILL.md" || { echo "$d"; return 1; }
    fi
  done
}

# The plugin loads in every session of the account, so only skills the agent
# must reach from ordinary words may put their description in context.
MODEL_INVOKED="task why"
t_user_invoked_by_default() {
  local f n bad=0
  for f in "$ROOT"/skills/*/SKILL.md; do
    n=$(basename "$(dirname "$f")")
    case " $MODEL_INVOKED " in *" $n "*) continue ;; esac
    grep -q '^disable-model-invocation: true' "$f" || { echo "$n"; bad=1; }
  done
  return "$bad"
}

check "Every SKILL.md has name and description"        t_frontmatter
check "Only $MODEL_INVOKED are model-invoked; the rest are user-invoked" t_user_invoked_by_default
check "README has one row per skill"                    t_readme_lists_skills
check "Skills that call gh link github-access.md"       t_gh_via_github_access
check "No skill writes or reads dissolved engineering docs" t_no_engineering_docs
check "acceptance-lib.sh and acceptance-tests.md share the pending pattern" t_pending_pattern_shared
check "Skills reach doctier only through doc-store.md" t_doctier_only_via_doc_store
check "Workflow chain skills all exist"                t_workflow_chain
check "Relative .md links in skills resolve"           t_relative_links_resolve
check "No Codex/OpenCode/installer or .harness refs"     t_no_stale_refs
check "No macOS-only commands in skills or hooks"      t_no_macos_only

# ── 3. Guard hooks ─────────────────────────────────────────────────────────────

section "3. Guard hooks"

t_blocks_force_push() { ! bash_hook block-dangerous-git.sh 'git push --force origin main'; }
t_blocks_reset_hard() { ! bash_hook block-dangerous-git.sh 'git reset --hard HEAD~1'; }
t_allows_push()       { bash_hook block-dangerous-git.sh 'git push -u origin feature'; }
t_allows_push_after_rm_f() { bash_hook block-dangerous-git.sh 'rm -f node_modules && git push -u origin feature'; }
t_blocks_chained_force()   { ! bash_hook block-dangerous-git.sh 'cd repo && git push origin main -f'; }
t_blocks_refspec()         { ! bash_hook block-dangerous-git.sh 'git fetch; git push origin +main'; }
t_blocks_spike()      { ! bash_hook block-prototype-commit.sh 'git add _spike/x.ts && git commit -m wip'; }
t_allows_commit()     { local d; d=$(tmpdir); (cd "$d" && git init -q && bash_hook block-prototype-commit.sh 'git commit -m ok'); }

check "Blocks git push --force"           t_blocks_force_push
check "Blocks git reset --hard"           t_blocks_reset_hard
check "Allows a normal git push"          t_allows_push
check "Allows a push chained after rm -f"  t_allows_push_after_rm_f
check "Blocks a chained push -f"           t_blocks_chained_force
check "Blocks a +refspec push"             t_blocks_refspec
check "Blocks committing _spike/ code"    t_blocks_spike
check "Allows an ordinary commit"         t_allows_commit

# ── 4. SessionStart hook ───────────────────────────────────────────────────────

section "4. SessionStart hook"

# Run session-start.sh in a project dir with a fake HOME and a PATH whose
# doctier is a stub that records its calls and "decrypts" .rubstack/.
run_session_start() {
  local proj="$1"; shift
  env -i PATH="$STUB_BIN:/usr/bin:/bin" HOME="$FAKE_HOME" \
    CLAUDE_PLUGIN_ROOT="$ROOT" CLAUDE_PROJECT_DIR="$proj" CLAUDE_ENV_FILE="$FAKE_HOME/env" "$@" \
    bash "$HOOKS/session-start.sh"
}

STUB_BIN=$(tmpdir); FAKE_HOME=$(tmpdir)
cat > "$STUB_BIN/doctier" <<'STUB'
#!/usr/bin/env bash
echo "$* key=${DOCTIER_SSH_KEY:-}" >> "$HOME/doctier.log"
if [ "$1" = unlock ]; then
  for f in $(git ls-files .rubstack); do echo "plaintext" > "$f"; done
fi
STUB
chmod +x "$STUB_BIN/doctier"

new_project() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p .rubstack/product && touch .doctier.yml \
    && printf -- '-----BEGIN AGE ENCRYPTED FILE-----\nxx\n' > .rubstack/product/product.md \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm init)
  echo "$d"
}
FAKE_KEY=$(printf -- '-----BEGIN OPENSSH PRIVATE KEY-----\nabc\n-----END OPENSSH PRIVATE KEY-----\n' | base64 | tr -d '\n')

# Rules live in the skills that apply them; nothing global is injected.
t_no_global_rules() { [ ! -e "$ROOT/rules" ] && local out && out=$(run_session_start "$(tmpdir)") && [ -z "$out" ]; }
t_no_key_no_doctier() {
  rm -f "$FAKE_HOME/doctier.log"; local p; p=$(new_project)
  run_session_start "$p" >/dev/null; [ ! -f "$FAKE_HOME/doctier.log" ]
}
t_key_unlocks() {
  rm -f "$FAKE_HOME/doctier.log" "$FAKE_HOME/env"; local p; p=$(new_project)
  run_session_start "$p" RUBSTACK_DOCTIER_KEY="$FAKE_KEY" | grep 'decrypted .rubstack/' >/dev/null \
    && grep -q '^unlock key=.*rubstack_doctier' "$FAKE_HOME/doctier.log" \
    && grep -q 'DOCTIER_SSH_KEY' "$FAKE_HOME/env" \
    && [ "$(stat -c %a "$FAKE_HOME/.ssh/rubstack_doctier" 2>/dev/null || stat -f %Lp "$FAKE_HOME/.ssh/rubstack_doctier")" = 600 ] \
    && grep -q plaintext "$p/.rubstack/product/product.md"
}
t_bad_key_reported() {
  rm -f "$FAKE_HOME/.ssh/rubstack_doctier"; local p; p=$(new_project)
  run_session_start "$p" RUBSTACK_DOCTIER_KEY="bm90LWEta2V5" | grep 'not a base64-encoded private key' >/dev/null
}
t_always_exit_0() { run_session_start /nonexistent >/dev/null; }
t_status_from_tests() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance \
    && printf "test('given x, when y, then z', () => {})\n" > tests/acceptance/done.spec.ts \
    && printf "test.fails('given x, when y, then z', () => {})\n" > tests/acceptance/todo.spec.ts \
    && printf "@pytest.mark.xfail(strict=True)\ndef test_x(): pass\n" > tests/acceptance/test_later.py \
    && git add -A)
  local out; out=$(run_session_start "$d")
  grep -q 'Features : 1 done · 2 pending · 0 without tests' <<<"$out" && grep -q 'Next     : /implement$' <<<"$out"
}
t_status_per_feature_across_runners() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance supabase/tests/acceptance supabase/functions/tests/acceptance .maestro/acceptance \
    && printf "test('given a', () => {})\n" > tests/acceptance/share.test.ts \
    && printf "appId: x\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/share.yaml \
    && printf "test('given b', () => {})\n" > tests/acceptance/login.test.ts \
    && printf "SELECT plan(1);\nSELECT ok(true);\n" > supabase/tests/acceptance/login.sql \
    && printf "SELECT todo_start('pending');\nSELECT ok(false);\nSELECT todo_end();\n" > supabase/tests/acceptance/quota.sql \
    && printf "Deno.test({ name: 'given c', ignore: true, fn() {} })\n" > supabase/functions/tests/acceptance/upload.test.ts \
    && git add -A)
  local out; out=$(run_session_start "$d")
  grep -q 'Features : 1 done · 3 pending · 0 without tests' <<<"$out"
}
# One Maestro flow per criterion: <slug>.<criterion>.yaml all count for <slug>.
t_status_maestro_flow_per_criterion() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance .maestro/acceptance \
    && printf "test('given a', () => {})\n" > tests/acceptance/share.test.ts \
    && printf "appId: x\nname: given b\n---\n- launchApp\n" > .maestro/acceptance/share.given-b.yaml \
    && printf "appId: x\nname: given c\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/share.given-c.yaml \
    && git add -A)
  local out; out=$(run_session_start "$d")
  grep -q 'Features : 0 done · 1 pending · 0 without tests' <<<"$out"
}
t_next_dev_plan() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance .rubstack/product \
    && touch .rubstack/product/product.md \
    && printf -- '## Phase 1: Core\n- [ ] `csv-export` CSV export\n- [ ] `share_link` Share\n- [x] `login` Login\n' > .rubstack/product/roadmap.md \
    && printf "test('given x', () => {})\n" > tests/acceptance/test_share_link.py \
    && git add -A)
  local out; out=$(run_session_start "$d")
  grep -q '1 done · 0 pending · 1 without tests' <<<"$out" && grep -q 'Next     : /dev-plan$' <<<"$out"
}
t_next_ideate() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p .rubstack && touch .rubstack/.keep && git add -A)
  run_session_start "$d" | grep 'Next     : /ideate' >/dev/null
}
t_legacy_docs_flagged() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p .rubstack/adr .rubstack/product && touch .rubstack/adr/0001-x.md .rubstack/product/product.md && git add -A)
  local out; out=$(run_session_start "$d")
  grep -q 'engineering docs to dissolve: .rubstack/adr$' <<<"$out" && grep -q 'Next     : /migrate-docs$' <<<"$out"
}
t_kept_ops_docs_not_flagged() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p .rubstack/engineering .rubstack/qa .rubstack/product \
    && touch .rubstack/engineering/release-runbook.md .rubstack/qa/accounts.md .rubstack/product/product.md && git add -A)
  local out; out=$(run_session_start "$d")
  ! grep -q 'to dissolve' <<<"$out" && ! grep -q 'Next     : /migrate-docs' <<<"$out"
}
t_harness_feature_specs_flagged() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p .rubstack/engineering/features .rubstack/product \
    && touch .rubstack/engineering/features/export.md .rubstack/product/product.md && git add -A)
  local out; out=$(run_session_start "$d")
  grep -q 'engineering docs to dissolve: .rubstack/engineering/features$' <<<"$out" && grep -q 'Next     : /migrate-docs$' <<<"$out"
}

check "Injects no global rules (empty output outside a project)" t_no_global_rules
check "Without RUBSTACK_DOCTIER_KEY, doctier is untouched" t_no_key_no_doctier
check "With the key, writes it 0600 and unlocks .rubstack/" t_key_unlocks
check "Reports a malformed key"                          t_bad_key_reported
check "Exits 0 even when the project dir is missing"     t_always_exit_0
check "Reads feature status from acceptance test markers" t_status_from_tests
check "Suggests /dev-plan for roadmap slugs without tests" t_next_dev_plan
check "Suggests /ideate when there are no product docs"   t_next_ideate
check "Counts status per feature across runners (pgTAP, Deno, Maestro)" t_status_per_feature_across_runners
check "One Maestro flow per criterion counts for its feature" t_status_maestro_flow_per_criterion
check "Flags pre-0.2.0 engineering docs for /migrate-docs" t_legacy_docs_flagged
check "Leaves kept operational docs alone (runbooks, QA accounts)" t_kept_ops_docs_not_flagged
check "Flags harness-era per-feature specs (engineering/features/)" t_harness_feature_specs_flagged

# ── 5. Acceptance tests ────────────────────────────────────────────────────────

section "5. Acceptance tests"

DIFF="$ROOT/skills/_shared/scripts/acceptance-diff.sh"
acc_repo() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance \
    && printf "test.fails('given a, when b, then c', () => {\n  expect(x).toBe(1)\n  expect(y).toBe(2)\n})\n" > tests/acceptance/export.spec.ts \
    && printf "test('given q', () => { expect(1).toBe(1) })\n" > tests/acceptance/other.spec.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base)
  echo "$d"
}
t_diff_marker_removed_ok() {
  local d; d=$(acc_repo)
  (cd "$d" && sed -i.bak 's/test\.fails(/test(/' tests/acceptance/export.spec.ts && rm tests/acceptance/*.bak \
    && out=$(bash "$DIFF" HEAD) && grep -q '^DONE .*export.spec.ts' <<<"$out")
}
t_diff_flags_weakening() {
  local d; d=$(acc_repo)
  (cd "$d" && grep -v 'toBe(2)' tests/acceptance/export.spec.ts > x && mv x tests/acceptance/export.spec.ts \
    && sed -i.bak "s/^test(/test.skip(/" tests/acceptance/other.spec.ts && rm tests/acceptance/*.bak \
    && ! out=$(bash "$DIFF" HEAD) \
    && grep -q 'WEAKENED .*export.spec.ts: removed or changed: expect(y).toBe(2)' <<<"$out" \
    && grep -q "WEAKENED .*other.spec.ts: marker added to given q" <<<"$out")
}
t_diff_flags_deletion() {
  local d; d=$(acc_repo)
  (cd "$d" && git rm -q tests/acceptance/other.spec.ts && ! out=$(bash "$DIFF" HEAD) && grep -q 'WEAKENED .*other.spec.ts: file deleted' <<<"$out")
}
t_diff_flags_renamed_weakening() {
  local d; d=$(acc_repo)
  (cd "$d" && git mv tests/acceptance/export.spec.ts tests/acceptance/exports.spec.ts \
    && grep -v 'toBe(2)' tests/acceptance/exports.spec.ts > x && mv x tests/acceptance/exports.spec.ts && git add -A \
    && ! out=$(bash "$DIFF" HEAD) && grep -q 'WEAKENED .*exports.spec.ts: removed or changed: expect(y).toBe(2)' <<<"$out")
}
t_diff_flags_moved_marker() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance \
    && printf "import pytest\n\n@pytest.mark.xfail(strict=True)\ndef test_a():\n    assert a()\n\ndef test_b():\n    assert b()\n" > tests/acceptance/test_x.py \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "import pytest\n\ndef test_a():\n    assert a()\n\n@pytest.mark.xfail(strict=True)\ndef test_b():\n    assert b()\n" > tests/acceptance/test_x.py \
    && ! out=$(bash "$DIFF" HEAD) && grep -q 'WEAKENED .*test_x.py: marker added to test_b' <<<"$out")
}
t_diff_flags_deleted_pending_test() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance \
    && printf "test.fails('given a', () => expect(a()).toBe(1))\ntest('given b', () => expect(b()).toBe(1))\n" > tests/acceptance/x.spec.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "test('given b', () => expect(b()).toBe(1))\n" > tests/acceptance/x.spec.ts \
    && ! out=$(bash "$DIFF" HEAD) && grep -q "WEAKENED .*x.spec.ts: removed or changed: test('given a'" <<<"$out")
}
t_diff_inline_marker_removed_ok() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance \
    && printf "test('given a', async () => {\n  test.fail();\n  expect(a()).toBe(1)\n})\n" > tests/acceptance/x.spec.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "test('given a', async () => {\n  expect(a()).toBe(1)\n})\n" > tests/acceptance/x.spec.ts \
    && out=$(bash "$DIFF" HEAD) && grep -q '^DONE .*x.spec.ts' <<<"$out")
}
t_diff_flags_removed_action() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance \
    && printf "test('given a', async ({ page }) => {\n  // open the export menu\n  await page.click('#export')\n  await expect(page.locator('#menu')).toBeVisible()\n})\n" > tests/acceptance/x.spec.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "test('given a', async ({ page }) => {\n\n  await expect(page.locator('#menu')).toBeVisible()\n})\n" > tests/acceptance/x.spec.ts \
    && ! out=$(bash "$DIFF" HEAD) && grep -q "WEAKENED .*x.spec.ts: removed or changed: await page.click('#export')" <<<"$out" \
    && ! grep -q 'open the export menu' <<<"$out")
}
t_diff_runner_markers_removed_ok() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p a/acceptance m/acceptance n/acceptance \
    && printf "SELECT plan(1);\nSELECT todo_start('pending');\nSELECT ok(f());\nSELECT todo_end();\n" > a/acceptance/q.sql \
    && printf "appId: x\ntags: [pending]\n---\n- launchApp\n- assertVisible: Share\n" > m/acceptance/s.yaml \
    && printf "Deno.test({\n  name: 'given c',\n  ignore: true,\n  fn() { assert(f()) },\n})\n" > n/acceptance/u.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "SELECT plan(1);\nSELECT ok(f());\n" > a/acceptance/q.sql \
    && printf "appId: x\n---\n- launchApp\n- assertVisible: Share\n" > m/acceptance/s.yaml \
    && printf "Deno.test({\n  name: 'given c',\n  fn() { assert(f()) },\n})\n" > n/acceptance/u.test.ts \
    && out=$(bash "$DIFF" HEAD) && [ "$(grep -c '^DONE' <<<"$out")" = 3 ])
}
# A marker that moves to another criterion inside a Deno.test object or a
# pgTAP TODO block is a weakening: the first criterion now runs unmarked.
t_diff_flags_moved_runner_markers() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p a/acceptance n/acceptance \
    && printf "SELECT plan(2);\nSELECT todo_start('pending');\nSELECT ok(f());\nSELECT todo_end();\nSELECT ok(g());\n" > a/acceptance/q.sql \
    && printf "Deno.test({\n  name: 'given a',\n  ignore: true,\n  fn() { assert(a()) },\n})\nDeno.test({\n  name: 'given b',\n  fn() { assert(b()) },\n})\n" > n/acceptance/u.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "SELECT plan(2);\nSELECT ok(f());\nSELECT todo_start('pending');\nSELECT ok(g());\nSELECT todo_end();\n" > a/acceptance/q.sql \
    && printf "Deno.test({\n  name: 'given a',\n  fn() { assert(a()) },\n})\nDeno.test({\n  name: 'given b',\n  ignore: true,\n  fn() { assert(b()) },\n})\n" > n/acceptance/u.test.ts \
    && ! out=$(bash "$DIFF" HEAD) \
    && grep -q 'q.sql: marker added' <<<"$out" && grep -q "u.test.ts: marker added to given b" <<<"$out")
}

# A pending test moved to the runner that can check it keeps its criterion:
# the move is reported, not flagged as a weakening.
t_diff_moved_pending_test_ok() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance .maestro/acceptance \
    && printf "import { pending } from '../support/pending';\n\ndescribe('X', () => {\n  test.failing('given a, then b', () => {\n    pending('verify on a device');\n  });\n\n  test('given c', () => {\n    expect(c()).toBe(1);\n  });\n});\n" > tests/acceptance/x.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "import { pending } from '../support/pending';\n\ndescribe('X', () => {\n  test('given c', () => {\n    expect(c()).toBe(1);\n  });\n});\n" > tests/acceptance/x.test.ts \
    && printf "appId: x\nname: given a, then b\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/x.given-a.yaml \
    && git add -A && out=$(bash "$DIFF" HEAD) \
    && grep -q '^MOVED .*x.test.ts: given a, then b' <<<"$out" \
    && ! grep -qE '^(WEAKENED|DONE)' <<<"$out")
}
t_diff_moved_file_ok() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance supabase/tests/acceptance \
    && printf "import { pending } from '../support/pending';\n\ndescribe('Y', () => {\n  test.failing('given p', () => {\n    pending('local stack');\n  });\n  test.failing('given q; and r', () => {\n    pending('local stack');\n  });\n});\n" > tests/acceptance/y.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && rm tests/acceptance/y.test.ts \
    && printf "SELECT plan(2);\nSELECT todo_start('pending');\nSELECT ok(false, 'given p');\nSELECT fail('given q; and r');\nSELECT todo_end();\n" > supabase/tests/acceptance/y.test.sql \
    && git add -A && out=$(bash "$DIFF" HEAD) \
    && grep -q '^MOVED .*y.test.ts' <<<"$out" && ! grep -q '^WEAKENED' <<<"$out")
}
t_diff_partly_moved_file_flagged() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance supabase/tests/acceptance \
    && printf "test.failing('given p', () => {\n  pending('local stack');\n});\ntest('given r', () => {\n  expect(r()).toBe(1);\n});\n" > tests/acceptance/z.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && rm tests/acceptance/z.test.ts \
    && printf "SELECT plan(1);\nSELECT todo_start('pending');\nSELECT ok(false, 'given p');\nSELECT todo_end();\n" > supabase/tests/acceptance/z.test.sql \
    && git add -A && ! out=$(bash "$DIFF" HEAD) && grep -q '^WEAKENED .*z.test.ts' <<<"$out")
}

# A criterion name with an escaped quote is still one name.
t_diff_moved_escaped_name_ok() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance supabase/functions/acceptance \
    && cat > tests/acceptance/q.test.ts <<'TS'
test.failing('given the account\'s limit, then it fails', () => {
  pending('local stack');
});
test('given b', () => {
  expect(b()).toBe(1);
});
TS
  git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "test('given b', () => {\n  expect(b()).toBe(1);\n});\n" > tests/acceptance/q.test.ts \
    && cat > supabase/functions/acceptance/q_test.ts <<'TS'
Deno.test({
  name: "given the account's limit, then it fails",
  ignore: true,
  fn() {},
});
TS
  git add -A && out=$(bash "$DIFF" HEAD) && grep -q "^MOVED .*account's limit" <<<"$out")
}

# A criterion only counts as moved when another file holds its exact name.
t_diff_moved_name_prefix_flagged() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance .maestro/acceptance \
    && printf "test.failing('given a', () => {\n  pending('device');\n});\ntest('given c', () => {\n  expect(c()).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "test('given c', () => {\n  expect(c()).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && printf "appId: x\nname: given a longer criterion\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/x.longer.yaml \
    && git add -A && ! out=$(bash "$DIFF" HEAD) \
    && grep -q '^WEAKENED .*x.test.ts' <<<"$out" && ! grep -q '^MOVED' <<<"$out")
}
t_diff_moved_deno_object_ok() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p supabase/functions/acceptance .maestro/acceptance \
    && printf "Deno.test({\n  name: 'given d',\n  ignore: true,\n  fn() {},\n});\n" > supabase/functions/acceptance/u_test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && rm supabase/functions/acceptance/u_test.ts \
    && printf "appId: x\nname: given d\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/u.given-d.yaml \
    && git add -A && out=$(bash "$DIFF" HEAD) && grep -q '^MOVED .*u_test.ts' <<<"$out")
}

# A one-line test's block is that line: setup next to it is still compared.
t_diff_moved_one_line_stub_keeps_setup() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance .maestro/acceptance \
    && printf "test.skip(\"given a\", () => {});\nconst seeded = seed();\ntest(\"given b\", () => { expect(b(seeded)).toBe(1); });\n" > tests/acceptance/x.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "test(\"given b\", () => { expect(b(seeded)).toBe(1); });\n" > tests/acceptance/x.test.ts \
    && printf "appId: x\nname: given a\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/x.given-a.yaml \
    && git add -A && ! out=$(bash "$DIFF" HEAD) \
    && grep -q '^MOVED .*given a' <<<"$out" && grep -q 'removed or changed: const seeded' <<<"$out")
}
# Only a test's name, a flow's name or a pgTAP description holds a criterion.
t_diff_move_needs_named_field() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance \
    && printf "test.failing('given a', () => {\n  pending('device');\n});\ntest('given c', () => {\n  expect(c()).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && printf "test('given y', () => {\n  expect(label()).toBe('given a');\n});\n" > tests/acceptance/y.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "test('given c', () => {\n  expect(c()).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && git add -A && ! out=$(bash "$DIFF" HEAD) \
    && grep -q '^WEAKENED .*x.test.ts' <<<"$out" && ! grep -q '^MOVED' <<<"$out")
}

# Criteria move out of Maestro flows and pgTAP TODO blocks too.
t_diff_moved_from_flow_and_pgtap_ok() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p .maestro/acceptance supabase/tests/acceptance supabase/functions/acceptance \
    && printf "appId: x\nname: given f\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/f.given-f.yaml \
    && printf "SELECT plan(2);\nSELECT ok(true, 'given kept');\nSELECT todo_start('pending');\nSELECT ok(false, 'given s');\nSELECT todo_end();\n" > supabase/tests/acceptance/s.test.sql \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && rm .maestro/acceptance/f.given-f.yaml \
    && printf "SELECT plan(1);\nSELECT ok(true, 'given kept');\n" > supabase/tests/acceptance/s.test.sql \
    && printf "Deno.test({\n  name: 'given s',\n  ignore: true,\n  fn() {},\n});\nDeno.test({\n  name: 'given f',\n  ignore: true,\n  fn() {},\n});\n" > supabase/functions/acceptance/s_test.ts \
    && git add -A && out=$(bash "$DIFF" HEAD) \
    && grep -q '^MOVED .*f.given-f.yaml' <<<"$out" && grep -q "^MOVED .*s.test.sql: given s" <<<"$out" \
    && ! grep -qE '^(WEAKENED|DONE)' <<<"$out")
}

# Brackets inside strings and comments don't stretch a moved test's block.
t_diff_moved_block_ignores_quoted_brackets() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance .maestro/acceptance \
    && printf "test.failing('given a', () => {\n  pending('open the (menu'); // see [docs\n});\nconst seeded = seed();\ntest('given b', () => {\n  expect(b(seeded)).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "test('given b', () => {\n  expect(b(seeded)).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && printf "appId: x\nname: given a\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/x.given-a.yaml \
    && git add -A && ! out=$(bash "$DIFF" HEAD) \
    && grep -q '^MOVED .*given a' <<<"$out" && grep -q 'removed or changed: const seeded' <<<"$out")
}

# Anything in a moved test that isn't plainly a stub keeps its lines compared.
t_diff_moved_multiline_literal_keeps_setup() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance .maestro/acceptance \
    && printf "test.failing('given a', () => {\n  pending(\`open the\n  (menu\`);\n});\nconst seeded = seed();\ntest('given b', () => {\n  expect(b(seeded)).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "test('given b', () => {\n  expect(b(seeded)).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && printf "appId: x\nname: given a\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/x.given-a.yaml \
    && git add -A && ! out=$(bash "$DIFF" HEAD) && grep -q 'removed or changed: const seeded' <<<"$out")
}
t_diff_move_ignores_plain_name_property() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance \
    && printf "test.failing('given a', () => {\n  pending('device');\n});\ntest('given c', () => {\n  expect(c()).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && printf "const fixture = { name: 'given a' };\ntest('given y', () => {\n  expect(f(fixture)).toBe(1);\n});\n" > tests/acceptance/y.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "test('given c', () => {\n  expect(c()).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && git add -A && ! out=$(bash "$DIFF" HEAD) && ! grep -q '^MOVED' <<<"$out")
}
t_diff_moved_sql_keeps_neighbour_on_line() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p supabase/tests/acceptance supabase/functions/acceptance \
    && printf "SELECT todo_start('pending'); SELECT ok(false, 'given s'); SELECT todo_end(); SELECT ok(true, 'given k');\n" > supabase/tests/acceptance/s.test.sql \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "SELECT ok(false, 'given k');\n" > supabase/tests/acceptance/s.test.sql \
    && printf "Deno.test({\n  name: 'given s',\n  ignore: true,\n  fn() {},\n});\n" > supabase/functions/acceptance/s_test.ts \
    && git add -A && ! out=$(bash "$DIFF" HEAD) && grep -q '^WEAKENED .*s.test.sql' <<<"$out")
}
t_diff_moved_inline_body_flagged() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance .maestro/acceptance \
    && printf "test.failing('given a', () => expect(a()).toBe(1));\ntest.failing('given b', () => { expect(b()).toBe(1);\n});\ntest('given c', () => {\n  expect(c()).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "test('given c', () => {\n  expect(c()).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && printf "appId: x\nname: given a\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/x.given-a.yaml \
    && printf "appId: x\nname: given b\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/x.given-b.yaml \
    && git add -A && ! out=$(bash "$DIFF" HEAD) \
    && grep -q 'removed or changed:.*expect(a()).toBe(1)' <<<"$out" \
    && grep -q 'removed or changed:.*expect(b()).toBe(1)' <<<"$out")
}
t_diff_moved_string_call_flagged() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance .maestro/acceptance \
    && printf "test.failing('given a', () => {\n  setMode('strict');\n});\ntest('given c', () => {\n  expect(c()).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "test('given c', () => {\n  expect(c()).toBe(1);\n});\n" > tests/acceptance/x.test.ts \
    && printf "appId: x\nname: given a\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/x.given-a.yaml \
    && git add -A && ! out=$(bash "$DIFF" HEAD) && grep -q "removed or changed: setMode('strict')" <<<"$out")
}
t_diff_moved_pgtap_partial_todo_ok() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p supabase/tests/acceptance supabase/functions/acceptance \
    && printf "SELECT plan(3);\nSELECT todo_start('pending');\nSELECT ok(false, 'given s1');\nSELECT ok(false, 'given s2');\nSELECT todo_end();\nSELECT ok(true, 'given k');\n" > supabase/tests/acceptance/s.test.sql \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "SELECT plan(2);\nSELECT todo_start('pending');\nSELECT ok(false, 'given s2');\nSELECT todo_end();\nSELECT ok(true, 'given k');\n" > supabase/tests/acceptance/s.test.sql \
    && printf "Deno.test({\n  name: 'given s1',\n  ignore: true,\n  fn() {},\n});\n" > supabase/functions/acceptance/s_test.ts \
    && git add -A && out=$(bash "$DIFF" HEAD) \
    && grep -q '^MOVED .*s.test.sql: given s1' <<<"$out" && ! grep -qE '^(WEAKENED|DONE)' <<<"$out")
}
t_diff_moved_deleted_file_with_before_each_flagged() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance .maestro/acceptance \
    && printf "describe('Y', () => {\n  beforeEach(() => seed());\n  test.failing('given p', () => {\n    pending('device');\n  });\n});\n" > tests/acceptance/y.test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && rm tests/acceptance/y.test.ts \
    && printf "appId: x\nname: given p\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/y.given-p.yaml \
    && git add -A && ! out=$(bash "$DIFF" HEAD) \
    && grep -q 'removed or changed: beforeEach(() => seed());' <<<"$out" \
    && grep -q '^WEAKENED .*y.test.ts: file deleted' <<<"$out")
}
t_diff_moved_semantic_decorator_flagged() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance .maestro/acceptance \
    && printf "import pytest\n\n@pytest.mark.parametrize('x', [1, 2])\n@pytest.mark.xfail(strict=True)\ndef test_a(x):\n    pass\n\n@pytest.mark.xfail(strict=True)\ndef test_b():\n    pass\n" > tests/acceptance/test_x.py \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && printf "import pytest\n\n@pytest.mark.xfail(strict=True)\ndef test_b():\n    pass\n" > tests/acceptance/test_x.py \
    && printf "appId: x\nname: test_a\ntags: [pending]\n---\n- launchApp\n" > .maestro/acceptance/x.test-a.yaml \
    && git add -A && ! out=$(bash "$DIFF" HEAD) \
    && grep -q "removed or changed: @pytest.mark.parametrize('x', \[1, 2\])" <<<"$out")
}
t_diff_move_ignores_commented_destination() {
  local d; d=$(tmpdir)
  (cd "$d" && git init -q && mkdir -p tests/acceptance supabase/functions/acceptance \
    && printf "test.failing('given a', () => {\n  pending('device');\n});\n" > tests/acceptance/x.test.ts \
    && printf "// test('given a', () => {});\n/*\nDeno.test({\n  name: 'given a',\n  fn() {},\n});\n*/\n" > supabase/functions/acceptance/y_test.ts \
    && git add -A && git -c user.email=t@t -c user.name=t commit -qm base \
    && rm tests/acceptance/x.test.ts \
    && git add -A && ! out=$(bash "$DIFF" HEAD) \
    && grep -q '^WEAKENED .*x.test.ts: file deleted' <<<"$out" && ! grep -q '^MOVED' <<<"$out")
}

check "acceptance-diff accepts a removed marker as DONE"   t_diff_marker_removed_ok
check "acceptance-diff flags removed assertions and new skips" t_diff_flags_weakening
check "acceptance-diff flags a deleted acceptance file"    t_diff_flags_deletion
check "acceptance-diff compares a renamed file with its old path" t_diff_flags_renamed_weakening
check "acceptance-diff flags a marker moved to another test" t_diff_flags_moved_marker
check "acceptance-diff flags a deleted pending test"     t_diff_flags_deleted_pending_test
check "acceptance-diff accepts removing an in-body test.fail()" t_diff_inline_marker_removed_ok
check "acceptance-diff flags a removed user action"     t_diff_flags_removed_action
check "acceptance-diff accepts removing pgTAP, Maestro and Deno markers" t_diff_runner_markers_removed_ok
check "acceptance-diff flags a marker moved inside Deno.test or pgTAP" t_diff_flags_moved_runner_markers
check "acceptance-diff reports a pending test moved to another runner" t_diff_moved_pending_test_ok
check "acceptance-diff reports a file whose criteria all moved"  t_diff_moved_file_ok
check "acceptance-diff flags a deleted file only partly moved"   t_diff_partly_moved_file_flagged
check "acceptance-diff reads a criterion name with an escaped quote" t_diff_moved_escaped_name_ok
check "acceptance-diff needs the exact criterion name to call it moved" t_diff_moved_name_prefix_flagged
check "acceptance-diff reports a moved Deno.test({...})"        t_diff_moved_deno_object_ok
check "acceptance-diff still compares setup next to a moved one-line test" t_diff_moved_one_line_stub_keeps_setup
check "acceptance-diff ignores a criterion name that is only asserted" t_diff_move_needs_named_field
check "acceptance-diff reports criteria moved out of Maestro and pgTAP" t_diff_moved_from_flow_and_pgtap_ok
check "acceptance-diff ignores brackets in strings when bounding a test" t_diff_moved_block_ignores_quoted_brackets
check "acceptance-diff compares a moved test that is not a plain stub" t_diff_moved_multiline_literal_keeps_setup
check "acceptance-diff takes destinations only from declared tests" t_diff_move_ignores_plain_name_property
check "acceptance-diff compares other SQL statements on a moved line" t_diff_moved_sql_keeps_neighbour_on_line
check "acceptance-diff flags a moved one-line test with an inline check" t_diff_moved_inline_body_flagged
check "acceptance-diff compares unrecognized string-argument calls" t_diff_moved_string_call_flagged
check "acceptance-diff keeps remaining TODO markers when one pgTAP criterion moves" t_diff_moved_pgtap_partial_todo_ok
check "acceptance-diff flags shared setup in a deleted all-moved file" t_diff_moved_deleted_file_with_before_each_flagged
check "acceptance-diff compares semantic decorators on a moved stub" t_diff_moved_semantic_decorator_flagged
check "acceptance-diff ignores commented-out declarations as destinations" t_diff_move_ignores_commented_destination

# ── 6. Metrics collector ───────────────────────────────────────────────────────

section "5. Metrics collector"

# Run cmd_init on a seeded config with gh and npm stubbed out: keys the
# collector does not own (posthog, queued_bets, dashboard, ...) must survive.
t_init_keeps_unknown_keys() {
  local home; home=$(tmpdir); mkdir -p "$home/state"
  cat > "$home/state/config.json" <<'JSON'
{"owner": "someone", "dashboard": {"url": "https://example.invalid/d"},
 "products": {"app": {"role": "product", "mcp_registry_name": "io.example/app",
   "posthog": {"project_id": 0, "reads": [{"date": "2026-01-01"}]},
   "queued_bets": [{"action": "later"}]}}}
JSON
  RUBSTACK_METRICS_HOME="$home" python3 - "$ROOT/skills/metrics/scripts" <<'EOF' || return 1
import sys
sys.path.insert(0, sys.argv[1])
import collect
collect.discover_repos = lambda: ("someone", [{"name": "app", "nameWithOwner": "someone/app", "isPrivate": True}])
collect.npm_packages_by_maintainer = lambda m: ({}, None)
collect.infer_publications = lambda n: {"play": [], "appstore": [], "sites": [], "portfolio_page": None}
collect.cmd_init()
EOF
  python3 - "$home/state/config.json" <<'EOF'
import json, sys
c = json.load(open(sys.argv[1]))
app = c["products"]["app"]
assert c["dashboard"]["url"] == "https://example.invalid/d"
assert app["role"] == "product" and app["repo"] == "someone/app"
assert app["mcp_registry_name"] == "io.example/app"
assert app["posthog"]["reads"][0]["date"] == "2026-01-01"
assert app["queued_bets"][0]["action"] == "later"
EOF
}

t_rerun_keeps_user_voice() {
  python3 - "$ROOT/skills/metrics/scripts" <<'EOF'
import sys
sys.path.insert(0, sys.argv[1])
import collect
old = {"products": {"app": {"github": {}, "user_voice": {"date": "2026-01-01", "responses": 3}}}}
new = {"products": {"app": {"github": {}}}}
collect.preserve_history(old, new)
assert new["products"]["app"]["user_voice"]["responses"] == 3
EOF
}

check "collect.py --init keeps config keys it does not own" t_init_keeps_unknown_keys
check "A same-day collector rerun keeps the user-voice read" t_rerun_keeps_user_voice

# ── Summary ────────────────────────────────────────────────────────────────────

echo ""
echo "──────────────────────────────────────"
if [ "$FAIL" -eq 0 ]; then
  echo "  $((PASS+FAIL)) tests: $(_green "all $PASS passed")"
else
  echo "  $((PASS+FAIL)) tests: $(_red "$FAIL failed"), $PASS passed"
  exit 1
fi
