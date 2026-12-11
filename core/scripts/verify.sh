#!/usr/bin/env bash
# sstack verify: run whatever checks this project actually has.
# Missing tools or configs are skipped. A step that runs and fails fails the script.
# Language suites follow .sstack/preset when present (single lang or comma-separated
# lang / lang:subdir entries), so a project does not print unrelated skips.
#
# Usage:
#   bash scripts/verify.sh            # full run (the only evidence of "done")
#   bash scripts/verify.sh --quick    # skip UI walkthrough / e2e / live-smoke hooks
#   bash scripts/verify.sh --offline  # skip live-smoke hooks (mock/offline regression only)
#   bash scripts/verify.sh --help
#
# Long runs: launch this in the background and write a log, for example
#   mkdir -p logs
#   bash scripts/verify.sh >logs/verify.log 2>&1
# --quick and --offline are not evidence of live readiness or full completion.
set -u
set -o pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

HOOK_SKIP="${SSTACK_HOOK_SKIP:-78}"
QUICK=0
OFFLINE=0

usage() {
  cat <<'USAGE'
用法:
  bash scripts/verify.sh [--quick|-q] [--offline]
  bash scripts/verify.sh -h|--help

  --quick, -q   跳过 UI 走查（Playwright 与声明了 e2e 的 verify.d 钩子）及真实外部依赖冒烟（live-smoke）。
                只用于迭代；不能当作「已完成」的证据。
                也可用环境变量 SSTACK_VERIFY_QUICK=1。
  --offline     只跳过真实外部依赖冒烟（live-smoke 钩子），仍运行单测、静态检查与离线 E2E。
                不能当作「真实外部依赖可用」的证据。
                也可用环境变量 SSTACK_VERIFY_OFFLINE=1。

必跑标记（位于 .sstack/）:
  .sstack/require-feature-map  要求 docs/features.md 存在、无模板示例行且每个功能行都在验证文件中找到对应检查
  .sstack/require-tlc          要求 TLC 模型检查实际通过
  .sstack/require-e2e          要求 Playwright 或 e2e verify.d 钩子实际通过
  .sstack/require-live-smoke   要求真实外部依赖冒烟（live-smoke / verify-live 钩子）实际通过

钩子退出码:
  0     通过
  78    跳过（可用 SSTACK_HOOK_SKIP 覆盖）。若该钩子满足一项必跑检查
        （.sstack/require-e2e、.sstack/require-tlc 或 .sstack/require-live-smoke），跳过算失败。
  其他  失败，整个 verify 失败。
USAGE
}

if [ "${SSTACK_VERIFY_QUICK:-0}" = 1 ]; then
  QUICK=1
fi
if [ "${SSTACK_VERIFY_OFFLINE:-0}" = 1 ]; then
  OFFLINE=1
fi

while [ "$#" -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    --quick|-q)
      QUICK=1
      shift
      ;;
    --offline)
      OFFLINE=1
      shift
      ;;
    --)
      shift
      break
      ;;
    -*)
      printf 'error: unknown option %s (see --help)\n' "$1" >&2
      exit 2
      ;;
    *)
      printf 'error: unexpected argument %s (see --help)\n' "$1" >&2
      exit 2
      ;;
  esac
done

passed=0
skipped=0
failed=0
failures=()

is_exec() { command -v "$1" >/dev/null 2>&1; }

require_tlc() { [ -f .sstack/require-tlc ]; }
require_e2e() { [ -f .sstack/require-e2e ]; }
require_live_smoke() { [ -f .sstack/require-live-smoke ]; }
require_feature_map() { [ -f .sstack/require-feature-map ]; }

# Prefer a project-local tools/tlc wrapper: it can use a portable JDK at
# ~/.sstack/tools/jdk even when `java` is not on PATH.
# Prints a command prefix as one line of words
# (either "./tools/tlc", "tlc", "tlc2", or "java -XX:+UseParallelGC -cp JAR tlc2.TLC").
find_tlc_invocation() {
  if [ -x ./tools/tlc ]; then
    printf '%s\n' ./tools/tlc
    return 0
  fi
  if is_exec tlc; then
    printf '%s\n' tlc
    return 0
  fi
  if is_exec tlc2; then
    printf '%s\n' tlc2
    return 0
  fi
  if [ -x "${HOME:-}/.sstack/tools/jdk/bin/java" ]; then
    export PATH="${HOME}/.sstack/tools/jdk/bin:${PATH}"
  fi
  if is_exec java; then
    local jar
    for jar in \
      "${TLA2TOOLS_JAR:-}" \
      "./tools/tla2tools.jar" \
      "${HOME:-}/.sstack/tools/tla2tools.jar"
    do
      [ -n "$jar" ] && [ -f "$jar" ] || continue
      printf 'java -XX:+UseParallelGC -cp %s tlc2.TLC\n' "$jar"
      return 0
    done
  fi
  return 1
}

skip() {
  printf 'skip: %s (%s)\n' "$1" "$2"
  skipped=$((skipped + 1))
}

pass() {
  printf 'pass: %s\n' "$1"
  passed=$((passed + 1))
}

fail() {
  printf 'fail: %s\n' "$1"
  failed=$((failed + 1))
  failures+=("$1")
}

run_named() {
  local name="$1"
  shift
  local log
  log="$(mktemp)"
  if "$@" >"$log" 2>&1; then
    pass "$name"
    rm -f "$log"
    return 0
  fi
  fail "$name"
  cat "$log"
  rm -f "$log"
  return 1
}

has_npm_script() {
  local script="$1"
  python3 -I -c '
import json, sys
try:
    with open("package.json", encoding="utf-8") as fh:
        data = json.load(fh)
except Exception:
    sys.exit(1)
s = (data.get("scripts") or {}).get(sys.argv[1], "") or ""
sys.exit(0 if str(s).strip() else 1)
' "$script" 2>/dev/null
}

npm_script_is_placeholder() {
  python3 -I -c '
import json, re, sys
try:
    with open("package.json", encoding="utf-8") as fh:
        data = json.load(fh)
except Exception:
    sys.exit(1)
s = (data.get("scripts") or {}).get("test", "") or ""
sys.exit(0 if re.search(r"no test specified", s, re.I) else 1)
' 2>/dev/null
}

