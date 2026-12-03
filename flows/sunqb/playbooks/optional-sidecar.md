# 可选 sidecar，不是默认定时巡检

只有用户明确要求时才执行：

```sh
sstack-init . --flow sunqb --preset shell --agent auto --with sidecar
```

它安装 `scripts/sunqb-sidecar.sh`：

- `scan`：只读扫描 `docs/sstack/task-ledger.md`，仅显示需人工关注的行，正常 `FIXED_PENDING_REVIEW` 保持静默。
- `notify STATUS MESSAGE`：由主协调器显式调用，仅允许异常状态；需要 `SSTACK_SUNQB_WEBHOOK_URL`，按 `SSTACK_SUNQB_NOTIFY_KIND=dingtalk|feishu|generic` 组装消息。

脚本不会启动循环、安装 cron、修改工单或自动提交。若项目已有调度器，可把 `scan` 作为一个可选触发形态；调度频率、通知接收人和密钥都由项目自行管理。

Webhook 属外部发送：只发必要状态和摘要，先脱敏，不能包含数据库敏感行、凭据或完整私有日志。没有 Webhook 配置时通知命令失败并说明，不得假装已发送。
