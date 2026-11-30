# sstack：给 agent 的入口

你是编码 agent。人类只提出要用哪一种流程，并在最后审查证据。所有落地步骤由你执行，不要把命令丢回给人类去跑。

本文件位于 sstack 仓库根目录。**SSTACK_ROOT** 按下面顺序解析：本文件所在目录；环境变量 `SSTACK_ROOT`；`$HOME/sstack`（若其中有 `bin/sstack-init`）；当前技能 symlink 或插件缓存里的真实路径向上找到含 `bin/sstack-init` 的目录。若技能已安装但仓库不在磁盘上，由你克隆 `https://github.com/sunqb/sstack.git` 到 `$HOME/sstack` 再继续。找不到就停下来说明，不要猜测。

sstack 有两套**互不混用**的方法论：

- **poteto**：确定性检查优先。纠正必须变成 lint / 测试 / 类型规则，只在 `docs/corrections.md` 留一行对照。禁止创建 `LESSONS.md`。 是否写 TLA+、是否做 UI 走查，由 poteto 技能按书面标准判定，**不要**用 `--with tla,e2e`。
- **yetone**：以 `LESSONS.md` 错题本为中枢（规则 + 原因 + 证据 + Seen 日期；满 3 个不同日期升格到 `docs/code-standards.md`）。不要改用 poteto 的 `corrections.md` 代替错题本。

另外有一套与流程无关、两套 flow 共用的提示词技能：

- `/sstack-prompt` 或「复述目标 / 改深提示词 / 采访我 / 专业词汇 / 更狠的目标」→ 立即执行 `skills/sstack-prompt/SKILL.md`。只打 `/sstack-prompt` 时，按当前对话判断手段，或先问用哪一种。

人类的一句话或斜杠命令就是你的触发条件：

- `/sstack poteto` 或「用 sstack 的 poteto 流程接管这个项目」→ 立即执行 `flows/poteto/skills/sstack-poteto-adopt/SKILL.md`
- `/sstack yetone` 或「用 sstack 的 yetone 流程接管这个项目」→ 立即执行 `flows/yetone/skills/sstack-yetone-adopt/SKILL.md`
- `/sstack` 或「用 sstack 接管」且未指定 flow：项目已有 `.sstack/flow` 则沿用；否则先问选哪一套，不要猜测
- 已接入 poteto 的项目里，用户纠正你 → `sstack-poteto-correct`
- 已接入 yetone 的项目里，需要记教训或复盘 → `sstack-yetone-lesson` / `sstack-yetone-retro`
- 用户要验证或审查证据 → 对应 flow 的 verify 技能
- 用户要定期打扫 poteto 项目 → `sstack-poteto-garden`

若尚未安装技能，仍然读取本文件并按上述路径打开对应 `SKILL.md` 后执行，效果相同。

## 接管与日常：先跑起来，再固化重复错误

Skill 本质上是保存下来的提示词。用 sstack 接管一个项目，或在已接入的项目里日常使用时，不要一上来堆满规则、模板检查或还没在这个仓库见过的禁令。

1. 先从现状把检查跑起来。`sstack-init` 只装入所选 flow 的起点文件；接着跑仓库里已经在用的测试 / lint，以及新装上的 `scripts/verify.sh`。先观察 agent 反复翻车的模式，再决定要不要加规则。
2. 同一个错误重复出现时，再固化。这里不限于用户纠正：agent 自己反复踩到的错也要写成检查或错题本条目，不必等用户再说一次。
   - poteto：按 `sstack-poteto-correct` 写成 lint、测试或类型规则，并在 `docs/corrections.md` 留一行对照。
   - yetone：按 `sstack-yetone-lesson` 写入 `LESSONS.md`；满 3 个不同日期再升格到 `docs/code-standards.md`。
3. 更好的做法是写规则脚本，或调整代码结构，让这类错误根本不可能发生。不要只往 `AGENTS.md` 里再加一段提醒。

这不是叫你不要用 sstack，而是不要预先堆规则。没有从本仓库观察或证据里得来的示例规则，不要留在项目里。

助手脚本（由你来调用，不是给人类的日常手续）：

- `$SSTACK_ROOT/bin/sstack-init`：把所选 flow 的模板装进当前项目，不覆盖已有文件，也不复制与已有配置同类的文件（例如已有 `eslint.config.js` 时不会再放一份 `eslint.config.mjs`）。技能以 symlink 接入（含 `/sstack-prompt`），并写入 `.sstack/flow` 与 `.sstack/preset`。已有项目先记 verify 基线，不要借机大修。
- `$SSTACK_ROOT/bin/sstack-install-skills`：把技能安装到本机 agent 的发现目录，便于以后自动加载
- `$SSTACK_ROOT/bin/sstack-install-tlc`：给当前项目安装 JDK（如缺；系统包管理器失败时下载便携 Temurin 到 `~/.sstack/tools/jdk`）和 `tla2tools.jar`，供 poteto 在判定需要形式化模型时调用

不要混装两套 flow。项目里若已有 `.sstack/flow`，遵守它；与用户指定的不一致时先说明再停，不要擅自改。

项目里的 `scripts/verify.sh` 是唯一验收入口。它按 `.sstack/preset` 只跑相关语言检查；TLA+ 支持一个模型多份 cfg 和 `*.tlc-flags`，并用临时 `-metadir`。UI 走查可通过 Playwright 或 `scripts/verify.d` 钩子满足 `.sstack/require-e2e`；走查前必须先构建或确认产物新于源码。钩子用退出码 78 表示跳过，必跑模式下算失败。完整 verify 较久时在后台跑、日志落盘。`--quick` 只用于迭代，不能当作完成的证据。