has_eslint_config() {
  local f
  for f in eslint.config.js eslint.config.mjs eslint.config.cjs eslint.config.ts eslint.config.mts; do
    [ -f "$f" ] && return 0
  done
  return 1
}

looks_like_js_project() { [ -f package.json ]; }

looks_like_python_project() {
  [ -f pyproject.toml ] || [ -f requirements.txt ] || [ -f requirements-dev.txt ] \
    || [ -f setup.cfg ] || [ -f setup.py ] || [ -f pyproject.sstack.toml ]
}

looks_like_java_project() {
  [ -f pom.xml ] || [ -f build.gradle ] || [ -f build.gradle.kts ]
}

looks_like_go_project() { [ -f go.mod ]; }

file_mentions() {
  local pattern="$1"
  shift
  local f
  for f in "$@"; do
    [ -f "$f" ] || continue
    grep -Eiq -- "$pattern" "$f" && return 0
  done
  return 1
}

# --- Preset: single language or comma-separated lang / lang:subdir ---
# .sstack/preset is written by sstack-init. Supported formats:
#   typescript
#   go:backend,typescript:web
#   python:api,typescript:.
# If .sstack/preset is missing or empty, infer from root language signals.
PRESET_RAW=""
if [ -f .sstack/preset ]; then
  PRESET_RAW="$(sed -e 's/#.*//' .sstack/preset | tr '\n' ',' | tr -d '[:space:]' || true)"
fi

PRESET_ENTRIES=()
JS_PRESET_DIRS=()
preset_error=0

normalize_lang_name() {
  local raw
  raw="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
  case "$raw" in
    typescript|ts|js|node|frontend) printf 'typescript\n' ;;
    python|py|python3) printf 'python\n' ;;
    java|maven|gradle) printf 'java\n' ;;
    go|golang) printf 'go\n' ;;
    shell|sh|generic|other) printf 'shell\n' ;;
    *) return 1 ;;
  esac
}

