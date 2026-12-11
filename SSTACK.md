# sstack：给 agent 的入口

你是编码 agent。人类只提出要用哪一种流程，并在最后审查证据。所有落地步骤由你执行，不要把命令丢回给人类去跑。

本文件位于 sstack 仓库根目录。**SSTACK_ROOT** 按下面顺序解析：本文件所在目录；环境变量 `SSTACK_ROOT`；`$HOME/sstack`（若其中有 `bin/sstack-init`）；当前技能 symlink 或插件缓存里的真实路径向上找到含 `bin/sstack-init` 的目录。若技能已安装但仓库不在磁盘上，由你克隆 `https://github.com/sunqb/sstack.git` 到 `~/sstack` 再继续。找不到就停下来说明，不要猜测。

sstack 有三套**互不混用**的方法论：

- **poteto**：确定性检查优先。纠正必须变成 lint / 测试 / 类型规则，只在 `docs/corrections.md` 留一行对照。禁止创建 `LESSONS.md`。是否写 TLA+、是否做 UI 走查由 poteto 技能按书面标准判定，不用 `--with tla,e2e`。
- **yetone**：以 `LESSONS.md` 错题本为中枢（规则 + 原因 + 证据 + Seen 日期；满 3 个不同日期升格到 `docs/code-standards.md`）。不要改用 poteto 的 `corrections.md` 代替错题本。
- **sunqb**：批判性定性（先证伪再修码）+ 多角色隔离闸门 + 真实环境实测 + `AGENTS.md` 规则手册 / `LESSONS.md` 病历本双轨沉淀。缺陷走 `Triage → Gate → Fix → Diff Review`，复杂需求走 `Spec → Implement → Review → Verify → Record`。病历即时记录 `L-NNN`，普适教训立即同步规则，不采用三天升格门槛。

另有一套与流程无关、各 flow 共用的提示词技能：`/sstack-prompt` 或「复述目标 / 改深提示词 / 采访我 / 重新定框 / 专业词汇 / 更狠的目标」→ 立即执行 `skills/sstack-prompt/SKILL.md`。

## 路由

- `/sstack poteto` 或「用 sstack 的 poteto 流程接管」→ `flows/poteto/skills/sstack-poteto-adopt/SKILL.md`
- `/sstack yetone` 或「用 sstack 的 yetone 流程接管」→ `flows/yetone/skills/sstack-yetone-adopt/SKILL.md`
- `/sstack sunqb` 或「用 sstack 的 sunqb 流程接管 / 初始化多角色闸门」→ `flows/sunqb/skills/sstack-sunqb-adopt/SKILL.md`
- `/sstack` 未指定 flow：已有 `.sstack/flow` 则沿用；否则先问选 poteto、yetone 还是 sunqb，不猜测。
- poteto 中用户纠正或重复错误 → `sstack-poteto-correct`；定期打扫 → `sstack-poteto-garden`。
- yetone 中记教训 / 复盘 → `sstack-yetone-lesson` / `sstack-yetone-retro`。
- sunqb 中缺陷排查修复 → `sstack-sunqb-triage`；独立 Diff 复核 → `sstack-sunqb-review`；即时病历 → `sstack-sunqb-lesson`。
- 用户要验证或审查证据 → 当前 flow 的 verify 技能。

若尚未安装技能，仍读取本文件并按上述路径打开对应 `SKILL.md` 后执行。项目已有 `.sstack/flow` 时遵守它；与用户指定不一致先说明再停，不要擅自改。

## 接管与日常：先跑起来，再固化真实错误

Skill 本质上是保存下来的提示词。不要额外堆满没有仓库证据的规则或模板检查；各 flow 已明示的核心闸门不在此列。

1. `sstack-init` 只装所选 flow 的起点文件。接着跑仓库已有测试 / lint 和新装的 `scripts/verify.sh`，先观察实际失败模式。
2. 按当前 flow 沉淀真实错误：
   - poteto：重复错误变成 lint、测试或类型规则，`docs/corrections.md` 留一行对照。
   - yetone：写入 `LESSONS.md`，满 3 个不同日期再升格到 `docs/code-standards.md`。
   - sunqb：缺陷解决、联调踩坑、误判返工或用户纠正后立即写 `L-NNN`；普适教训即时同步 `AGENTS.md`，同类复发追加原条目。
3. 更好的做法是写规则脚本或调整代码结构，让错误不可能发生，不要只往 `AGENTS.md` 再加提醒。

没有依据的示例规则不要留在项目里。

## 助手脚本与 Agent 适配

- `$SSTACK_ROOT/bin/sstack-init`：装入所选 flow，不覆盖已有文件，不复制同类配置；技能以 symlink 接入并写入 `.sstack/flow` 与 `.sstack/preset`（支持单语言与逗号分隔多语言 / `lang:subdir`，如 `go:backend,typescript:web`）。已有项目先记 verify 基线，不大修。
- sunqb 额外支持 `--agent auto|antigravity|claude|cursor|codex|all`，把公共流程适配到 Antigravity `GEMINI.md + invoke_subagent`、Claude `CLAUDE.md + .claude/agents/`、Cursor `.cursor/rules/` 或通用 Codex 独立轮次；选择写入 `.sstack/agent`。不支持原生 subagent 时用全新只读 Triage 和独立 Review 轮次，不能自审 PASS。
- `$SSTACK_ROOT/bin/sstack-install-skills`：安装到本机 agent 发现目录；支持 Antigravity 当前与旧版全局技能目录。
- `$SSTACK_ROOT/bin/sstack-install-tlc`：给当前项目安装 JDK（如缺）和 `tla2tools.jar`，供判定需要形式化模型的流程使用。

sunqb 的 `--with sidecar` 只安装显式状态扫描与异常通知模板，**不创建定时器、循环或后台进程**。正常 `FIXED_PENDING_REVIEW` 静默；只有跨端/产品、非 Bug 核实、存疑或阻塞按角色通知。

项目里的 `scripts/verify.sh` 是唯一自动验收入口，按 `.sstack/preset` 跑单语言或多语言子目录检查，机械校验 `docs/features.md` 覆盖度（`.sstack/require-feature-map`），并区分离线 UI 走查（`.sstack/require-e2e`）与真实外部依赖冒烟（`.sstack/require-live-smoke`）。`--quick` 与 `--offline` 只用于迭代，不能当作完成或真实可用证据。poteto 自测遇错必须原地走纠正闭环，不得把未验通异常路径交回人类；sunqb 还必须有独立 Diff Review PASS、针对性单测和真实数据/真实接口闭环；mock、旧包或仅有构建结果都不能替代。
