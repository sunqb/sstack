#!/usr/bin/env bash
# Integration tests for sstack verify.sh and poteto workflow enhancements:
#   1) docs/features.md mechanical coverage checks (.sstack/require-feature-map)
#   2) live external dependency smoke layering (.sstack/require-live-smoke, --offline)
#   4) Playwright vs Python playwright CLI and e2e/ + verify.d hook coexistence
#   5) multi-language & lang:subdir presets (auto-detect, execution, invalid specs)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INIT="${ROOT}/bin/sstack-init"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/sstack-poteto-verify-test.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
assert_file() { [ -f "$1" ] || fail "missing file: $1"; }
assert_absent() { [ ! -e "$1" ] && [ ! -L "$1" ] || fail "unexpected path: $1"; }
assert_value() {
  local expected="$1" file="$2" actual
  assert_file "$file"
  actual="$(tr -d '[:space:]' < "$file")"
  [ "$actual" = "$expected" ] || fail "$file: expected '$expected', got '$actual'"
}

run_expect_pass() {
  local dir="$1" log="$2"
  shift 2
  if ! (cd "$dir" && "$@" > "$log" 2>&1); then
    printf 'Expected pass, got failure (%s):\n' "$log" >&2
    cat "$log" >&2
    fail "command failed in $dir"
  fi
}

run_expect_fail() {
  local dir="$1" log="$2"
  shift 2
  if (cd "$dir" && "$@" > "$log" 2>&1); then
    printf 'Expected failure, got pass (%s):\n' "$log" >&2
    cat "$log" >&2
    fail "command unexpectedly succeeded in $dir"
  fi
}

# =====================================================================
# 1. docs/features.md mechanical coverage check
# =====================================================================
FM="${TMP}/feature-map"
mkdir -p "$FM"
bash "$INIT" "$FM" --flow poteto --preset shell > /dev/null

# Fresh template with only 示例： rows and no .sstack/require-feature-map skips cleanly.
run_expect_pass "$FM" "${TMP}/fm-1.log" bash scripts/verify.sh
grep -q 'skip: feature-map' "${TMP}/fm-1.log" || fail "fresh template did not skip feature-map"
grep -q 'failed=0' "${TMP}/fm-1.log" || fail "fresh template failed verify"

# Enabling .sstack/require-feature-map while 示例： rows remain must fail.
touch "${FM}/.sstack/require-feature-map"
run_expect_fail "$FM" "${TMP}/fm-2.log" bash scripts/verify.sh
grep -q 'fail: feature-map' "${TMP}/fm-2.log" || fail "require-feature-map allowed template 示例 rows"

# Real rows with missing check token, placeholder, screenshot-only, or bare script path must fail.
cat > "${FM}/docs/features.md" <<'MD'
# 功能地图

| ID | 功能 | 谁、在什么场景 | 操作步骤 | 可观察的预期（含异常/恢复） | 检查标识 |
| --- | --- | --- | --- | --- | --- |
| F-1 | 缺失检查 | 用户 | 点提交 | 提示错误 | |
| F-2 | 占位符检查 | 用户 | 点提交 | 提示错误 | `<填写>` |
| F-3 | 仅截图 | 用户 | 点提交 | 提示错误 | `e2e/evidence/01.png` |
| F-4 | 裸文件路径 | 用户 | 点提交 | 提示错误 | `e2e/smoke.sh` |
MD
run_expect_fail "$FM" "${TMP}/fm-3.log" bash scripts/verify.sh
grep -q 'F-1' "${TMP}/fm-3.log" || fail "missing F-1 error"
grep -q 'F-2' "${TMP}/fm-3.log" || fail "missing F-2 placeholder error"
grep -q 'F-3' "${TMP}/fm-3.log" || fail "missing F-3 screenshot-only error"
grep -q 'F-4' "${TMP}/fm-3.log" || fail "missing F-4 bare-path error"

# Check tokens located only in non-verification files (src/, README.md) must NOT satisfy feature-map.
mkdir -p "${FM}/src"
printf '// F-RETRY\n' > "${FM}/src/app.ts"
cat > "${FM}/docs/features.md" <<'MD'
# 功能地图

| ID | 功能 | 谁、在什么场景 | 操作步骤 | 可观察的预期（含异常/恢复） | 检查标识 |
| --- | --- | --- | --- | --- | --- |
| F-RETRY | 阻塞后重试 | 用户 | 重试 | 恢复执行 | `F-RETRY` |
| F-CANCEL | 取消任务 | 用户 | 点取消 | 状态变为已取消 | `scripts/verify.d/e2e-flow.sh::F-CANCEL` |
MD
run_expect_fail "$FM" "${TMP}/fm-4.log" bash scripts/verify.sh
grep -q 'F-RETRY' "${TMP}/fm-4.log" || fail "non-verification file src/app.ts falsely satisfied F-RETRY"