normalize_preset_subdir() {
  local d="$1"
  while [ "${d#./}" != "$d" ]; do
    d="${d#./}"
  done
  while [ "${d%/}" != "$d" ] && [ -n "$d" ]; do
    d="${d%/}"
  done
  if [ -z "$d" ] || [ "$d" = "." ]; then
    printf '.\n'
    return 0
  fi
  case "$d" in
    /*|..|../*|*/..|*/../*)
      return 1
      ;;
  esac
  printf '%s\n' "$d"
}

add_preset_entry() {
  local lang="$1" dir="$2" entry existing
  entry="${lang}:${dir}"
  for existing in "${PRESET_ENTRIES[@]+"${PRESET_ENTRIES[@]}"}"; do
    [ "$existing" = "$entry" ] && return 0
  done
  PRESET_ENTRIES+=("$entry")
  if [ "$lang" = typescript ]; then
    for existing in "${JS_PRESET_DIRS[@]+"${JS_PRESET_DIRS[@]}"}"; do
      [ "$existing" = "$dir" ] && return 0
    done
    JS_PRESET_DIRS+=("$dir")
  fi
}

if [ -n "$PRESET_RAW" ]; then
  IFS=',' read -r -a _raw_presets <<< "$PRESET_RAW"
  for _item in "${_raw_presets[@]}"; do
    [ -n "$_item" ] || continue
    case "$_item" in
      *:*)
        _raw_lang="${_item%%:*}"
        _raw_dir="${_item#*:}"
        ;;
      *)
        _raw_lang="$_item"
        _raw_dir="."
        ;;
    esac
    if ! _norm_lang="$(normalize_lang_name "$_raw_lang")"; then
      fail "preset"
      printf 'unknown language in .sstack/preset: %s (expected typescript, python, java, go, or shell)\n' "$_raw_lang"
      preset_error=1
      continue
    fi
    if ! _norm_dir="$(normalize_preset_subdir "$_raw_dir")"; then
      fail "preset"
      printf 'invalid subdirectory in .sstack/preset: %s\n' "$_raw_dir"
      preset_error=1
      continue
    fi
    if [ "$_norm_lang" = shell ] && [ "$_norm_dir" != "." ]; then
      fail "preset"
      printf 'shell preset does not accept a subdirectory: %s\n' "$_item"
      preset_error=1
      continue
    fi
    add_preset_entry "$_norm_lang" "$_norm_dir"
  done
  unset _raw_presets _item _raw_lang _raw_dir _norm_lang _norm_dir
fi

if [ "$preset_error" -eq 0 ] && [ "${#PRESET_ENTRIES[@]}" -eq 0 ]; then
  looks_like_js_project && add_preset_entry typescript "."
  looks_like_python_project && add_preset_entry python "."
  looks_like_java_project && add_preset_entry java "."
  looks_like_go_project && add_preset_entry go "."
fi

# --- Language suite runners ---
# NOTE: Must run in the current shell (cd into $ROOT/$dir and cd back to $ROOT)
# so passed/skipped/failed/failures counters are preserved.
resolve_js_bin() {
  local bin="$1"
  if [ -x "./node_modules/.bin/${bin}" ]; then
    printf './node_modules/.bin/%s\n' "$bin"
    return 0
  fi
  if [ -x "${ROOT}/node_modules/.bin/${bin}" ]; then
    printf '%s/node_modules/.bin/%s\n' "$ROOT" "$bin"
    return 0
  fi
  if is_exec "$bin"; then
    printf '%s\n' "$bin"
    return 0
  fi
  return 1
}

run_js_suite() {
  local dir="$1" prefix="$2" bin_cmd=""
  if [ ! -d "${ROOT}/${dir}" ]; then
    fail "${prefix}typescript"
    printf 'preset directory not found: %s\n' "$dir"
    return 1
  fi
  cd "${ROOT}/${dir}" || { fail "${prefix}typescript"; return 1; }

  if ! looks_like_js_project; then
    skip "${prefix}typescript" "no package.json in ${dir}"
    cd "$ROOT" || return 1
    return 0
  fi

  if has_npm_script typecheck; then
    run_named "${prefix}npm run typecheck" npm run typecheck || true
  elif [ -f tsconfig.json ] || [ -f tsconfig.strict.json ]; then
    if bin_cmd="$(resolve_js_bin tsc)"; then
      run_named "${prefix}tsc --noEmit" "$bin_cmd" --noEmit || true
    else
      skip "${prefix}typecheck" "found tsconfig but tsc is not installed"
    fi
  else
    skip "${prefix}typecheck" "package.json present but no typecheck script or tsconfig"
  fi

  if has_npm_script lint; then
    run_named "${prefix}npm run lint" npm run lint || true
  elif has_eslint_config; then
    if bin_cmd="$(resolve_js_bin eslint)"; then
      run_named "${prefix}eslint" "$bin_cmd" . || true
    else
      skip "${prefix}lint" "found eslint config but eslint is not installed"
    fi
  else
    skip "${prefix}lint" "no lint script or eslint config"
  fi

  if has_npm_script test && ! npm_script_is_placeholder; then
    run_named "${prefix}npm test" npm test || true
  elif [ -x node_modules/.bin/vitest ] || [ -x "${ROOT}/node_modules/.bin/vitest" ] || [ -f vitest.config.ts ] || [ -f vitest.config.js ]; then
    if bin_cmd="$(resolve_js_bin vitest)"; then
      run_named "${prefix}vitest" "$bin_cmd" run || true
    else
      skip "${prefix}test" "vitest config found but vitest is not installed"
    fi
  elif [ -f jest.config.js ] || [ -f jest.config.ts ] || [ -f jest.config.mjs ]; then
    if bin_cmd="$(resolve_js_bin jest)"; then
      run_named "${prefix}jest" "$bin_cmd" || true
    else
      skip "${prefix}test" "jest config found but jest is not installed"
    fi
  else
    skip "${prefix}test" "no usable npm test / vitest / jest setup (placeholder npm test is ignored)"
  fi

  cd "$ROOT" || return 1
}

run_py_suite() {
  local dir="$1" prefix="$2" pytest_log="" pytest_rc=0
  if [ ! -d "${ROOT}/${dir}" ]; then
    fail "${prefix}python"
    printf 'preset directory not found: %s\n' "$dir"
    return 1
  fi
  cd "${ROOT}/${dir}" || { fail "${prefix}python"; return 1; }

  if is_exec ruff; then
    run_named "${prefix}ruff check" ruff check . || true
  else
    skip "${prefix}ruff" "ruff not installed"
  fi

  if is_exec mypy; then
    run_named "${prefix}mypy" mypy . || true
  elif is_exec pyright; then
    run_named "${prefix}pyright" pyright || true
  else
    skip "${prefix}python typecheck" "mypy and pyright not installed"
  fi

  if is_exec pytest; then
    pytest_log="$(mktemp)"
    pytest >"$pytest_log" 2>&1
    pytest_rc=$?
    if [ "$pytest_rc" -eq 0 ]; then
      pass "${prefix}pytest"
    elif [ "$pytest_rc" -eq 5 ]; then
      skip "${prefix}pytest" "no tests collected"
    else
      fail "${prefix}pytest"
      cat "$pytest_log"
    fi
    rm -f "$pytest_log"
  else
    skip "${prefix}pytest" "pytest not installed"
  fi

  cd "$ROOT" || return 1
}

run_java_suite() {
  local dir="$1" prefix="$2" maven_cmd="" gradle_cmd=""
  if [ ! -d "${ROOT}/${dir}" ]; then
    fail "${prefix}java"
    printf 'preset directory not found: %s\n' "$dir"
    return 1
  fi
  cd "${ROOT}/${dir}" || { fail "${prefix}java"; return 1; }

  if [ -f pom.xml ]; then
    if [ -x ./mvnw ]; then
      maven_cmd="./mvnw"
    elif is_exec mvn; then
      maven_cmd="mvn"
    fi
    if [ -n "$maven_cmd" ]; then
      run_named "${prefix}maven test" "$maven_cmd" -B -q test || true
      if file_mentions 'spotless' pom.xml; then
        run_named "${prefix}maven spotless:check" "$maven_cmd" -B -q spotless:check || true
      else
        skip "${prefix}maven spotless" "spotless not configured in pom.xml"
      fi
      if file_mentions 'checkstyle' pom.xml; then
        run_named "${prefix}maven checkstyle:check" "$maven_cmd" -B -q checkstyle:check || true
      else
        skip "${prefix}maven checkstyle" "checkstyle not configured in pom.xml"
      fi
    else
      skip "${prefix}maven" "found pom.xml but mvnw/mvn is not available"
    fi
  fi

  if [ -f build.gradle ] || [ -f build.gradle.kts ]; then
    if [ -x ./gradlew ]; then
      gradle_cmd="./gradlew"
    elif is_exec gradle; then
      gradle_cmd="gradle"
    fi
    if [ -n "$gradle_cmd" ]; then
      run_named "${prefix}gradle test" "$gradle_cmd" --quiet test || true
      if file_mentions 'spotless' build.gradle build.gradle.kts settings.gradle settings.gradle.kts; then
        run_named "${prefix}gradle spotlessCheck" "$gradle_cmd" --quiet spotlessCheck || true
      else
        skip "${prefix}gradle spotless" "spotless not configured"
      fi
      if file_mentions 'checkstyle' build.gradle build.gradle.kts settings.gradle settings.gradle.kts; then
        run_named "${prefix}gradle checkstyleMain" "$gradle_cmd" --quiet checkstyleMain || true
      else
        skip "${prefix}gradle checkstyle" "checkstyle not configured"
      fi
    else
      skip "${prefix}gradle" "found Gradle build file but gradlew/gradle is not available"
    fi
  fi

  cd "$ROOT" || return 1
}

run_go_suite() {
  local dir="$1" prefix="$2" go_files="" unformatted=""
  if [ ! -d "${ROOT}/${dir}" ]; then
    fail "${prefix}go"
    printf 'preset directory not found: %s\n' "$dir"
    return 1
  fi
  cd "${ROOT}/${dir}" || { fail "${prefix}go"; return 1; }

  if ! is_exec go; then
    skip "${prefix}go" "go toolchain is not installed"
    cd "$ROOT" || return 1
    return 0
  fi

  go_files="$(find . \( -path './.git' -o -path './vendor' \) -prune -o -name '*.go' -type f -print | sed 's|^\./||' | sort)"
  if [ -z "$go_files" ]; then
    skip "${prefix}gofmt" "no .go files"
  else
    unformatted="$(printf '%s\n' "$go_files" | xargs gofmt -l)"
    if [ -n "$unformatted" ]; then
      fail "${prefix}gofmt -l"
      printf '%s\n' "$unformatted"
    else
      pass "${prefix}gofmt -l"
    fi
  fi
  run_named "${prefix}go vet" go vet ./... || true
  run_named "${prefix}go test" go test ./... || true
  if is_exec golangci-lint; then
    run_named "${prefix}golangci-lint" golangci-lint run || true
  else
    skip "${prefix}golangci-lint" "golangci-lint not installed"
  fi

  cd "$ROOT" || return 1
}

# --- Hook discovery ---
# A hook satisfies e2e, tlc, or live-smoke when its name matches, or when it
# contains a marker comment:  # sstack-satisfies: e2e | tlc | live-smoke
hook_dir="scripts/verify.d"
HOOKS=()
if [ -d "$hook_dir" ]; then
  while IFS= read -r hook; do
    [ -n "$hook" ] || continue
    HOOKS+=("$hook")
  done < <(find "$hook_dir" -maxdepth 1 -type f ! -name '.*' ! -name '*.md' -perm -u+x | sort)
fi

hook_has_marker() {
  local hook="$1" kind="$2"
  grep -Eiq '^[[:space:]]*(#|//)[[:space:]]*sstack-satisfies:[[:space:]]*'"$kind"'([[:space:]]|$)' "$hook" 2>/dev/null
}

hook_satisfies_live_smoke() {
  local hook="$1" base
  base="$(basename "$hook")"
  case "$base" in
    live|live.*|live-*|*-live|*-live.*|*live-smoke*|*verify-live*) return 0 ;;
  esac
  hook_has_marker "$hook" live-smoke || hook_has_marker "$hook" live
}

hook_satisfies_e2e() {
  local hook="$1" base
  base="$(basename "$hook")"
  case "$base" in
    e2e|e2e.*|e2e-*|*e2e*) return 0 ;;
  esac
  if hook_has_marker "$hook" e2e; then
    return 0
  fi
  case "$base" in
    *smoke*)
      if hook_satisfies_live_smoke "$hook"; then
        return 1
      fi
      return 0
      ;;
  esac
  return 1
}

hook_satisfies_tlc() {
  local hook="$1" base
  base="$(basename "$hook")"
  case "$base" in
    tlc|tlc.*|tlc-*|tla|tla.*|tla-*|*tla*|*tlc*) return 0 ;;
  esac
  hook_has_marker "$hook" tlc || hook_has_marker "$hook" tla
}

has_e2e_hook=0
has_live_smoke_hook=0
for hook in "${HOOKS[@]+"${HOOKS[@]}"}"; do
  [ -n "$hook" ] || continue
  hook_satisfies_e2e "$hook" && has_e2e_hook=1
  hook_satisfies_live_smoke "$hook" && has_live_smoke_hook=1
done

hook_is_required() {
  local hook="$1"
  if hook_satisfies_e2e "$hook" && require_e2e; then
    return 0
  fi
  if hook_satisfies_tlc "$hook" && require_tlc; then
    return 0
  fi
  if hook_satisfies_live_smoke "$hook" && require_live_smoke; then
    return 0
  fi
  return 1
}

# --- Execute configured language suites ---
for entry in "${PRESET_ENTRIES[@]+"${PRESET_ENTRIES[@]}"}"; do
  [ -n "$entry" ] || continue
  lang="${entry%%:*}"
  dir="${entry#*:}"
  if [ "$dir" = "." ]; then
    prefix=""
  else
    prefix="[${dir}] "
  fi
  case "$lang" in
    typescript) run_js_suite "$dir" "$prefix" || true ;;
    python) run_py_suite "$dir" "$prefix" || true ;;
    java) run_java_suite "$dir" "$prefix" || true ;;
    go) run_go_suite "$dir" "$prefix" || true ;;
    shell) ;;
  esac
done

# --- Shell ---
if is_exec shellcheck; then
  filtered=()
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    case "$f" in
      *.md) continue ;;
    esac
    if head -n 1 "$f" | grep -qE '^#!.*(bash|sh)'; then
      filtered+=("$f")
    elif [[ "$f" == *.sh ]]; then
      filtered+=("$f")
    fi
  done < <(find . \
    \( -path './.git' -o -path './node_modules' -o -path './.venv' -o -path './venv' \
       -o -path './dist' -o -path './build' \) -prune -o \
    -type f \( -name '*.sh' -o -path './scripts/*' \) -print | sed 's|^\./||' | sort)

  if [ "${#filtered[@]}" -eq 0 ]; then
    skip "shellcheck" "no shell scripts found"
  else
    run_named "shellcheck" shellcheck "${filtered[@]}" || true
  fi
else
  skip "shellcheck" "shellcheck not installed"
fi

# --- Feature map coverage check (docs/features.md <-> verification files) ---
check_feature_map() {
  local require_flag="$1"
  python3 -I - "$ROOT" "$require_flag" <<'PY'
import os
import re
import sys

root = sys.argv[1]
require_map = sys.argv[2] == "1"
features_path = os.path.join(root, "docs", "features.md")

if not os.path.isfile(features_path):
    if require_map:
        print("docs/features.md is missing while .sstack/require-feature-map is set")
        sys.exit(1)
    sys.exit(78)

with open(features_path, encoding="utf-8") as fh:
    lines = fh.read().splitlines()

def split_md_row(line):
    text = line.strip()
    if text.startswith("|"):
        text = text[1:]
    if text.endswith("|") and not text.endswith("\\|"):
        text = text[:-1]
    cells = []
    cur = []
    i = 0
    while i < len(text):
        ch = text[i]
        if ch == "\\" and i + 1 < len(text) and text[i + 1] in ("|", "\\"):
            cur.append(text[i + 1])
            i += 2
            continue
        if ch == "|":
            cells.append("".join(cur).strip())
            cur = []
            i += 1
            continue
        cur.append(ch)
        i += 1
    cells.append("".join(cur).strip())
    return cells

def is_separator_row(cells):
    if not cells:
        return False
    for c in cells:
        s = c.replace(" ", "")
        if not s or not re.fullmatch(r":?-{3,}:?", s):
            return False
    return True

# Parse the first Markdown table under the document (stopping at any ## section)
in_fence = False
header = None
rows = []
table_started = False

for raw in lines:
    stripped = raw.strip()
    if stripped.startswith("```") or stripped.startswith("~~~"):
        in_fence = not in_fence
        continue
    if in_fence:
        continue
    if stripped.startswith("## "):
        if table_started:
            break
        continue
    if "|" in stripped and stripped.startswith("|"):
        cells = split_md_row(stripped)
        if not table_started:
            header = cells
            table_started = True
            continue
        if len(rows) == 0 and is_separator_row(cells):
            continue
        rows.append(cells)
    elif table_started:
        break

if not header:
    if require_map:
        print("docs/features.md contains no feature table")
        sys.exit(1)
    sys.exit(78)

check_col = None
id_col = None
name_col = None
for idx, h in enumerate(header):
    hl = h.strip().lower()
    if re.search(r"检查标识|检查|验证方式|checks?|verification", hl):
        check_col = idx
    if id_col is None and re.fullmatch(r"id|编号|标识", hl):
        id_col = idx
    if name_col is None and re.search(r"功能|feature", hl):
        name_col = idx

if check_col is None:
    check_col = len(header) - 1
if name_col is None:
    name_col = 1 if (id_col == 0 and len(header) > 1) else 0

example_re = re.compile(r"^(?:示例\s*[：:]|example\s*[：:])", re.I)
example_rows = 0
real_rows = []

for r_idx, cells in enumerate(rows, start=1):
    # Pad short rows safely
    while len(cells) < len(header):
        cells.append("")
    if not any(c.strip() for c in cells):
        continue
    id_val = cells[id_col].strip() if id_col is not None and id_col < len(cells) else ""
    name_val = cells[name_col].strip() if name_col < len(cells) else ""
    if example_re.match(id_val) or example_re.match(name_val):
        example_rows += 1
        continue
    label = id_val or name_val or f"row #{r_idx}"
    if id_val and name_val and id_val != name_val:
        label = f"{id_val} ({name_val})"
    real_rows.append((label, cells[check_col].strip()))

if require_map and example_rows > 0:
    print(f"docs/features.md still contains {example_rows} template example row(s); remove 示例 rows before claiming completion")
    sys.exit(1)

if not real_rows:
    if require_map:
        print("docs/features.md has no feature rows")
        sys.exit(1)
    sys.exit(78)

# Collect verification files in repository
skip_dirs = {
    ".git", "node_modules", "vendor", ".venv", "venv", "dist", "build",
    "logs", "docs", ".sstack", ".agents", ".claude", ".cursor", "target",
    "coverage", ".next", ".nuxt", "__pycache__", "tools",
}
verify_dir_segments = {"e2e", "tests", "test", "__tests__", "spec", "specs"}
verify_file_re = re.compile(
    r"(?:_test\.go$|\.(?:test|spec)\.(?:ts|tsx|js|jsx|mjs|cjs)$|"
    r"(?:^test_.*|_test)\.py$|.*(?:Test|Tests|IT)\.java$|"
    r".*(?:test|smoke|e2e).*\.sh$)"
)

verify_files = {}
for current, dirs, files in os.walk(root):
    dirs[:] = [d for d in sorted(dirs) if d not in skip_dirs]
    rel_dir = os.path.relpath(current, root)
    parts = [] if rel_dir == "." else rel_dir.split(os.sep)
    in_verify_dir = any(p in verify_dir_segments for p in parts)
    in_verify_d = len(parts) >= 2 and parts[0] == "scripts" and parts[1] == "verify.d"
    for fname in sorted(files):
        if fname.startswith("."):
            continue
        if in_verify_d and fname.lower().endswith(".md"):
            continue
        if in_verify_dir or in_verify_d or verify_file_re.match(fname):
            fpath = os.path.join(current, fname)
            rel_path = os.path.relpath(fpath, root).replace(os.sep, "/")
            try:
                with open(fpath, encoding="utf-8", errors="ignore") as f:
                    verify_files[rel_path] = f.read()
            except OSError:
                continue

artifact_exts = (
    ".png", ".jpg", ".jpeg", ".gif", ".webp", ".svg",
    ".mp4", ".webm", ".log", ".md", ".txt", ".json", ".html", ".pdf",
)
code_exts = (
    ".ts", ".tsx", ".js", ".jsx", ".mjs", ".cjs",
    ".go", ".py", ".java", ".sh", ".tla", ".cfg",
)
placeholder_re = re.compile(r"^(?:<.*>|tbd|todo|fixme|n/a|-|待补|待填写|填写)$", re.I)

errors = []
verified_tokens = 0

for label, check_cell in real_rows:
    raw_tokens = [t.strip() for t in re.findall(r"`([^`]+)`", check_cell) if t.strip()]
    usable_tokens = []
    for tok in raw_tokens:
        if "::" not in tok and tok.lower().endswith(artifact_exts):
            continue
        if placeholder_re.match(tok):
            errors.append(f"  - {label}: placeholder token `{tok}` is not a valid check")
            continue
        if "::" not in tok and ("/" in tok or tok.lower().endswith(code_exts)):
            errors.append(
                f"  - {label}: bare file path `{tok}` is not specific enough; "
                "use `<path>::<check-id>` or a concrete test name / check ID"
            )
            continue
        usable_tokens.append(tok)

    if not usable_tokens:
        errors.append(
            f"  - {label}: missing backticked check identifier (e.g. `TestName`, `F-CHECK-ID`, or `e2e/file.spec.ts::check-id`)"
        )
        continue

    for tok in usable_tokens:
        if len(tok) < 2:
            errors.append(f"  - {label}: check identifier `{tok}` is too short")
            continue
        if "::" in tok:
            rel_target, symbol = tok.split("::", 1)
            rel_target = rel_target.strip().lstrip("./")
            symbol = symbol.strip()
            if not rel_target or not symbol or len(symbol) < 2:
                errors.append(f"  - {label}: malformed check reference `{tok}`")
                continue
            if rel_target.startswith("/") or ".." in rel_target.split("/"):
                errors.append(f"  - {label}: unsafe path in `{tok}`")
                continue
            if rel_target.startswith("docs/"):
                errors.append(f"  - {label}: `{tok}` cannot point inside docs/")
                continue
            full_target = os.path.join(root, rel_target)
            if not os.path.isfile(full_target):
                errors.append(f"  - {label}: referenced file not found for `{tok}`")
                continue
            try:
                with open(full_target, encoding="utf-8", errors="ignore") as tf:
                    content = tf.read()
            except OSError:
                errors.append(f"  - {label}: unable to read `{rel_target}`")
                continue
            if symbol not in content:
                errors.append(f"  - {label}: identifier `{symbol}` not found in `{rel_target}`")
                continue
            verified_tokens += 1
        else:
            found = any(tok in body for body in verify_files.values())
            if not found:
                errors.append(
                    f"  - {label}: check identifier `{tok}` not found in any test, e2e, spec, or scripts/verify.d/ file"
                )
                continue
            verified_tokens += 1

if errors:
    print("docs/features.md mechanical coverage check failed:")
    for err in errors:
        print(err)
    sys.exit(1)

print(f"{len(real_rows)} features, {verified_tokens} checks verified")
PY
}

if [ -f docs/features.md ] || require_feature_map; then
  if ! is_exec python3; then
    if require_feature_map; then
      fail "feature-map"
      printf 'python3 is required to verify docs/features.md (.sstack/require-feature-map)\n'
    else
      skip "feature-map" "python3 not installed"
    fi
  else
    fm_req=0
    require_feature_map && fm_req=1
    fm_log="$(mktemp)"
    check_feature_map "$fm_req" >"$fm_log" 2>&1
    fm_rc=$?
    if [ "$fm_rc" -eq 0 ]; then
      fm_msg="$(cat "$fm_log")"
      pass "feature-map (${fm_msg})"
    elif [ "$fm_rc" -eq 78 ]; then
      skip "feature-map" "only template example rows in docs/features.md"
    else
      fail "feature-map"
      cat "$fm_log"
    fi
    rm -f "$fm_log"
  fi
fi

# --- TLA+ ---
# Optional (default, including yetone): skip if no specs or no TLC.
# Required (poteto when .sstack/require-tlc is present): missing TLC, missing
# specs, or a spec without a matching .cfg is a failure, not a skip.
#
# Config pairing: a .cfg in the same directory is bound to the longest .tla
# stem that is a prefix of the cfg stem. Exact matches (Foo.cfg) and extra
# configs (FooFull.cfg, Foo.full.cfg, Foo-full.cfg, Foo_full.cfg) are all
# collected. Per-model flags come from a sidecar Foo.tlc-flags or
# FooFull.tlc-flags (whitelist only: -deadlock, -workers, -dfid, -lncheck,
# -coverage, -nowarning, -terse, -cleanup).
# Every TLC run gets a temporary -metadir so states/ is not left in the repo.
tla_files=()
while IFS= read -r f; do
  [ -n "$f" ] || continue
  tla_files+=("$f")
done < <(find . \( -path './.git' -o -path './node_modules' -o -path './tools' \) -prune -o -name '*.tla' -type f -print 2>/dev/null | sort)

cfg_stem_matches_spec() {
  local cfg_stem="$1" spec_stem="$2"
  case "$cfg_stem" in
    "$spec_stem"|"$spec_stem".*|"$spec_stem"-*|"$spec_stem"_*) return 0 ;;
  esac
  case "$cfg_stem" in
    "$spec_stem"[A-Z]*) return 0 ;;
  esac
  return 1
}

# Print "spec<TAB>cfg" lines for every bound config.
list_tla_runs() {
  local cfg cfg_dir cfg_stem
  local spec spec_dir spec_stem
  local best best_len len
  while IFS= read -r cfg; do
    [ -n "$cfg" ] || continue
    cfg_dir="$(dirname "$cfg")"
    cfg_stem="$(basename "$cfg" .cfg)"
    best=""
    best_len=0
    for spec in "${tla_files[@]}"; do
      spec_dir="$(dirname "$spec")"
      [ "$spec_dir" = "$cfg_dir" ] || continue
      spec_stem="$(basename "$spec" .tla)"
      if cfg_stem_matches_spec "$cfg_stem" "$spec_stem"; then
        len=${#spec_stem}
        if [ "$len" -gt "$best_len" ]; then
          best="$spec"
          best_len=$len
        fi
      fi
    done
    if [ -n "$best" ]; then
      printf '%s\t%s\n' "$best" "$cfg"
    fi
  done < <(find . \( -path './.git' -o -path './node_modules' -o -path './tools' \) -prune -o -name '*.cfg' -type f -print 2>/dev/null | sort)
}

# Validate and print whitespace-separated extra TLC flags from a sidecar file.
# Prints nothing (and returns 0) if the file is missing. Returns 1 on a bad token.
read_tlc_flags() {
  local file="$1"
  [ -f "$file" ] || return 0
  local raw word expect=""
  raw="$(sed -e 's/#.*//' "$file" | tr '\r\n\t' '   ')"
  # shellcheck disable=SC2086
  set -- $raw
  for word in "$@"; do
    [ -n "$word" ] || continue
    if [ -n "$expect" ]; then
      case "$expect" in
        workers)
          case "$word" in
            auto|[0-9]|[0-9][0-9]|[0-9][0-9][0-9]) printf '%s ' "$word" ;;
            *) printf 'invalid value in %s: %s (expected workers count or auto)\n' "$file" "$word" >&2; return 1 ;;
          esac
          ;;
        dfid)
          case "$word" in
            [0-9]|[0-9][0-9]|[0-9][0-9][0-9]) printf '%s ' "$word" ;;
            *) printf 'invalid value in %s: %s (expected integer)\n' "$file" "$word" >&2; return 1 ;;
          esac
          ;;
        lncheck)
          case "$word" in
            final|full) printf '%s ' "$word" ;;
            *) printf 'invalid value in %s: %s (expected final or full)\n' "$file" "$word" >&2; return 1 ;;
          esac
          ;;
      esac
      expect=""
      continue
    fi
    case "$word" in
      -deadlock|-nowarning|-terse|-coverage|-cleanup)
        printf '%s ' "$word"
        ;;
      -workers) printf '%s ' "$word"; expect=workers ;;
      -dfid) printf '%s ' "$word"; expect=dfid ;;
      -lncheck) printf '%s ' "$word"; expect=lncheck ;;
      *)
        printf 'unsupported flag in %s: %s\n' "$file" "$word" >&2
        printf 'allowed: -deadlock -nowarning -terse -coverage -cleanup -workers N|auto -dfid N -lncheck final|full\n' >&2
        return 1
        ;;
    esac
  done
  if [ -n "$expect" ]; then
    printf 'missing value after flag in %s\n' "$file" >&2
    return 1
  fi
  return 0
}

