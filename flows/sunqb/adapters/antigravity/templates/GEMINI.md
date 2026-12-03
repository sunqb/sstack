@AGENTS.md
@LESSONS.md
@docs/reporting.md

# Antigravity 角色隔离

主协调器用 `invoke_subagent` 分别创建角色，不能用同一会话的自我检查替代独立闸门：

1. **Triager**：每次只读排查调用新的 `invoke_subagent`，任务中明确禁止 Write/Edit、编译测试、台账与 LESSONS 写入；最多并行 4 个。
2. **Fixer**：只有主协调器 Gate 通过后调用新的 `invoke_subagent`，输入批准文件、最新 reproPath 和边界；修复并行最多 2 个且文件零重叠。
3. **Diff Reviewer**：实现结束后调用另一个全新的 `invoke_subagent`，只提供原始 reproPath、diff、批准边界和证据，要求只读输出 PASS/REJECT；不得复用 Fixer 实例或自评结论。

所有状态台账、LESSONS、通知与安全撤销只由主协调器执行。Fixer 每次写入前保存实际文件 pre-image（含越界/新建），完成后对全部实际改动记录 post-fixer 清单。REJECT 时当前文件与清单一致且 pre-image 完整才恢复；有并发修改或缺 pre-image 则保留现场并转人工。禁止 broad reset/clean。正常 `FIXED_PENDING_REVIEW` 静默。

若当前 Antigravity 版本不能提供 `invoke_subagent` 或独立上下文，按 `docs/sstack/role-isolation.md` 降级为独立轮次；无法独立 Review 时交用户审查，不得自行签发 PASS。
