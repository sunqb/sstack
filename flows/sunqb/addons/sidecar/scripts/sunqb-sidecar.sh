#!/usr/bin/env bash
# Optional sunqb sidecar. Explicit invocation only: no loop, cron, or background process.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LEDGER="${SSTACK_SUNQB_LEDGER:-${ROOT}/docs/sstack/task-ledger.md}"

usage() {
  cat <<'USAGE'
用法:
  bash scripts/sunqb-sidecar.sh scan
  bash scripts/sunqb-sidecar.sh notify STATUS MESSAGE

scan   只读显示 NEEDS_USER_CONFIRM / NOT_A_BUG / UNCERTAIN / BLOCKED 台账行。
notify 由主协调器显式发送异常通知；FIXED_PENDING_REVIEW 永远拒绝推送。
       需要 SSTACK_SUNQB_WEBHOOK_URL 和 curl、python3。
       SSTACK_SUNQB_NOTIFY_KIND=dingtalk|feishu|generic（默认 generic）。

本脚本不创建定时器，不修改台账、工单或 git 历史。
USAGE
}

scan() {
  [ -f "$LEDGER" ] || { printf 'error: 台账不存在：%s\n' "$LEDGER" >&2; exit 1; }
  local line status found=0
  while IFS= read -r line; do
    case "$line" in
      \|*) ;;
      *) continue ;;
    esac
    # The second Markdown table column is the status. Evidence or notes may
    # mention an old BLOCKED without changing a FIXED_PENDING_REVIEW row.
    status="${line#*|}"
    status="${status#*|}"
    status="${status%%|*}"
    status="${status#"${status%%[![:space:]]*}"}"
    status="${status%"${status##*[![:space:]]}"}"
    case "$status" in
      NEEDS_USER_CONFIRM|NOT_A_BUG|UNCERTAIN|BLOCKED)
        printf '%s\n' "$line"
        found=1
        ;;
    esac
  done < "$LEDGER"
  if [ "$found" -eq 0 ]; then
    printf 'no attention-required ledger rows\n'
  fi
}

notify() {
  local status="$1" message="$2"
  case "$status" in
    NEEDS_USER_CONFIRM|NOT_A_BUG|UNCERTAIN|BLOCKED) ;;
    FIXED_PENDING_REVIEW)
      printf 'error: FIXED_PENDING_REVIEW 必须静默，拒绝推送\n' >&2
      exit 2
      ;;
    *)
      printf 'error: 状态 %s 不允许自动通知；仅异常状态可由主协调器显式发送\n' "$status" >&2
      exit 2
      ;;
  esac
  [ -n "${SSTACK_SUNQB_WEBHOOK_URL:-}" ] || {
    printf 'error: 未配置 SSTACK_SUNQB_WEBHOOK_URL；未发送\n' >&2
    exit 1
  }
  command -v curl >/dev/null 2>&1 || { printf 'error: curl 不可用；未发送\n' >&2; exit 1; }
  command -v python3 >/dev/null 2>&1 || { printf 'error: python3 不可用；未发送\n' >&2; exit 1; }

  local kind="${SSTACK_SUNQB_NOTIFY_KIND:-generic}" payload
  payload="$(python3 -I - "$kind" "$status" "$message" <<'PY'
import json
import sys

kind, status, message = sys.argv[1:]
text = f"[sunqb] {status}: {message}"
if kind == "dingtalk":
    payload = {"msgtype": "text", "text": {"content": text}}
elif kind == "feishu":
    payload = {"msg_type": "text", "content": {"text": text}}
elif kind == "generic":
    payload = {"source": "sstack-sunqb", "status": status, "message": message}
else:
    raise SystemExit("SSTACK_SUNQB_NOTIFY_KIND must be dingtalk, feishu, or generic")
print(json.dumps(payload, ensure_ascii=False))
PY
)"
  curl --fail --silent --show-error --connect-timeout 5 --max-time 15 \
    -H 'Content-Type: application/json' --data "$payload" \
    "$SSTACK_SUNQB_WEBHOOK_URL" >/dev/null
  printf 'sent: %s (%s)\n' "$status" "$kind"
}

case "${1:-}" in
  -h|--help) usage ;;
  scan)
    [ "$#" -eq 1 ] || { usage >&2; exit 2; }
    scan
    ;;
  notify)
    [ "$#" -ge 3 ] || { usage >&2; exit 2; }
    status="$2"
    shift 2
    notify "$status" "$*"
    ;;
  *) usage >&2; exit 2 ;;
esac