# Put F-RETRY in a test file and F-CANCEL in scripts/verify.d/e2e-flow.sh -> must pass.
mkdir -p "${FM}/tests"
printf '#!/usr/bin/env bash\n# F-RETRY\n' > "${FM}/tests/retry_test.sh"
cat > "${FM}/scripts/verify.d/e2e-flow.sh" <<'SH'
#!/usr/bin/env bash
# F-CANCEL
exit 0
SH
chmod +x "${FM}/scripts/verify.d/e2e-flow.sh"
run_expect_pass "$FM" "${TMP}/fm-5.log" bash scripts/verify.sh
grep -q 'pass: feature-map (2 features, 2 checks verified)' "${TMP}/fm-5.log" \
  || fail "feature-map pass summary mismatch"

# Removing F-CANCEL from scripts/verify.d/e2e-flow.sh must fail again.
printf '#!/usr/bin/env bash\nexit 0\n' > "${FM}/scripts/verify.d/e2e-flow.sh"
run_expect_fail "$FM" "${TMP}/fm-6.log" bash scripts/verify.sh
grep -q 'F-CANCEL' "${TMP}/fm-6.log" || fail "missing F-CANCEL was not caught"
printf 'PASS: docs/features.md mechanical coverage check\n'

# =====================================================================
# 2. Live external dependency smoke layering (.sstack/require-live-smoke)
# =====================================================================
LIVE="${TMP}/live-smoke"
mkdir -p "$LIVE"
bash "$INIT" "$LIVE" --flow poteto --preset shell > /dev/null
touch "${LIVE}/.sstack/require-live-smoke"

# Missing live-smoke hook -> fail.
run_expect_fail "$LIVE" "${TMP}/live-1.log" bash scripts/verify.sh
grep -q 'fail: live-smoke' "${TMP}/live-1.log" || fail "missing live-smoke hook did not fail"

# Add live-smoke.sh returning 78 -> fail under require-live-smoke.
cat > "${LIVE}/scripts/verify.d/live-smoke.sh" <<'SH'
#!/usr/bin/env bash
exit 78
SH
chmod +x "${LIVE}/scripts/verify.d/live-smoke.sh"
run_expect_fail "$LIVE" "${TMP}/live-2.log" bash scripts/verify.sh
grep -q 'fail: hook live-smoke.sh' "${TMP}/live-2.log" || fail "exit 78 live-smoke did not fail when required"

# live-smoke.sh must NOT falsely satisfy .sstack/require-e2e.
touch "${LIVE}/.sstack/require-e2e"
cat > "${LIVE}/scripts/verify.d/live-smoke.sh" <<'SH'
#!/usr/bin/env bash
exit 0
SH
run_expect_fail "$LIVE" "${TMP}/live-3.log" bash scripts/verify.sh
grep -q 'fail: e2e' "${TMP}/live-3.log" || fail "live-smoke.sh falsely satisfied require-e2e"

# Drop require-e2e -> full verify passes; --offline skips live-smoke with offline notice.
rm -f "${LIVE}/.sstack/require-e2e"
run_expect_pass "$LIVE" "${TMP}/live-4.log" bash scripts/verify.sh
grep -q 'pass: hook live-smoke.sh' "${TMP}/live-4.log" || fail "live-smoke.sh did not pass"

run_expect_pass "$LIVE" "${TMP}/live-5.log" bash scripts/verify.sh --offline
grep -q 'skip: live-smoke' "${TMP}/live-5.log" || fail "--offline did not skip live-smoke section"
grep -q 'skip: hook live-smoke.sh' "${TMP}/live-5.log" || fail "--offline did not skip live-smoke hook"
grep -q 'offline; live-smoke was skipped' "${TMP}/live-5.log" || fail "--offline summary banner missing"

run_expect_pass "$LIVE" "${TMP}/live-6.log" bash scripts/verify.sh --quick
grep -q 'skip: hook live-smoke.sh' "${TMP}/live-6.log" || fail "--quick did not skip live-smoke hook"
printf 'PASS: live external dependency smoke layering\n'

# =====================================================================
# 3. Playwright vs Python playwright CLI and e2e/ + hook coexistence
# =====================================================================
FAKE_PY_BIN="${TMP}/fake-py-bin"
mkdir -p "$FAKE_PY_BIN"
cat > "${FAKE_PY_BIN}/playwright" <<'SH'
#!/usr/bin/env bash
if [ "${1:-}" = "test" ]; then
  echo "error: unknown command 'test'" >&2
  exit 1
