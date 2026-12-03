---
name: sstack-sunqb-adopt
description: 用 sstack 的 sunqb 流程接管当前项目：批判性定性、多角色隔离闸门、真实环境验证、AGENTS.md 与 LESSONS.md 双轨沉淀。Use for /sstack sunqb、/sstack-sunqb-adopt，或为 Antigravity、Claude Code、Cursor、Codex 初始化这套流程。
---

# sstack-sunqb-adopt

在当前项目根落地 sunqb flow。你亲自探测、初始化、改写项目真实命令并运行验证，人类只审查证据。不得混装其他 flow。

## 步骤

1. 解析 `SSTACK_ROOT`。若 `.sstack/flow` 已存在且不是 `sunqb`，停下说明；已接入 sunqb 时不要重复 init，除非用户明确要求重新接管。
2. 阅读现有 `AGENTS.md`、`CLAUDE.md`、`GEMINI.md`、`.cursor/rules/`、构建文件和测试，探测技术栈与目标 Agent。多语言信号并存时明确选择 preset，不猜测。
3. Agent 选择：
   - 用户指定时使用 `antigravity | claude | cursor | codex | all`。
   - 未指定使用 `auto`：优先沿用 `.sstack/agent`，再检测现有工具配置；无信号使用通用 `codex`，多信号合并为 `all`。
   - Antigravity 的全局技能目录当前为 `~/.gemini/config/skills/`，旧版为 `~/.gemini/antigravity/skills/`；项目技能统一在 `.agents/skills/`。参考 <https://antigravity.google/docs/skills>。
4. 缺验证工具时先尝试安装或如实记录，不因此跳过角色闸门。
5. 执行：
   `$SSTACK_ROOT/bin/sstack-init . --flow sunqb --preset <detected> --agent <selected>`
   不加 `--force`。只有用户明确需要显式状态扫描/异常通知模板时才加 `--with sidecar`；不要安装定时器或后台循环。
6. 检查 init 的 `skip:`。已有文件不会被覆盖；将必要规则合并到已有文件，不删除项目原有约束。按真实代码库补全：
   - `AGENTS.md`：真实构建、测试、verify 命令和模块边界；保留全部硬闸门、单写者、设计红线、真实环境要求。
   - `LESSONS.md`：只从本次可核实事件、git 历史或已有证据记录真实病历；没有证据保持空列表，不复制示例。
   - `docs/reporting.md`：仅在实际已有通知配置时补充角色路由，不虚构 Webhook 或联系人。
   - `docs/specs/`：保留实际复杂变更规格；没有变更时不编规格。
7. 核对原生适配：
   - Antigravity：`GEMINI.md` 与技能均要求通过 `invoke_subagent` 分别启动 Triager、Fixer、Diff Reviewer，Reviewer 必须是新实例。
   - Claude Code：`CLAUDE.md` 引用规则、病历和汇报规范；`.claude/agents/` 三个角色的工具权限与职责一致，Triager/Reviewer 不得开放 Bash、Write 或 Edit。
   - Cursor：`.cursor/rules/` 三类规则齐全；无原生隔离时按 `docs/sstack/role-isolation.md` 使用独立轮次。
   - Codex/通用 Agent：标准文档和技能可用；无独立上下文能力时明确降级，由用户或另一独立审查者完成 Diff Review。
8. 运行完整 `bash scripts/verify.sh`，较久时后台运行并写 `logs/verify.log`。新项目修到全绿或报告阻塞；已有项目将首次结果标为基线，不借接管大修。
9. 报告 preset、agent、生成的原生配置、真实病历数量、sidecar 是否安装、完整 verify 的 passed/skipped/failed，以及尚未具备的真实环境条件。不要把 init 成功当作流程验证通过。
