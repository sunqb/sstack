---
name: sstack-sunqb-review
description: 在 sunqb 流程中由独立只读 Diff Reviewer 对照最新 reproPath、diff 和真实验证证据签发 PASS 或 REJECT。Use for /sstack-sunqb-review、独立 Diff 复核。Reviewer 不改代码、不写台账或 LESSONS。
---

# sstack-sunqb-review

本技能必须在**独立只读上下文**执行。Antigravity 新建 `invoke_subagent`；Claude Code 使用 `diff-reviewer`；无 subagent 时开启全新 Review 轮次。不要复用 Triager 或 Fixer 的结论作为审查结论。

## 输入

- 原始最新 `reproPath`、入参、预期与 `rootCause`；
- 批准的 `affectedFiles`、修复组边界和当前完整 diff；
- 单元测试、真实数据/真实接口证据和完整 verify 输出；
- 相关规格与 `LESSONS.md` 中的关联病历。

只读查看代码、主协调器提供的完整 diff/status 和证据。Claude Reviewer 不开放 Bash，大 diff 由主协调器放到项目外临时只读文件供 Read 读取。不得修改文件、运行格式化写入、恢复代码、写台账/LESSONS、commit/push 或通知外部系统。

## 逐项复核

1. 改动直接服务于根因，能闭环**最新**复现，而非旧工单或实现者自造场景。
2. 符合最小改动，无 sideFindings、无关重排或越界文件。
3. 未触碰设计红线：无去虚词/去「的」/去括号/通配符/正则硬猜等特例，无读接口 `LIKE` 扫 JSON 兜底，无迎合脏数据的启发式补偿。
4. 测试真实覆盖复现场景；移除修复后针对性测试应失败，不能只测新增补丁自身。mock 未冒充真实接口闭环。
5. 共享模块、并行边界、新老数据兼容、回滚和下游回归符合规格。

返回：

```yaml
verdict: PASS | REJECT
latestReproClosed: true | false
checkedFiles: []
findings:
  - severity: BLOCKER | MAJOR | MINOR
    file: <path>
    reason: <可定位理由>
evidenceGaps: []
```

任一硬项不满足即 `REJECT`。Reviewer 只给结论；主协调器负责安全撤销、台账、病历和通知。没有独立上下文时不得自行给 PASS，交给用户或另一独立审查者。
