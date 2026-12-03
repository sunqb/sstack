---
name: sstack-sunqb-verify
description: 在 sunqb 流程中运行完整 scripts/verify.sh，核对单测、真实数据/真实接口闭环、独立 Diff Review 和台账证据。Use for /sstack-sunqb-verify、验证修复、准备人工 review。--quick 和 mock 不能作为完成证据。
---

# sstack-sunqb-verify

1. 读 `AGENTS.md`、相关 `LESSONS.md`、最新 `reproPath` 和变更规格，确认验证的是当前 reviewed head，不是旧包或旧 diff。
2. 在项目根运行完整 `bash scripts/verify.sh`，不得用 `--quick` 交差；较久时后台运行并写 `logs/verify.log`。报告 passed/skipped/failed 和每项 skip 理由。
3. 核对针对性单元测试确实覆盖最新复现；可行时移除修复确认测试会失败。编译通过或只验证补丁辅助函数不算。
4. 使用真实数据和真实接口/页面执行端到端闭环，记录环境、时间、入参、可观察结果和证据位置。严禁为验证写脏测试环境；必须写入的测试数据需既有测试流程授权并可清理。只读环境无法闭环时标 `BLOCKED`，不能用 mock 替代。
5. 本技能可先于独立 Review 执行，用以上结果形成 Review 所需的证据包；此时保持 `DIFF_REVIEW`，不要因为验证通过就提前写成功状态。若已有 `sstack-sunqb-review` 结论，核对其独立 `PASS`。没有独立 Reviewer、存在未解决 REJECT 或证据缺口时不得记 `FIXED_PENDING_REVIEW`。
6. 共享模块变更必须看到本地依赖重新安装和下游回归；并行组必须仍能证明文件零重叠。
7. 对照 `docs/sstack/task-ledger.md`、`docs/reporting.md` 和 `LESSONS.md`：Review 前只能保持 `DIFF_REVIEW`，不得提前写成功状态或病历；Review PASS 且 Record 完成后，再核对状态与证据一致、病历由主协调器即时更新、正常待审未外推、异常通知符合分级。
8. 最终先给 2～3 条白话结论和新老数据处理，再给命令输出、文件清单、真实环境证据及未跑项。任何 fail、真实闭环缺失或独立复核缺失都意味着不能宣称完成。
