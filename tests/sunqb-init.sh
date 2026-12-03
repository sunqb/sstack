#!/usr/bin/env bash
# Integration tests for sunqb project adapters. Uses only temporary directories.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INIT="${ROOT}/bin/sstack-init"
INSTALL="${ROOT}/bin/sstack-install-skills"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/sstack-sunqb-test.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
TEST_HOME="${TMP}/home"
mkdir -p "$TEST_HOME"
export HOME="$TEST_HOME"

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
assert_file() { [ -f "$1" ] || fail "missing file: $1"; }
assert_absent() { [ ! -e "$1" ] && [ ! -L "$1" ] || fail "unexpected path: $1"; }
assert_exec() { [ -x "$1" ] || fail "not executable: $1"; }
assert_link() { [ -L "$1" ] || fail "missing skill symlink: $1"; }
assert_value() {
  local expected="$1" file="$2" actual
  assert_file "$file"
  actual="$(tr -d '[:space:]' < "$file")"
  [ "$actual" = "$expected" ] || fail "$file: expected $expected, got $actual"
}

manifest() {
  python3 -I - "$1" <<'PY'
import hashlib
import os
import sys

root = sys.argv[1]
for current, dirs, files in os.walk(root, followlinks=False):
    dirs.sort()
    files.sort()
    for name in dirs:
        path = os.path.join(current, name)
        if os.path.islink(path):
            print("link", os.path.relpath(path, root), os.readlink(path))
    for name in files:
        path = os.path.join(current, name)
        rel = os.path.relpath(path, root)
        if os.path.islink(path):
            print("link", rel, os.readlink(path))
        else:
            with open(path, "rb") as handle:
                digest = hashlib.sha256(handle.read()).hexdigest()
            print("file", rel, digest)
PY
}

assert_common() {
  local dir="$1" agent="$2"
  assert_file "$dir/AGENTS.md"
  assert_file "$dir/LESSONS.md"
  assert_file "$dir/docs/reporting.md"
  assert_file "$dir/docs/sstack/task-ledger.md"
  grep -q 'NOT_A_BUG' "$dir/docs/sstack/task-ledger.md" || fail "ledger lacks NOT_A_BUG"
  grep -q 'UNCERTAIN' "$dir/docs/sstack/task-ledger.md" || fail "ledger lacks UNCERTAIN"
  assert_file "$dir/docs/sstack/role-isolation.md"
  assert_file "$dir/docs/sstack/playbooks/defect-gate.md"
  assert_file "$dir/scripts/verify.sh"
  assert_value sunqb "$dir/.sstack/flow"
  assert_value shell "$dir/.sstack/preset"
  assert_value "$agent" "$dir/.sstack/agent"
  assert_link "$dir/.agents/skills/sstack-sunqb-triage"
  assert_link "$dir/.claude/skills/sstack-sunqb-review"
  assert_absent "$dir/docs/corrections.md"
  assert_absent "$dir/docs/code-standards.md"
  assert_absent "$dir/scripts/sunqb-sidecar.sh"
}

assert_idempotent_second_run() {
  local dir="$1" agent="$2" label="$3"
  manifest "$dir" > "${TMP}/${label}-before"
  bash "$INIT" "$dir" --flow sunqb --preset shell --agent "$agent" \
    > "${TMP}/${label}-init-2.log"
  manifest "$dir" > "${TMP}/${label}-after"
  diff -u "${TMP}/${label}-before" "${TMP}/${label}-after" \
    || fail "$label changed on second init"
  if grep -E '^(create|update):' "${TMP}/${label}-init-2.log"; then
    fail "$label second init rewrote files"
  fi
}

run_verify() {
  local dir="$1" label="$2"
  if ! bash "$dir/scripts/verify.sh" > "${TMP}/${label}-verify.log" 2>&1; then
    printf 'verify log for %s:\n' "$label" >&2
    command cat "${TMP}/${label}-verify.log" >&2
    fail "$label verify failed"
  fi
  grep -q 'failed=0' "${TMP}/${label}-verify.log" || fail "$label verify summary missing failed=0"
}

