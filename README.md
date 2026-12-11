# sstack

sstack 是一套**给编码 agent 用的工作流技能包**。人类只说用哪一种流程，并在最后审查证据；探测技术栈、写入文档、跑验证、沉淀纠正，都由 AI 执行。

它把三套不同方法论做成**互不混用**的 flow：

| | `poteto` | `yetone` | `sunqb` |
| --- | --- | --- | --- |
| 中枢 | 确定性检查（类型、lint、测试、verify） | `LESSONS.md` 错题本与升格硬规则 | 批判性定性、多角色隔离闸门与真实环境实测 |
| 教训怎么落 | 纠正先变成会失败的检查；`docs/corrections.md` 只留对照，**不建 LESSONS** | 定期复盘「规则 + 原因 + 证据 + Seen」，满 3 个不同日期升格 | 缺陷/联调/误判/纠正后即时写 `L-NNN`；普适教训立即同步 `AGENTS.md`，同类复发追加原条目 |
| 日常节奏 | 对照功能地图改，一条 verify 全绿交付 | 可选并行 loop，错题本长期迭代 | 缺陷 `Triage → Gate → Fix → Diff Review`；需求 `Spec → Implement → Review → Verify → Record` |
| 角色与验证 | 技能按标准判定 TLA+ / UI 走查 | 强调实际跑过什么 | Triager 只读、Fixer 最小修复、独立 Reviewer 只读复核；单测与真实接口闭环缺一不可 |
| 适合 | 把 agent 重复错误卡死在工具链 | 用错题本长期维护仓库 | 中大型多模块工程的日常迭代与缺陷治理 |

三种 flow 分目录存放，一次只接入一套。共享的安装器、语言 preset、`verify` 入口、可选 TLA+ / e2e 在 `core/`。agent 总入口是 [SSTACK.md](SSTACK.md)。

## 本地使用

装好以后，在 Antigravity、Cursor、Claude Code、pi、Codex、OpenCode 等支持技能的智能体里可以直接打 `/sstack`（或 `/sstack poteto` / `/sstack yetone` / `/sstack sunqb`）。提示词相关则打 `/sstack-prompt`。也可以继续用一句话：「用 sstack 的 sunqb 流程接管这个项目」。

下面几条安装路径选一条即可。推荐先用跨智能体的 `npx skills add`，或克隆后跑安装器。

### 跨智能体：技能 CLI（推荐）