fi
exit 0
SH
chmod +x "${FAKE_PY_BIN}/playwright"

# 3A: e2e/ directory + custom verify.d e2e hook + no playwright.config.* -> hook runs, Python playwright ignored.
PW_A="${TMP}/pw-a"
mkdir -p "${PW_A}/e2e"
bash "$INIT" "$PW_A" --flow poteto --preset shell > /dev/null
touch "${PW_A}/.sstack/require-e2e"
cat > "${PW_A}/scripts/verify.d/e2e-ego.sh" <<'SH'
#!/usr/bin/env bash
# sstack-satisfies: e2e
exit 0
SH
chmod +x "${PW_A}/scripts/verify.d/e2e-ego.sh"
run_expect_pass "$PW_A" "${TMP}/pw-a.log" env PATH="${FAKE_PY_BIN}:${PATH}" bash scripts/verify.sh
if grep -q "unknown command 'test'" "${TMP}/pw-a.log"; then
  fail "verify.sh invoked Python playwright despite custom e2e hook"
fi
grep -q 'pass: hook e2e-ego.sh' "${TMP}/pw-a.log" || fail "custom e2e hook did not run"

# 3B: playwright.config.ts present, only Python playwright on PATH, optional mode -> skip with clear reason.
PW_B="${TMP}/pw-b"
mkdir -p "$PW_B"
bash "$INIT" "$PW_B" --flow poteto --preset shell > /dev/null
printf 'export default {};\n' > "${PW_B}/playwright.config.ts"
run_expect_pass "$PW_B" "${TMP}/pw-b.log" env PATH="${FAKE_PY_BIN}:${PATH}" bash scripts/verify.sh
grep -q 'skip: playwright.*Python playwright' "${TMP}/pw-b.log" || fail "did not detect Python playwright on PATH"
if grep -q "unknown command 'test'" "${TMP}/pw-b.log"; then
  fail "verify.sh called Python playwright test"
fi

# 3C: playwright.config.ts + require-e2e + only Python playwright -> clean failure without calling `playwright test`.
touch "${PW_B}/.sstack/require-e2e"
run_expect_fail "$PW_B" "${TMP}/pw-c.log" env PATH="${FAKE_PY_BIN}:${PATH}" bash scripts/verify.sh
grep -q 'fail: playwright' "${TMP}/pw-c.log" || fail "expected fail: playwright"
grep -q '@playwright/test' "${TMP}/pw-c.log" || fail "expected @playwright/test hint"

# 3D: Local node_modules/.bin/playwright supporting `test` overrides PATH Python playwright.
mkdir -p "${PW_B}/node_modules/.bin"
cat > "${PW_B}/node_modules/.bin/playwright" <<'SH'
#!/usr/bin/env bash
if [ "${1:-}" = "test" ] && [ "${2:-}" = "--help" ]; then
  echo "Usage: playwright test"
  exit 0
fi
if [ "${1:-}" = "test" ]; then
  echo "1 passed"
  exit 0
fi
exit 1
SH
chmod +x "${PW_B}/node_modules/.bin/playwright"
run_expect_pass "$PW_B" "${TMP}/pw-d.log" env PATH="${FAKE_PY_BIN}:${PATH}" bash scripts/verify.sh
grep -q 'pass: playwright' "${TMP}/pw-d.log" || fail "local node playwright did not pass"
printf 'PASS: Playwright vs Python playwright detection\n'

# =====================================================================
# 4. Multi-language & lang:subdir presets (Go backend + TS web)
# =====================================================================
POLY="${TMP}/polyglot"
mkdir -p "${POLY}/backend" "${POLY}/web"

cat > "${POLY}/backend/go.mod" <<'GOMOD'
module example.com/polybackend

go 1.21
GOMOD
cat > "${POLY}/backend/main.go" <<'GO'
package main

func Add(a, b int) int {
	return a + b
}
GO
cat > "${POLY}/backend/main_test.go" <<'GOTEST'
package main

import "testing"

func TestAdd(t *testing.T) {
	if Add(1, 2) != 3 {
		t.Fatal("unexpected sum")
	}
}
GOTEST

cat > "${POLY}/web/package.json" <<'PKG'
{
  "name": "poly-web",
  "private": true,
  "scripts": {
    "typecheck": "node -e \"process.exit(0)\"",
    "lint": "node -e \"process.exit(0)\"",
    "test": "node -e \"process.exit(0)\""
  }
}
PKG
printf '{"compilerOptions":{"strict":true}}\n' > "${POLY}/web/tsconfig.json"

