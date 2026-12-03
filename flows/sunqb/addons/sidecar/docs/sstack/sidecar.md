# sunqb 可选 sidecar

本附加件只在 `--with sidecar` 时安装。脚本是显式调用的一次性工具，不是守护进程，不会创建 cron 或定时巡检。

- `bash scripts/sunqb-sidecar.sh scan`：只读列出需要人工关注的台账行；无异常时输出 `no attention-required ledger rows`。
- `bash scripts/sunqb-sidecar.sh notify STATUS MESSAGE`：主协调器明确决定后发送异常通知。`FIXED_PENDING_REVIEW` 和普通成功状态会被拒绝。
- 环境变量：`SSTACK_SUNQB_WEBHOOK_URL`（必填才发送）、`SSTACK_SUNQB_NOTIFY_KIND=dingtalk|feishu|generic`、`SSTACK_SUNQB_LEDGER`（可选台账路径）。

通知前脱敏，只发送状态与必要摘要。项目已有调度器时可以调用 `scan`，但调度不是 sunqb 流程的验收条件。