flags_for_tla_run() {
  local spec="$1" cfg="$2"
  local flags="" candidate
  for candidate in "${cfg%.cfg}.tlc-flags" "${spec%.tla}.tlc-flags"; do
    [ -f "$candidate" ] || continue
    if ! flags="$(read_tlc_flags "$candidate")"; then
      return 1
    fi
    printf '%s' "$flags"
    return 0
  done
  return 0
}

run_tlc_config() {
  local spec="$1" cfg="$2"
  local name flags metadir rc=0
  name="tlc $(basename "$cfg")"
  if ! flags="$(flags_for_tla_run "$spec" "$cfg")"; then
    fail "$name"
    printf 'rejected tlc-flags sidecar for %s\n' "$cfg"
    return 1
  fi
  metadir="$(mktemp -d "${TMPDIR:-/tmp}/sstack-tlc.XXXXXX")"
  # shellcheck disable=SC2086
  if run_named "$name" "${tlc_words[@]}" -metadir "$metadir" $flags -config "$cfg" "$spec"; then
    rc=0
  else
    rc=1
  fi
  rm -rf "$metadir"
  return "$rc"
}

if require_tlc && [ "${#tla_files[@]}" -eq 0 ]; then
  fail "tla+"
  printf 'required formal models (.sstack/require-tlc) but no .tla specs were found under spec/, specs/, or elsewhere\n'
