# 缺陷排查与修复闸门

## Triage

Triager 只读，不改码、不编译测试、不写台账/病历。用最新复现入参和真实证据先排除筛选条件不符、旧归因、旧包/缓存/脏数据、上游漏参和规格内行为。结构化返回 `owner`、`reproPath`、`fixClosesLatestRepro`、`rootCause`、`affectedModules`、`affectedFiles`、`mergeHint`、`sideFindings`。

只读排查最多并行 4 个；真实库、SSH 和浏览器只能读。

## Gate

只有本端 owner 且修复能闭环最新复现才进入改码。跨端、产品、非 Bug、存疑、阻塞或无法闭环最新复现，直接转 `NEEDS_USER_CONFIRM` / `BLOCKED`。

同根因、同接口或文件交集合并修复组。修复并行最多 2 组，且不同独立业务模块、无共享底层、文件零重叠；否则串行。共享模块修改后重新 install 并回归下游。

## Fix

主协调器记录 pre-fixer 工作树状态并建立事务目录；Fixer 每次写入前保存实际文件 pre-image（包括意外越界和新建文件），完成后列出全部实际改动并记录 post-fixer 清单。缺少任一实际改动文件的 pre-image 就禁止自动撤销。Fixer 只改批准文件，不顺手处理 sideFindings，不写台账/LESSONS，不用启发式特例或 JSON LIKE 兜底。单测和真实数据/真实接口端到端证据缺一不可。

## Diff Review

新的只读 Reviewer 对照原始复现、diff 和证据独立签发 PASS/REJECT，不能由 Fixer 自审。

- PASS：主协调器记 `FIXED_PENDING_REVIEW`，正常静默，更新病历和必要规则。
- REJECT：先比较全部实际改动文件（含越界）与 post-fixer 清单，完全一致且 pre-image 完整才恢复所有修改前快照或删除本次新文件；发现 Reviewer 期间的并发修改或缺 pre-image 则停止自动撤销、保留现场并转人工。禁止 broad reset/clean；共享模块按原版本重新 install 并回归下游。

任何角色都不能擅自 commit、push 或流转工单。