run_case() {
  local agent="$1" dir="${TMP}/$1"
  mkdir -p "$dir"
  bash "$INIT" "$dir" --flow sunqb --preset shell --agent "$agent" \
    > "${TMP}/${agent}-init-1.log"
  assert_common "$dir" "$agent"
  case "$agent" in
    antigravity)
      assert_file "$dir/GEMINI.md"
      grep -q 'invoke_subagent' "$dir/GEMINI.md" || fail "Antigravity lacks invoke_subagent"
      assert_absent "$dir/CLAUDE.md"
      assert_absent "$dir/.cursor/rules/sunqb-triage.mdc"
      ;;
    claude)
      assert_file "$dir/CLAUDE.md"
      assert_file "$dir/.claude/agents/triager.md"
      assert_file "$dir/.claude/agents/fixer.md"
      assert_file "$dir/.claude/agents/diff-reviewer.md"
      if grep -q '^tools:.*Bash' "$dir/.claude/agents/triager.md" "$dir/.claude/agents/diff-reviewer.md"; then
        fail "read-only Claude role has Bash"
      fi
      grep -q '^tools:.*Bash' "$dir/.claude/agents/fixer.md" || fail "Fixer lacks Bash"
      assert_absent "$dir/GEMINI.md"
      assert_absent "$dir/.cursor/rules/sunqb-triage.mdc"
      ;;
    cursor)
      assert_file "$dir/.cursor/rules/sunqb-triage.mdc"
      assert_file "$dir/.cursor/rules/sunqb-lessons.mdc"
      assert_file "$dir/.cursor/rules/sunqb-reporting.mdc"
      assert_absent "$dir/GEMINI.md"
      assert_absent "$dir/CLAUDE.md"
      ;;
    codex)
      assert_absent "$dir/GEMINI.md"
      assert_absent "$dir/CLAUDE.md"
      assert_absent "$dir/.cursor/rules/sunqb-triage.mdc"
      ;;
    all)
      assert_file "$dir/GEMINI.md"
      assert_file "$dir/CLAUDE.md"
      assert_file "$dir/.claude/agents/triager.md"
      assert_file "$dir/.cursor/rules/sunqb-triage.mdc"
      ;;
  esac
  assert_idempotent_second_run "$dir" "$agent" "$agent"
  run_verify "$dir" "$agent"
  printf 'PASS: agent %s init + idempotence + verify\n' "$agent"
}

for agent in antigravity claude cursor codex all; do
  run_case "$agent"
done

# Auto detection: no signal -> generic, one signal -> native, multiple -> all.
mkdir -p "${TMP}/auto-generic"
bash "$INIT" "${TMP}/auto-generic" --flow sunqb --preset shell --agent auto > /dev/null
assert_common "${TMP}/auto-generic" codex

mkdir -p "${TMP}/auto-cursor/.cursor"
bash "$INIT" "${TMP}/auto-cursor" --flow sunqb --preset shell --agent auto > /dev/null
assert_common "${TMP}/auto-cursor" cursor
assert_file "${TMP}/auto-cursor/.cursor/rules/sunqb-triage.mdc"
assert_idempotent_second_run "${TMP}/auto-cursor" auto auto-cursor

mkdir -p "${TMP}/auto-multi/.claude" "${TMP}/auto-multi/.cursor"
bash "$INIT" "${TMP}/auto-multi" --flow sunqb --preset shell --agent auto > /dev/null
assert_common "${TMP}/auto-multi" all
assert_file "${TMP}/auto-multi/CLAUDE.md"
assert_file "${TMP}/auto-multi/.cursor/rules/sunqb-triage.mdc"
printf 'PASS: agent auto detection\n'

# Existing preset markers win over newly appearing language signals.
PRESET_MARKER="${TMP}/preset-marker"
mkdir -p "$PRESET_MARKER"
bash "$INIT" "$PRESET_MARKER" --flow sunqb --preset shell --agent codex > /dev/null
printf '{"scripts":{}}\n' > "$PRESET_MARKER/package.json"
bash "$INIT" "$PRESET_MARKER" --flow sunqb --agent auto > "${TMP}/preset-marker-init.log"
assert_value shell "$PRESET_MARKER/.sstack/preset"
assert_absent "$PRESET_MARKER/tsconfig.strict.json"
if bash "$INIT" "$PRESET_MARKER" --flow sunqb --preset typescript --agent auto > /dev/null 2>&1; then
  fail "conflicting preset unexpectedly replaced marker"
fi
assert_absent "$PRESET_MARKER/tsconfig.strict.json"
printf 'PASS: preset marker reused and conflicts rejected\n'

# Existing native files and foreign skill symlinks are never overwritten.
mkdir -p "${TMP}/preserve/.claude/skills" "${TMP}/foreign-skill"
printf 'keep me\n' > "${TMP}/preserve/GEMINI.md"
printf '# user-owned skill\n' > "${TMP}/foreign-skill/SKILL.md"
ln -s "${TMP}/foreign-skill" "${TMP}/preserve/.claude/skills/sstack-sunqb-triage"
bash "$INIT" "${TMP}/preserve" --flow sunqb --preset shell --agent antigravity > /dev/null
[ "$(command cat "${TMP}/preserve/GEMINI.md")" = 'keep me' ] || fail "existing GEMINI.md was overwritten"
[ "$(readlink "${TMP}/preserve/.claude/skills/sstack-sunqb-triage")" = "${TMP}/foreign-skill" ] \
  || fail "foreign project skill symlink was retargeted"
printf 'PASS: existing files and foreign symlinks preserved\n'

# A conflicting flow marker fails before any sunqb file is installed.
mkdir -p "${TMP}/flow-conflict/.sstack"
printf 'poteto\n' > "${TMP}/flow-conflict/.sstack/flow"
if bash "$INIT" "${TMP}/flow-conflict" --flow sunqb --preset shell --agent codex > /dev/null 2>&1; then
  fail "mixed-flow init unexpectedly succeeded"
