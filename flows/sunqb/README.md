# sunqb flow

sunqb 面向中大型、多模块工程的日常迭代与缺陷治理：**先证伪再修码，多角色隔离闸门，真实环境实测，规则手册与病历本双轨沉淀。**

它与另外两套 flow 隔离：

- 不像 poteto 那样只以确定性检查为中枢；sunqb 使用 `LESSONS.md`，但不要求教训先重复三天。
- 不像 yetone 那样以定期复盘为主要沉淀节奏；sunqb 在缺陷解决、联调踩坑、误判返工或用户纠正后即时记录。
- 定时巡检不是流程前提。手动触发、对话触发和现有 CI 都是一等形态，定时器只是可选 sidecar 的外部触发器。

## 两条闭环

### 缺陷：Triage → Gate → Fix → Diff Review

1. **Triager 只读定性**：不改代码、不编译测试、不写台账或病历。结合契约、规格、最新复现与真实环境只读证据，优先证伪“这一定是代码 Bug”。允许只读查询测试库、只读查看测试服日志和无头浏览器核查，禁止写测试环境。
2. **主协调器准入**：只有 `owner` 属于本端且 `fixClosesLatestRepro=true` 才能修。跨端、产品口径、`NOT_A_BUG`、存疑、阻塞或不能闭环最新复现，一律转人工确认。
3. **Fixer 最小修复**：只改分配文件，不顺手处理 `sideFindings`。单测与真实数据/真实接口端到端验证缺一不可；mock 不能代替真实闭环。
4. **独立 Diff Reviewer**：以新的只读上下文复核 diff、`reproPath` 和证据。`PASS` 后才记 `FIXED_PENDING_REVIEW`；`REJECT` 时由主协调器只撤销本次修复改动并转 `NEEDS_USER_CONFIRM`。

详细字段、并行边界和撤销约束见 [defect-gate playbook](playbooks/defect-gate.md)。

### 需求：Spec → Implement → Review → Verify → Record

复杂或跨模块需求先对齐边界、接口契约、新老数据兼容与回滚口径，再实现。独立 Diff 复核和真实环境验证通过后，更新病历、必要规则与规格文档。不要顺手重排无关存量代码。

## 角色与单写者

| 角色 | 能做什么 | 不能做什么 |
| --- | --- | --- |
| Triager | 只读代码、文档、实时数据、日志与页面 | 改码、编译测试、写台账/LESSONS |
| 主协调器 | 准入、分组、串并行调度、状态落盘、通知、病历沉淀、撤销本次改动 | 绕过闸门、擅自提交或流转外部工单 |
| Fixer | 在批准文件内修复并做双层验证 | 越界、处理旁支问题、写台账/LESSONS、提交推送 |
| Diff Reviewer | 只读审查 diff、复现路径和验证证据 | 改码、撤销、写台账/LESSONS |

只读排查最多并行 4 个。修复只在不同独立业务模块、无共享底层改动且文件零重叠时最多并行 2 个；否则串行。共享模块变更后必须重新安装本地依赖并回归下游。

## 双文档与交付

- `AGENTS.md`：长期架构边界、约束与已知坑，只保留提炼后的规则。
- `LESSONS.md`：新条目在顶部使用 `L-NNN`，记录现象 → 根因 → 排查 → 解决 → 预防；同类复发追加到原条目，不重复编号。
- 普适教训立即同步到 `AGENTS.md` 并双向链接；病历保留证据，手册保留规则。规则失效时回链病历重审，不留下过期硬约束。
- 正常 `FIXED_PENDING_REVIEW` 静默；只有跨端/产品、非 Bug 核实、归属存疑或阻塞才按角色通知。未经确认不在群里直接 `@ 测试`。
- 汇报先用 2～3 条白话说明核心改动与新老数据处理，再列文件和证据。禁止自动 commit、push 或流转外部工单。

## 本 flow 会装入项目的文件

| 文件 | 作用 |
| --- | --- |
| `AGENTS.md` | 规则手册与两条闭环的硬闸门 |
| `LESSONS.md` | 即时病历本，顶部递增编号 |
| `docs/reporting.md` | 分级静默通知与汇报格式 |
| `docs/specs/` | 复杂变更规格入口与模板 |
| `docs/sstack/task-ledger.md` | 仅主协调器可写的状态台账 |
| `docs/sstack/role-isolation.md` | 原生 subagent 与无 subagent 的等价隔离方式 |
| `docs/sstack/playbooks/` | 接入、缺陷、需求、复核、沉淀与可选 sidecar 流程 |
| `scripts/verify.sh` | 共享验收入口；真实环境证据由 sunqb verify 另外核对 |

## Agent 原生适配

| `--agent` | 项目内适配 |
| --- | --- |
| `antigravity` | `GEMINI.md`；技能明确要求用 `invoke_subagent` 隔离 Triager / Fixer / Diff Reviewer；技能放 `.agents/skills/` |
| `claude` | `CLAUDE.md` 与 `.claude/agents/{triager,fixer,diff-reviewer}.md`；Triager/Reviewer 不开放 Bash、Write、Edit，只有 Fixer 可写批准文件 |
| `cursor` | `.cursor/rules/` 下拆分定性红线、双文档和交付汇报规则 |
| `codex` | 通用 `AGENTS.md`、`.agents/skills/` 和分阶段只读检查表 |
| `all` | 合并以上全部项目适配 |
| `auto` | 先沿用 `.sstack/agent`，再检测现有 `.claude/`、`.cursor/`、`GEMINI.md` / `.antigravity/`；无信号使用通用 Codex 形态，多信号使用 `all` |

不支持原生 subagent 的工具不能省略闸门：用全新上下文的只读排查、独立实现轮次和另一全新上下文的 Diff Review 轮次等价落实，且主协调器始终是唯一台账/病历写者。

## 可选 sidecar

`--with sidecar` 只安装显式调用的状态扫描与异常通知模板，不安装循环、cron 或后台进程。正常待审状态保持静默。通知需要项目自行配置 Webhook，并由主协调器明确触发。
