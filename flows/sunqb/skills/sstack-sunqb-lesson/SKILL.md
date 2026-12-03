---
name: sstack-sunqb-lesson
description: 在 sunqb 流程中即时更新 LESSONS.md 病历本，并将普适教训双向链接到 AGENTS.md。Use for /sstack-sunqb-lesson、缺陷解决、联调踩坑、误判返工或用户纠正。无需等待三天；同类复发追加原 L-NNN。
---

# sstack-sunqb-lesson

只有主协调器执行写入；子 Agent 只返回证据。先读完整 `LESSONS.md`、`AGENTS.md` 和本次结构化结论，不凭印象编病历。

1. 触发时机：缺陷解决、联调踩坑、误判返工或用户纠正后立即记录，不等定期复盘。
2. 命中同类病历：在原 `L-NNN` 下追加复发日期、模块、差异和证据，不重复开号；若新证据推翻旧根因，明确更正并保留历史。
3. 新病历：在 `<!-- NEW_LESSON_ENTRY -->` 后顶部插入下一个 `L-NNN`，包含日期、模块，以及**现象 → 根因 → 排查 → 解决 → 预防**和可定位证据。
4. 普适性判断：跨任务、跨模块或属于长期架构边界/设计红线的教训，立即提炼到 `AGENTS.md`，不等待固定 Seen 次数。病历写规则锚点，规则回链 `L-NNN`。
5. 双向同步不是复制全文：病历保留证据和复发记录，手册保留长期规则。规则失效时回链病历重审并移除过期约束。
6. 能固化为测试、lint、类型或契约检查的预防措施同时实施，并在病历链接；不能只写提醒。但也不能用检查替代本次根因与排查证据。
7. 更新 `docs/sstack/task-ledger.md` 的证据链接，按 `docs/reporting.md` 决定是否通知。正常 `FIXED_PENDING_REVIEW` 保持静默。
8. 改动预防措施或规则后运行必要的完整 `bash scripts/verify.sh`，如实报告结果。
