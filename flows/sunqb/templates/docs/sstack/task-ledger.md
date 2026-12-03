# sunqb 任务台账

只有主协调器可以修改本文件；Triager、Fixer、Diff Reviewer 只返回结构化结果。正常 `FIXED_PENDING_REVIEW` 只在这里和会话汇总出现，不触发外部通知。

状态：`TRIAGING` / `NOT_A_BUG` / `UNCERTAIN` / `NEEDS_USER_CONFIRM` / `BLOCKED` / `APPROVED_FOR_FIX` / `FIXING` / `DIFF_REVIEW` / `FIXED_PENDING_REVIEW`。

| ID | 状态 | owner | fixClosesLatestRepro | 修复组 | affectedFiles | 最新证据 | 通知 |
| --- | --- | --- | --- | --- | --- | --- | --- |