elif [ "${#tla_files[@]}" -eq 0 ]; then
  skip "tla+" "no .tla specs"
else
  tlc_line=""
  if tlc_line="$(find_tlc_invocation)"; then
    # shellcheck disable=SC2206
    tlc_words=($tlc_line)
    tla_runs=()
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      tla_runs+=("$line")
    done < <(list_tla_runs)
    covered_specs=()
    if [ "${#tla_runs[@]}" -gt 0 ]; then
      for line in "${tla_runs[@]}"; do
        spec="${line%%	*}"
        cfg="${line#*	}"
        covered_specs+=("$spec")
        run_tlc_config "$spec" "$cfg" || true
      done
    fi
    for spec in "${tla_files[@]}"; do
      spec_covered=0
      for covered in "${covered_specs[@]+"${covered_specs[@]}"}"; do
        [ "$covered" = "$spec" ] && spec_covered=1 && break
      done
      if [ "$spec_covered" -eq 0 ]; then
        name="tlc $(basename "$spec")"
        if require_tlc; then
          fail "$name"
          printf '%s has no matching .cfg (accepted names: %s.cfg, %sFull.cfg, %s.full.cfg, %s-full.cfg)\n' \
            "$spec" "$(basename "$spec" .tla)" "$(basename "$spec" .tla)" "$(basename "$spec" .tla)" "$(basename "$spec" .tla)"
        else
          skip "$name" "no matching .cfg"
        fi
      fi
    done
  elif require_tlc; then
    fail "tla+"
    printf 'required formal models but TLC was not found. Install a JDK and run bin/sstack-install-tlc, or put tla2tools.jar at tools/tla2tools.jar\n'
  else
    skip "tla+" "found .tla specs but tlc/tlc2/tla2tools.jar is not available"
  fi