[skills CLI](https://github.com/vercel-labs/skills) 会发现 `skills/` 下的入口技能 `sstack` 和提示词技能 `sstack-prompt`，并通过根目录 `skills.sh.json` 发现 `flows/*/skills` 里的 flow 技能（不依赖 symlink），再装到本机已安装的智能体里：

```sh
npx skills add sunqb/sstack -g
```

`-g` 表示用户级安装，所有项目都能用。可以再加 `-a cursor -a claude-code -a pi -a codex -a opencode` 来限定目标。安装时选全部 sstack 技能（至少要有入口技能 `sstack`；要用提示词手段再带上 `sstack-prompt`）。

装好后打 `/sstack` 或 `/sstack-prompt`。若本机还没有完整的 sstack 仓库，agent 会在需要 `sstack-init` 等脚本时自行克隆到 `~/sstack`。

### Cursor 插件

sstack 还不在 Cursor 官方市场里，不要用 `/add-plugin sstack` 这种市场短名。用仓库地址安装：

```
/add-plugin https://github.com/sunqb/sstack
```

也可以在 Customize 的插件搜索框里粘贴同一个 GitHub URL。这是官方文档与 Cursor CLI 变更说明里的「从 git URL 安装」路径。

本地开发或离线安装：把仓库**复制**到 `~/.cursor/plugins/local/sstack`（不要用指向该目录之外的 symlink——官方会跳过），然后 Developer: Reload Window。

装好后在 Cursor 里打 `/sstack` 或 `/sstack-prompt`。

### Claude Code 插件

```
/plugin marketplace add sunqb/sstack
/plugin install sstack@sunqb-sstack
```

或在 shell 里：

```sh
claude plugin marketplace add sunqb/sstack
claude plugin install sstack@sunqb-sstack
```

Claude Code 会给插件技能加插件名前缀，所以斜杠命令是 **`/sstack:sstack`**，不是 `/sstack`。指定流程时用 `/sstack:sstack poteto` 或 `/sstack:sstack yetone`。提示词技能是 **`/sstack:sstack-prompt`**。若你希望命令就是 `/sstack` 和 `/sstack-prompt`，改用上面的 `npx skills add` 或下面的 `sstack-install-skills`，把技能装到 `~/.claude/skills/`。

### 克隆 + 技能安装器

```sh
git clone https://github.com/sunqb/sstack.git ~/sstack
export PATH="$HOME/sstack/bin:$PATH"   # 可写入 ~/.bashrc 或 ~/.zshrc
sstack-install-skills                  # 默认安装给 Antigravity、Claude Code、Cursor、pi、Codex、OpenCode
```

macOS / Linux 用 bash 或 zsh。Windows 请在 WSL 或 Git Bash 里执行（安装器是 bash 脚本）。Git for Windows 若要正确检出 `skills/` 下的 flow 技能 symlink，请打开 `core.symlinks`；只用安装器时不依赖这些 symlink，因为它直接从 `flows/*/skills/` 取源。

`sstack-install-skills` 会把 `skills/` 下的顶层技能（`sstack`、`sstack-prompt` 等）和所选 flow 的技能 symlink 到各工具会自动扫描的目录；指向 `flows/` 的 symlink 会跳过，以免装两次。路径来自官方文档或 skills CLI 当前的全局目录，不是猜测：

- Antigravity：`~/.gemini/config/skills/`（当前）与 `~/.gemini/antigravity/skills/`（旧版 IDE）
- Claude Code：`~/.claude/skills/`
- Cursor：`~/.cursor/skills/`
- pi：`~/.pi/agent/skills/`（pi 也会读 `~/.agents/skills/`）
- Codex：`~/.agents/skills/`（当前推荐），并额外链到仍被识别的旧路径 `~/.codex/skills/`
- OpenCode：`~/.config/opencode/skills/`

可用 `--agent antigravity|claude|cursor|pi|codex|opencode|all` 和 `--flow poteto|yetone|sunqb|all` 缩小范围。再跑一次是安全的。

### 调用

打开任意项目，对已安装技能或插件的智能体说：

```
/sstack poteto
```

或：

```
用 sstack 的 poteto 流程接管这个项目
```

poteto、yetone 或 sunqb 则替换命令中的 flow 名称。只打 `/sstack`、且项目还没有 `.sstack/flow` 时，agent 会先问你选哪一套，不会擅自混装。

接管时不要额外堆满无仓库依据的规则。先让现有检查和 `scripts/verify.sh` 跑起来，再按当前 flow 沉淀真实错误（poteto 走 corrections + lint/test，yetone 走定期错题升格，sunqb 走即时病历与普适规则双向链接）。更好的做法是写规则脚本或调整代码结构，让这类错误不可能发生。

agent 会自己探测技术栈、调用安装器、按代码库写出真实文档、跑 `verify` 并交付证据。之后继续对话即可：纠正它时，它按当前 flow 自动沉淀，并在声称完成前自己验证。

### sunqb 的 Agent 原生适配

```sh
# 自动检测；选择写入 .sstack/agent，重复运行保持稳定
sstack-init /path/to/project --flow sunqb --agent auto

# 或显式生成某一工具/全部工具的项目配置
sstack-init /path/to/project --flow sunqb --agent antigravity
sstack-init /path/to/project --flow sunqb --agent claude
sstack-init /path/to/project --flow sunqb --agent cursor
sstack-init /path/to/project --flow sunqb --agent codex
sstack-init /path/to/project --flow sunqb --agent all
```

- **Antigravity**：`AGENTS.md`、`GEMINI.md`、`LESSONS.md` 与 `.agents/skills/`；技能明确要求用 `invoke_subagent` 隔离 Triager、Fixer、Diff Reviewer。
- **Claude Code**：`CLAUDE.md` 引用规则/病历/汇报规范，`.claude/agents/` 用工具白名单隔离无 Bash/Write/Edit 的只读 Triager 与 Diff Reviewer，以及可写批准文件的 Fixer。
- **Cursor**：`.cursor/rules/` 拆分批判性定性与红线、双文档沉淀、交付汇报。
- **Codex / 通用 Agent**：标准文档、技能和 playbooks；不支持原生 subagent 时用独立只读 Triage 与全新 Review 轮次，无法隔离则交用户复核。
- **可选 sidecar**：追加 `--with sidecar` 才安装显式扫描/异常通知模板，不创建定时器，正常待审保持静默。

详细见 [flows/sunqb/README.md](flows/sunqb/README.md)。

### `/sstack-prompt`

装好后也可以打 `/sstack-prompt`。这是与 poteto / yetone / sunqb 都无关的提示词技能，用来把一句话变成更好的指令，不改项目用哪一套流程。五种手段：

1. **动手前复述**：先用大白话复述目标、要解决的问题和流程，等你确认再执行。
2. **改深提示词**：先列出这个领域的专家会做而你没问的事、该看的一手材料、方法和工具、能客观证明结果对的证据，再把提示词改写成去要这些东西，并要求对可用实验决定的技术选项先做小原型实测推荐。变深，不摊大。
3. **采访并教专业词汇**：一次只问一个问题，问清你怎么做决定、从哪拿信息、怎么检查结果、何时该问你；顺带教这个领域更准确的词。问清之前不要开始自动化。
4. **重新定框与专业命名**：当说不清自己在建什么时，直接从现有代码与原话出发，辨析可能的问题类型、列出 8–12 个影响实现的专业术语（附可核实的一手实例）、从 2–3 个相邻领域借词并说明类比边界，再用新词重写需求描述。
5. **敢提狂想级目标**：碰到「最小改动」「先打个补丁」时，提醒这样可能让 agent 写出凑合的代码，并给出更狠的目标写法。不会擅自把任务扩成那些狂想，除非你同意。

只打 `/sstack-prompt` 时，agent 会按当前对话判断，或先问你用哪一种。Claude Code 以插件安装时，命令是 **`/sstack:sstack-prompt`**。

若某个 agent 还没装上技能，把这句备用提示连路径一起发给它：

```
读 ~/sstack/SSTACK.md，按 poteto 流程接管当前项目
```

（yetone 则把其中的 poteto 改成 yetone。）

## 各 preset 会提供什么

- **typescript**（Node / 前端）：严格的 `tsconfig.strict.json`、ESLint flat 配置（import 边界、禁止高风险 API、自定义规则示例）、`package.scripts.example.json`（合并进你的 `package.json`，不会丢一个假的依赖清单进仓库）。
- **python**（后端 / 脚本）：`pyproject.sstack.toml`，含 ruff、mypy / pyright、pytest。空项目可改名为 `pyproject.toml`；已有项目请合并对应的 `[tool.*]` 表。
- **java**（Maven / Gradle）：`checkstyle.xml`、Spotless 片段，以及 ArchUnit 分层边界测试示例。请把插件合并进已有 `pom.xml` 或 `build.gradle(.kts)`，不要覆盖构建文件。verify 优先使用 `./mvnw` 或 `./gradlew`，跑编译与测试；若已配置 Spotless / Checkstyle 再跑对应检查。
- **go**：`.golangci.yml`（含 depguard 依赖边界与 forbidigo 禁止 API 的示例）。verify 跑 `gofmt -l`（有输出即失败）、`go vet ./...`、`go test ./...`；已安装 `golangci-lint` 时再跑它。
- **shell**（其他语言或纯脚本）：`Makefile.sstack.example`，以及 `scripts/verify.d/` 扩展点，把任意检查挂到同一条 verify 上。

## 助手脚本

人类日常不需要调用这些命令。它们是给 agent 用的：

- `bin/sstack-install-skills`：把顶层技能（含 `sstack`、`sstack-prompt`）和 flow 技能装进本机 agent 的发现目录（含 Antigravity 与 OpenCode）。插件或 `npx skills add` 已能发现技能时不必再跑。
- `bin/sstack-init`：把某一套 flow 的模板装进目标项目，不覆盖已有文件，也不复制同类配置。技能以 symlink 接入，并带上 `/sstack-prompt`。必须显式指定 `--flow poteto|yetone|sunqb`。`--preset` 支持单语言、逗号分隔多语言或 `lang:subdir`（如 `go:backend,typescript:web`），省略时优先沿用 `.sstack/preset`，否则先探测根目录、再扫描一层子目录自动组合。sunqb 支持 `--agent auto|antigravity|claude|cursor|codex|all` 并记录 `.sstack/agent`；`--with sidecar` 只安装显式扫描/通知模板，不装定时器。`--with tla,e2e` 可用于手工或 yetone 示例；poteto adopt 必须忽略它，由技能判定。已有项目先记 verify 基线，不大修。
- `bin/sstack-install-tlc`：给项目安装 JDK（如缺）和 TLC（`tla2tools.jar` + `tools/tlc`）。poteto 在判定需要形式化模型时调用。
- 项目里的 `scripts/verify.sh`：唯一自动验收入口。按 `.sstack/preset` 跑单语言或多语言子目录检查，机械校验 `docs/features.md` 覆盖度（`.sstack/require-feature-map`），并区分离线 UI 走查（`.sstack/require-e2e`）与真实外部依赖冒烟（`.sstack/require-live-smoke`）。默认情况下工具缺失则跳过；已启用的步骤失败则整体失败。TLA+ 支持一个模型多份 cfg 和 `*.tlc-flags`（含 CRLF），并用临时 `-metadir`。UI 走查可通过 `scripts/verify.d` 钩子满足（有钩子且无 `playwright.config.*` 时不误调 Python 版 `playwright`），走查前必须先构建或确认产物新于源码。钩子退出码 78 表示跳过，必跑模式下算失败。`--quick`（跳过走查与 live-smoke）与 `--offline`（只跳过 live-smoke）只用于迭代，不能当作完成或真实可用证据；完整运行较久时请在后台跑、日志落盘。sunqb 另外必须提供独立 Diff Review 与真实环境闭环证据。

## 仓库结构

```
SSTACK.md                      # agent 总入口（先读这个）
plugin.json                    # Agent Plugins 清单（Cursor 等可加载）
skills.sh.json                  # 供 npx skills add 发现 flows/*/skills（不依赖 symlink）
.cursor-plugin/plugin.json     # Cursor 插件清单
.claude-plugin/                # Claude Code 市场与插件清单
skills/sstack/                 # /sstack 路由技能
skills/sstack-prompt/          # /sstack-prompt 提示词技能（三套 flow 共用）
skills/sstack-*                # 指向 flows/*/skills/* 的 symlink，供插件和 npx skills add 发现
bin/sstack-install-skills
bin/sstack-init
core/                          # verify、preset、addon（与方法论无关）
flows/poteto/skills/           # sstack-poteto-adopt/correct/verify/garden（源码）
flows/yetone/skills/           # sstack-yetone-adopt/lesson/retro/verify（源码）
flows/sunqb/skills/            # sstack-sunqb-adopt/triage/review/lesson/verify（源码）
flows/sunqb/adapters/          # Antigravity / Claude / Cursor / Codex 项目适配
flows/sunqb/addons/sidecar/    # 可选显式扫描与异常通知，不含定时器
tests/sunqb-init.sh            # 临时目录初始化、幂等性与 verify 集成测试
tests/verify-and-poteto.sh     # feature-map、live-smoke、Playwright、多语言 preset 集成测试
```

每个 flow 目录里的 `README.md` 写哲学和来源。yetone flow 的来源列表（Magpie 仓库文件、X 原帖、二手转写及其不确定点）见 [flows/yetone/README.md](flows/yetone/README.md)。

## 测试

```sh
bash tests/sunqb-init.sh
bash tests/verify-and-poteto.sh
```

测试只在临时目录和临时 `HOME` 中运行，覆盖五种显式 Agent 适配、auto 检测、重复初始化、已有文件保护、sidecar 静默闸门、Antigravity 全局技能安装、多语言与 `lang:subdir` preset、`docs/features.md` 机械覆盖校验、`live-smoke` 与 `--offline` 分层、Python `playwright` 隔离，以及各目标完整 `verify.sh`；不会安装定时器或修改本机全局技能。

## 许可

MIT，见 [LICENSE](LICENSE)。
