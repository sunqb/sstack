---
name: sstack-sunqb-triage
description: 在 sunqb 流程中执行缺陷 Triage → Gate → Fix → Diff Review 闭环。Use for /sstack-sunqb-triage、缺陷排查、重开提单、跨模块最小修复编排。先证伪再修码；只有本端且能闭环最新复现才允许 Fixer 改码。
---

# sstack-sunqb-triage

主协调器执行本技能。先读 `AGENTS.md`、按关键字检索 `LESSONS.md` 和相关规格。角色调用遵循 `docs/sstack/role-isolation.md`：Antigravity 使用 `invoke_subagent`，Claude Code 使用项目 subagent，其他工具使用独立轮次。

## 1. 只读 Triager

每个任务使用独立 Triager；只读排查最多并行 4 个。Triager 严禁修改文件、编译测试、写台账或 LESSONS。可以只读查测试库、只读 SSH 查测试服日志、无头浏览器核查页面，但不得写测试环境或泄露敏感数据。

必须优先证伪“提单/重开就是代码 Bug”：核对测试筛选与真实数据、旧归因、旧包/缓存/历史脏数据、上游参数和既有规格。返回：

```yaml
owner: BACKEND | FRONTEND | PRODUCT | NOT_A_BUG | UNCERTAIN | BLOCKED
reproPath: <最新步骤、环境、接口与入参；没有则写缺失>
fixClosesLatestRepro: true | false
rootCause: <独立证据支持的根因；不能确认就明确存疑>
affectedModules: []
affectedFiles: []
mergeHint: <同根因、同接口或文件交集的合并线索>
sideFindings: []
evidence: [<代码/契约/实时数据/日志证据>]
```

`sideFindings` 与最新复现无关，只供汇报，不能打包修复。

## 2. 主协调器 Gate

- 仅当 `owner` 属于当前端且 `fixClosesLatestRepro=true` 才置 `APPROVED_FOR_FIX`。其他情况严禁改码，置 `NEEDS_USER_CONFIRM` 或 `BLOCKED`，按 `docs/reporting.md` 通知。
- 同根因、同接口或 `affectedFiles` 有交集的任务合并为一个修复组。
- 修复只有位于不同独立业务模块、不改共享底层、文件零重叠时才可并行，最多 2 组；其余串行。共享模块改后必须重新安装本地依赖并回归下游。
- 只有主协调器写 `docs/sstack/task-ledger.md`。子 Agent 不得写台账或 LESSONS。

## 3. Fixer 最小修复

每个修复组分派新的 Fixer，只提供已批准文件、根因、最新复现和边界。主协调器建立修复事务：记录 pre-fixer 工作树 status/diff，保存批准文件是否存在及其原文件快照，并提供项目外临时事务目录。Fixer 在**每一次写入前**必须把该实际文件的 pre-image 和路径写入事务目录，包括意外越界文件和新建文件；发现越界仍应立即停手。Fixer 完成后，主协调器比较 pre/post 工作树，列出本次全部实际改动文件（不仅是批准清单），并立即记录这些文件的 **post-fixer 哈希与存在性清单**。缺少任一实际改动文件的 pre-image 时不得自动撤销，标 `BLOCKED` 并保留现场交人工处理。

Fixer 只能修改批准文件；需越界或触及共享模块时立即停手。禁止 sideFindings、特例启发式补丁、读接口 `LIKE` 扫 JSON。上游模型输出、提示词或产品口径问题返回 `NEEDS_USER_CONFIRM`。

必须提供单元测试和真实数据/真实接口端到端证据。不能访问真实环境则标 `BLOCKED`，不能用 mock 冒充。禁止 commit、push 和外部工单流转。

## 4. 完整验证、独立 Diff Review 与记录

先执行 `sstack-sunqb-verify` 形成针对性单测、完整 `bash scripts/verify.sh` 和真实环境证据包。此时尚无独立 Review 结论，状态保持 `DIFF_REVIEW`，不得提前写 `FIXED_PENDING_REVIEW`。

证据齐全后调用 `sstack-sunqb-review`，由新的只读 Diff Reviewer 审查。Reviewer 不得修改文件或签发自己的实现。

- `PASS`：主协调器更新台账为 `FIXED_PENDING_REVIEW`，正常静默；随后执行 `sstack-sunqb-lesson`。若 Record 阶段改动了代码或预防措施，必须重新形成验证证据并再次独立 Review。
- `REJECT`：主协调器先比较本次**全部实际改动文件**（含越界文件）与 post-fixer 清单。只有哈希、存在性和 pre-image 都完整一致，才按事务恢复所有 pre-image，包括越界修改，并仅删除本次新建且仍与清单一致的文件。若用户或其他任务在 Reviewer 期间改成另一版本，立即停止自动撤销、保留当前现场、记录冲突并转 `NEEDS_USER_CONFIRM`，不得覆盖或删除该并发修改。禁止 `git reset --hard`、`git clean` 或反向应用包含用户旧改动的整份 diff。共享模块按原版本重新 install，恢复干净构件并回归下游；转 `NEEDS_USER_CONFIRM` 附驳回理由。

最后先给 2～3 条白话结论，再列文件和证据。真实验证未完成、Reviewer 非独立或闸门被跳过时，不得声称已修复。