fi

# --- E2E / Playwright ---
# Optional (default): skip if no config, no browser runner, or no base URL.
# Required (poteto when .sstack/require-e2e is present): missing runner or
# missing tests is a failure.
# A scripts/verify.d hook can satisfy this requirement (name matches *e2e* or
# non-live *smoke*, or `# sstack-satisfies: e2e`). When such a hook is present
# without a playwright.config.*, do not trigger Playwright solely on [ -d e2e ],
# and never invoke Python's `playwright` CLI as `@playwright/test`.
has_pw_config_in_dir() {
  local dir="$1" f
  for f in playwright.config.ts playwright.config.js playwright.config.mjs playwright.config.cjs; do
    [ -f "${ROOT}/${dir}/${f}" ] && return 0
  done
  return 1
}

is_node_playwright_test() {
  local cmd="$1"
  "$cmd" test --help >/dev/null 2>&1
}

pw_dir=""
if has_pw_config_in_dir "."; then
  pw_dir="."
else
  for _js_dir in "${JS_PRESET_DIRS[@]+"${JS_PRESET_DIRS[@]}"}"; do
    [ "$_js_dir" = "." ] && continue
    if has_pw_config_in_dir "$_js_dir"; then
      pw_dir="$_js_dir"
      break
    fi
  done
  unset _js_dir