# Auto-detect one-level subdirectories into go:backend,typescript:web.
bash "$INIT" "$POLY" --flow poteto > "${TMP}/poly-init-1.log"
assert_value 'go:backend,typescript:web' "${POLY}/.sstack/preset"
assert_absent "${POLY}/web/tsconfig.strict.json"
assert_file "${POLY}/backend/.golangci.yml"

# Second run must be idempotent and skip everything.
bash "$INIT" "$POLY" --flow poteto > "${TMP}/poly-init-2.log"
if grep -E '^(create|update):' "${TMP}/poly-init-2.log"; then
  fail "polyglot second init was not idempotent"
fi

# Run verify.sh -> both backend (go) and web (typescript) checks pass with prefixes.
run_expect_pass "$POLY" "${TMP}/poly-verify-1.log" bash scripts/verify.sh
grep -q 'pass: \[backend\] gofmt -l' "${TMP}/poly-verify-1.log" || fail "missing [backend] gofmt -l"
grep -q 'pass: \[backend\] go vet' "${TMP}/poly-verify-1.log" || fail "missing [backend] go vet"
grep -q 'pass: \[backend\] go test' "${TMP}/poly-verify-1.log" || fail "missing [backend] go test"
grep -q 'pass: \[web\] npm run typecheck' "${TMP}/poly-verify-1.log" || fail "missing [web] typecheck"
grep -q 'pass: \[web\] npm run lint' "${TMP}/poly-verify-1.log" || fail "missing [web] lint"
grep -q 'pass: \[web\] npm test' "${TMP}/poly-verify-1.log" || fail "missing [web] npm test"

# Failing web lint fails overall verify.sh with [web] prefix.
cat > "${POLY}/web/package.json" <<'PKG'
{
  "name": "poly-web",
  "private": true,
  "scripts": {
    "typecheck": "node -e \"process.exit(0)\"",
    "lint": "node -e \"process.exit(1)\"",
    "test": "node -e \"process.exit(0)\""
  }
}
PKG
run_expect_fail "$POLY" "${TMP}/poly-verify-2.log" bash scripts/verify.sh
grep -q 'fail: \[web\] npm run lint' "${TMP}/poly-verify-2.log" || fail "failing [web] lint was not caught"

# Invalid presets are rejected by sstack-init and verify.sh.
for bad_preset in 'go:../outside' 'rust:api' 'shell:sub'; do
  bad_dir="${TMP}/bad-${RANDOM}"
  mkdir -p "$bad_dir"
  if bash "$INIT" "$bad_dir" --flow poteto --preset "$bad_preset" > /dev/null 2>&1; then
    fail "sstack-init accepted invalid preset: $bad_preset"
  fi
done

BAD_DIR_PROJ="${TMP}/bad-missing-dir"
mkdir -p "$BAD_DIR_PROJ"
bash "$INIT" "$BAD_DIR_PROJ" --flow poteto --preset 'go:missing' > /dev/null
run_expect_fail "$BAD_DIR_PROJ" "${TMP}/bad-dir.log" bash scripts/verify.sh
grep -q 'fail: \[missing\] go' "${TMP}/bad-dir.log" || fail "missing preset subdir did not fail"
printf 'PASS: multi-language and lang:subdir presets\n'

# =====================================================================
# 5. CRLF safety for .sstack/preset and .tlc-flags (read_tlc_flags)
# =====================================================================
CRLF="${TMP}/crlf-proj"
mkdir -p "${CRLF}/specs" "${CRLF}/tools"
bash "$INIT" "$CRLF" --flow poteto --preset shell > /dev/null
printf 'shell\r\n' > "${CRLF}/.sstack/preset"
cat > "${CRLF}/tools/tlc" <<'SH'
#!/usr/bin/env bash
exit 0
SH
chmod +x "${CRLF}/tools/tlc"
printf '%s\n' '---- MODULE Dummy ----' '====' > "${CRLF}/specs/Dummy.tla"
printf 'SPECIFICATION Spec\n' > "${CRLF}/specs/Dummy.cfg"
python3 -I - "${CRLF}/specs/Dummy.tlc-flags" <<'PY'
import sys
with open(sys.argv[1], "wb") as fh:
    fh.write(b"-deadlock # comment\r\n-workers 2\r\n")
PY
run_expect_pass "$CRLF" "${TMP}/crlf.log" bash scripts/verify.sh
grep -q 'pass: tlc Dummy.cfg' "${TMP}/crlf.log" || fail "CRLF tlc-flags did not pass"
printf 'PASS: CRLF preset and tlc-flags handling\n'

printf 'All verify and poteto integration tests passed.\n'