fi
assert_value poteto "${TMP}/flow-conflict/.sstack/flow"
assert_absent "${TMP}/flow-conflict/AGENTS.md"
assert_absent "${TMP}/flow-conflict/LESSONS.md"
assert_absent "${TMP}/flow-conflict/scripts/verify.sh"
assert_absent "${TMP}/flow-conflict/.agents/skills/sstack-sunqb-triage"
printf 'PASS: flow conflict rejected before writes\n'

# Optional sidecar: explicit, quiet for normal review, no timers.
SIDECAR="${TMP}/sidecar"
mkdir -p "$SIDECAR"
bash "$INIT" "$SIDECAR" --flow sunqb --preset shell --agent codex --with sidecar > /dev/null
assert_exec "$SIDECAR/scripts/sunqb-sidecar.sh"
assert_file "$SIDECAR/docs/sstack/sidecar.md"
assert_absent "$SIDECAR/.sstack/require-e2e"
if find "$SIDECAR" -iname '*cron*' -o -iname '*timer*' | grep -q .; then
  fail "sidecar installed a timer"
fi
bash "$SIDECAR/scripts/sunqb-sidecar.sh" scan | grep -q 'no attention-required'
{
  printf '| T-1 | FIXED_PENDING_REVIEW | BACKEND | true | G1 | a.py | ok | silent |\n'
  printf '| T-2 | BLOCKED | BACKEND | false | G2 | b.py | missing env | required |\n'
  printf '| T-3 | FIXED_PENDING_REVIEW | BACKEND | true | G3 | c.py | previous BLOCKED resolved | silent |\n'
} >> "$SIDECAR/docs/sstack/task-ledger.md"
bash "$SIDECAR/scripts/sunqb-sidecar.sh" scan > "${TMP}/sidecar-scan.log"
grep -q 'T-2' "${TMP}/sidecar-scan.log" || fail "sidecar missed BLOCKED row"
if grep -q 'T-1\|T-3' "${TMP}/sidecar-scan.log"; then
  fail "sidecar exposed FIXED_PENDING_REVIEW or matched a non-status field"
fi
if bash "$SIDECAR/scripts/sunqb-sidecar.sh" notify FIXED_PENDING_REVIEW secret > /dev/null 2>&1; then
  fail "sidecar notified a normal pending review"
fi
# python -I prevents a project json.py from shadowing the standard library.
printf 'raise RuntimeError("project json.py must not execute")\n' > "$SIDECAR/json.py"
mkdir -p "${TMP}/fakebin"
printf '#!/usr/bin/env bash\nexit 0\n' > "${TMP}/fakebin/curl"
chmod +x "${TMP}/fakebin/curl"
if ! (cd "$SIDECAR" && PATH="${TMP}/fakebin:$PATH" \
  SSTACK_SUNQB_WEBHOOK_URL='https://example.invalid' \
  SSTACK_SUNQB_NOTIFY_KIND=generic \
  bash scripts/sunqb-sidecar.sh notify BLOCKED 'isolated python test' > "${TMP}/sidecar-notify.log" 2>&1); then
  command cat "${TMP}/sidecar-notify.log" >&2
  fail "sidecar Python isolation failed"
fi
grep -q 'sent: BLOCKED' "${TMP}/sidecar-notify.log" || fail "fake notification did not complete"
assert_idempotent_second_run "$SIDECAR" codex sidecar
run_verify "$SIDECAR" sidecar
printf 'PASS: optional sidecar and silence gate\n'

# Global Antigravity installation covers current + legacy paths and is idempotent.
mkdir -p "$TEST_HOME/.gemini/config/skills"
ln -s "${TMP}/foreign-skill" "$TEST_HOME/.gemini/config/skills/sstack-sunqb-triage"
bash "$INSTALL" --agent antigravity --flow sunqb > "${TMP}/install-1.log"
assert_link "$TEST_HOME/.gemini/config/skills/sstack-sunqb-adopt"
assert_link "$TEST_HOME/.gemini/antigravity/skills/sstack-sunqb-verify"
grep -q '按 sunqb 流程接管当前项目' "${TMP}/install-1.log" || fail "fallback instructions name the wrong flow"
[ "$(readlink "$TEST_HOME/.gemini/config/skills/sstack-sunqb-triage")" = "${TMP}/foreign-skill" ] \
  || fail "foreign global skill symlink was retargeted"
bash "$INSTALL" --agent antigravity --flow sunqb > "${TMP}/install-2.log"
if grep -E '^(create|update):' "${TMP}/install-2.log"; then
  fail "global skill installation was not idempotent"
fi
printf 'PASS: Antigravity global skills + idempotence\n'

# Existing flows retain their original no-adapter behavior and still verify.
for flow in poteto yetone; do
  dir="${TMP}/regression-${flow}"
  mkdir -p "$dir"
  bash "$INIT" "$dir" --flow "$flow" --preset shell > /dev/null
  assert_absent "$dir/.sstack/agent"
  assert_absent "$dir/GEMINI.md"
  run_verify "$dir" "regression-${flow}"
done
printf 'PASS: poteto/yetone regression\n'

printf 'All sunqb integration tests passed.\n'
