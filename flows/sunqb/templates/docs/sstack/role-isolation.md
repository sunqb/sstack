# 角色隔离与等价落地

角色隔离的目标是**独立上下文和权限边界**，不是必须运行某个品牌的 Agent。主协调器负责准入、分组、状态与病历落盘；三个执行角色不得互相代写结论。

## 原生 subagent

- **Antigravity**：主协调器分别用 `invoke_subagent` 创建 Triager、Fixer、Diff Reviewer。Triager 和 Reviewer 的指令明确只读；Reviewer 必须使用新的 subagent，不能复用 Triager 或 Fixer 的结论代替审查。
- **Claude Code**：通过项目 `.claude/agents/` 的 `triager`、`fixer`、`diff-reviewer` 分派。Triager 和 Reviewer 的工具白名单只有 Read/Grep/Glob 等只读能力，**不开放 Bash、Write 或 Edit**；只有 Fixer 可写批准文件。数据库、SSH、页面和 diff 由主协调器以只读结果或临时只读证据文件提供，不能用 shell 写权限冒充只读隔离。
- **其他支持 subagent 的工具**：使用等价的新上下文和只读权限，不让实现者给自己签发 PASS。

## 不支持原生 subagent 时

按独立轮次执行，不能把同一轮自我检查改名为 Reviewer：

1. **只读 Triage 轮次**：只允许读代码、契约、实时数据和日志，输出结构化定性，不运行编译测试。
2. **主协调器 Gate 轮次**：检查硬准入、合并根因与文件交集，确定串并行和批准文件清单。
3. **Implement 轮次**：只修改批准文件并保留修改前快照，产生单测与真实环境证据。
4. **全新上下文的只读 Diff Review 轮次**：只提供最新 diff、原始 `reproPath`、根因和证据，不提供实现者的自评结论；独立输出 PASS/REJECT。
5. **主协调器 Record 轮次**：根据独立结论更新台账、病历、规则和通知。

如果工具连独立会话也不支持，必须明确标记“角色隔离降级”，由用户或另一独立审查者完成 Diff Review；不得自行宣称闸门已通过。