fi

if [ -z "$pw_dir" ] && [ "$has_e2e_hook" -eq 0 ] && [ -d e2e ]; then
  pw_dir="."
fi

has_playwright_config=0
[ -n "$pw_dir" ] && has_playwright_config=1

if [ "$QUICK" -eq 1 ]; then
  if [ "$has_playwright_config" -eq 1 ] || [ "$has_e2e_hook" -eq 1 ] || require_e2e; then
    skip "e2e" "--quick / SSTACK_VERIFY_QUICK skips UI walkthroughs; not evidence of completion"
  fi
elif require_e2e && [ "$has_playwright_config" -eq 0 ] && [ "$has_e2e_hook" -eq 0 ]; then
  fail "e2e"
  printf 'required UI verification (.sstack/require-e2e) but no playwright config, e2e/ directory, or e2e-satisfying scripts/verify.d hook was found\n'
elif [ "$has_playwright_config" -eq 0 ]; then
  if [ "$has_e2e_hook" -eq 1 ]; then
    : # satisfied by a hook; the hook section will run it
  else
    skip "playwright" "no playwright config, e2e/ directory, or e2e-satisfying verify.d hook"
  fi
else
  pw_cmd=""
  pw_wrong_binary=0
  if [ -x "${ROOT}/${pw_dir}/node_modules/.bin/playwright" ] && is_node_playwright_test "${ROOT}/${pw_dir}/node_modules/.bin/playwright"; then
    pw_cmd="${ROOT}/${pw_dir}/node_modules/.bin/playwright"
  elif [ "$pw_dir" != "." ] && [ -x "${ROOT}/node_modules/.bin/playwright" ] && is_node_playwright_test "${ROOT}/node_modules/.bin/playwright"; then
    pw_cmd="${ROOT}/node_modules/.bin/playwright"
  elif is_exec playwright; then
    if is_node_playwright_test playwright; then
      pw_cmd="playwright"
    else
      pw_wrong_binary=1
    fi
  fi

  if [ -z "$pw_cmd" ]; then
    if [ "$pw_wrong_binary" -eq 1 ]; then
      pw_reason="playwright on PATH does not support 'test' (likely Python playwright; install @playwright/test)"
    else
      pw_reason="playwright (@playwright/test) is not installed"
    fi
    if require_e2e && [ "$has_e2e_hook" -eq 0 ]; then
      fail "playwright"
      printf 'required UI verification but %s (and no e2e-satisfying verify.d hook is present)\n' "$pw_reason"
    elif require_e2e && [ "$has_e2e_hook" -eq 1 ]; then
      skip "playwright" "$pw_reason; e2e will be provided by a verify.d hook"
    else
      skip "playwright" "$pw_reason"
    fi
  else
    pw_label="playwright"
    [ "$pw_dir" != "." ] && pw_label="[${pw_dir}] playwright"
    if require_e2e || [ -n "${SSTACK_E2E_BASE_URL:-}" ] || [ -n "${PLAYWRIGHT_BASE_URL:-}" ]; then
      cd "${ROOT}/${pw_dir}" || { fail "$pw_label"; cd "$ROOT" || true; }
      if [ "$(pwd)" = "${ROOT}/${pw_dir}" ] || [ "$pw_dir" = "." ]; then
        run_named "$pw_label" "$pw_cmd" test || true
      fi
      cd "$ROOT" || true
    else
      skip "$pw_label" "set SSTACK_E2E_BASE_URL (or PLAYWRIGHT_BASE_URL) to enable, or add Playwright webServer and .sstack/require-e2e"
    fi
  fi
