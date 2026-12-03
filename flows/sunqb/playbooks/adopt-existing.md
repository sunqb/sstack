# 已有项目接入 sunqb flow

人类只需说「用 sstack 的 sunqb 流程接管这个项目」，可附带 `--agent` 对应工具。agent 负责全部落地。

1. 确认 `.sstack/flow` 不与其他 flow 冲突。
2. 探测语言 preset 和 Agent。显式执行：
   `sstack-init /path/to/project --flow sunqb --preset <preset> --agent antigravity|claude|cursor|codex|all`
   未指定 Agent 时使用 `--agent auto`。
3. 阅读 `skip:`：已有 AGENTS、CLAUDE、GEMINI、规则或构建文件不会被覆盖。合并必要内容，不替换项目已有约束。
4. 把真实构建/测试命令、模块边界写入 `AGENTS.md`；没有真实证据时不在 `LESSONS.md` 编病历。
5. 核对对应原生配置：Antigravity 的 GEMINI 与 `invoke_subagent` 指令、Claude 的三个 agent、Cursor 的三类规则、Codex 的通用独立轮次。
6. 将项目已有检查接到 `scripts/verify.sh` 或 `scripts/verify.d/`。
7. 完整运行 `bash scripts/verify.sh`。已有项目首次输出是基线，预先存在的失败如实报告，不在接管轮大修。
8. 只有显式需要可选扫描/通知模板时才追加 `--with sidecar`；它不会创建定时任务。

重复执行 init 是安全的；`.sstack/agent` 让后续 `auto` 保持第一次选择。