fi

# --- Live external dependency smoke gate ---
if [ "$QUICK" -eq 1 ] || [ "$OFFLINE" -eq 1 ]; then
  if [ "$has_live_smoke_hook" -eq 1 ] || require_live_smoke; then
    skip "live-smoke" "--quick/--offline skips live external smoke hooks; not evidence of real-dependency readiness"
  fi
elif require_live_smoke && [ "$has_live_smoke_hook" -eq 0 ]; then
  fail "live-smoke"
  printf 'required live external dependency smoke (.sstack/require-live-smoke) but no live-smoke hook was found in scripts/verify.d/\n'
fi

# --- Extension hooks ---
run_hook() {
  local hook="$1"
  local name
  name="hook $(basename "$hook")"
  if [ "$QUICK" -eq 1 ] && hook_satisfies_e2e "$hook"; then
    skip "$name" "--quick skips UI walkthrough hooks"
    return 0
  fi
  if { [ "$QUICK" -eq 1 ] || [ "$OFFLINE" -eq 1 ]; } && hook_satisfies_live_smoke "$hook"; then
    skip "$name" "--quick/--offline skips live external smoke hooks"
    return 0
  fi
  local log rc
  log="$(mktemp)"
  if "$hook" >"$log" 2>&1; then
    rc=0
  else
    rc=$?
  fi
  if [ "$rc" -eq 0 ]; then
    pass "$name"
    rm -f "$log"
    return 0
  fi
  if [ "$rc" -eq "$HOOK_SKIP" ]; then
    if hook_is_required "$hook"; then
      fail "$name"
      printf 'hook exited %s (skip) but this check is required\n' "$HOOK_SKIP"
      cat "$log"
      rm -f "$log"
      return 1
    fi
    skip "$name" "hook exited $HOOK_SKIP (skip)"
    rm -f "$log"
    return 0
  fi
  fail "$name"
  cat "$log"
  rm -f "$log"
  return 1
}

if [ -d "$hook_dir" ]; then
  if [ "${#HOOKS[@]}" -eq 0 ]; then
    skip "verify.d" "no executable hooks"
  else
    for hook in "${HOOKS[@]}"; do
      run_hook "$hook" || true
    done
  fi
fi

echo
if [ "$QUICK" -eq 1 ]; then
  echo "verify summary: passed=$passed skipped=$skipped failed=$failed (quick; UI walkthroughs and live-smoke were skipped)"
elif [ "$OFFLINE" -eq 1 ]; then
  echo "verify summary: passed=$passed skipped=$skipped failed=$failed (offline; live-smoke was skipped — mock/offline regression only)"
else
  echo "verify summary: passed=$passed skipped=$skipped failed=$failed"
fi
if [ "$failed" -gt 0 ]; then
  printf '  failed steps: %s\n' "${failures[*]}"
  exit 1
fi
exit 0
