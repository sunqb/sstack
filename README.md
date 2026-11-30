# sstack

sstack 是一套**给编码 agent 用的工作流技能包**。人类只说用哪一种流程，并在最后审查证据；探测技术栈、写入文档、跑验证、把纠正变成检查，都由 AI 执行。

它把两种已经公开、但互相不同的方法论做成**互不混用**的 flow：

| | `poteto` | `yetone` |
| --- | --- | --- |
| 来源 | poteto（土豆姐，pstack 作者）公开的「少写文档、多写检查」 | yetone（[@yetone](https://github.com/yetone)）公开的 Magpie 维护方式与仓库文件 |
| 中枢 | 确定性检查（类型、lint、测试、verify） | `LESSONS.md` 错题本，以及从中升格的硬规则 |
| 教训怎么落 | 每次纠正先变成一条会失败的检查；`docs/corrections.md` 只留对照表。**不建 `LESSONS.md`** | 定期复盘已合并工作，写成「规则 + 原因 + 证据 + Seen」；满 3 个不同日期升格到 `docs/code-standards.md` |
| Agent 文档 | 很短的 `AGENTS.md`，只保留判断原则和如何跑 verify | 极瘦的 `CLAUDE.md`（只 `@` 两份文件）+ 作为路由表的 `AGENTS.md` |
| 日常节奏 | 对照功能地图改、跑一条 `verify`、全绿再交付 | 可选的并行 loop 盯入口与反馈；人留下 UI/UX 与拍板；验证必须实际跑过 |
| 适合 | 想把 agent 的重复错误直接卡死在工具链里 | 想让 agent 长期维护仓库，并用错题本自我迭代 |

两种 flow 分目录存放（`flows/poteto/`、`flows/yetone/`），一次只接入一套。共享、且不携带哲学的部分（安装器、语言 preset、`verify` 入口、可选 TLA+ / e2e）在 `core/`。agent 的总入口是 [SSTACK.md](SSTACK.md)。

## 本地使用

装好以后，在 Cursor、Claude Code、pi、Codex、OpenCode 等支持技能的智能体里可以直接打 `/sstack`（或 `/sstack poteto` / `/sstack yetone`）。提示词相关则打 `/sstack-prompt`。也可以继续用一句话：「用 sstack 的 poteto 流程接管这个项目」。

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
sstack-install-skills                  # 默认安装给 Claude Code、Cursor、pi、Codex、OpenCode
```

macOS / Linux 用 bash 或 zsh。Windows 请在 WSL 或 Git Bash 里执行（安装器是 bash 脚本）。Git for Windows 若要正确检出 `skills/` 下的 flow 技能 symlink，请打开 `core.symlinks`；只用安装器时不依赖这些 symlink，因为它直接从 `flows/*/skills/` 取源。

`sstack-install-skills` 会把 `skills/` 下的顶层技能（`sstack`、`sstack-prompt` 等）和所选 flow 的技能 symlink 到各工具会自动扫描的目录；指向 `flows/` 的 symlink 会跳过，以免装两次。路径来自官方文档或 skills CLI 当前的全局目录，不是猜测：

- Claude Code：`~/.claude/skills/`
- Cursor：`~/.cursor/skills/`
- pi：`~/.pi/agent/skills/`（pi 也会读 `~/.agents/skills/`）
- Codex：`~/.agents/skills/`（当前推荐），并额外链到仍被识别的旧路径 `~/.codex/skills/`
- OpenCode：`~/.config/opencode/skills/`

可用 `--agent claude|cursor|pi|codex|opencode|all` 和 `--flow poteto|yetone|all` 缩小范围。再跑一次是安全的。

### 调用

打开任意项目，对已安装技能或插件的智能体说：

```
/sstack poteto
```

或：

```
用 sstack 的 poteto 流程接管这个项目
```

yetone 则把其中的 poteto 改成 yetone。只打 `/sstack`、且项目还没有 `.sstack/flow` 时，agent 会先问你选哪一套，不会擅自混装。

接管时不要预先堆满规则。先让现有检查和 `scripts/verify.sh` 跑起来，观察反复翻车的模式；同一个错误重复出现时，再按当前 flow 固化（poteto 走 corrections + lint/test，yetone 走 `LESSONS.md`）。更好的做法是写规则脚本或调整代码结构，让这类错误根本不可能发生。Skill 本质上是保存下来的提示词，不是一上来就要写满的模板。

agent 会自己探测技术栈、调用安装器、按代码库写出真实的 `AGENTS.md` 等文档、跑 `verify`，并把证据交给你。之后你只要继续对话：纠正它时，它应按当前 flow 自动把纠正写成检查或错题本条目，并在声称完成前自己跑验证。

### `/sstack-prompt`

装好后也可以打 `/sstack-prompt`。这是和 poteto / yetone 都无关的提示词技能，用来把一句话变成更好的指令，不改项目用哪一套流程。四种手段：

1. **动手前复述**：先用大白话复述目标、要解决的问题和流程，等你确认再执行。
2. **改深提示词**：先列出这个领域的专家会做而你没问的事、该看的一手材料、方法和工具、能客观证明结果对的证据，再把提示词改写成去要这些东西。变深，不摊大。
3. **采访并教专业词汇**：一次只问一个问题，问清你怎么做决定、从哪拿信息、怎么检查结果、何时该问你；顺带教这个领域更准确的词。问清之前不要开始自动化。
4. **敢提狂想级目标**：碰到「最小改动」「先打个补丁」时，提醒这样可能让 agent 写出凑合的代码，并给出更狠的目标写法。不会擅自把任务扩成那些狂想，除非你同意。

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

- `bin/sstack-install-skills`：把顶层技能（含 `sstack`、`sstack-prompt`）和 flow 技能装进本机 agent 的发现目录（含 OpenCode）。插件或 `npx skills add` 已能发现技能时不必再跑。
- `bin/sstack-init`：把某一套 flow 的模板装进目标项目，不覆盖已有文件，也不复制与已有配置同类的文件（例如已有 `eslint.config.js` 时不会再放 `eslint.config.mjs`）。技能以 symlink 接入，并带上 `/sstack-prompt`。必须显式指定 `--flow poteto|yetone`。`--preset` 可省略并由自动检测决定（`package.json` → typescript；`pyproject.toml` / `requirements.txt` 等 → python；`pom.xml` / `build.gradle(.kts)` → java；`go.mod` → go；否则 shell；多种信号同时出现则报错），选定结果写入 `.sstack/preset`。`--with tla,e2e` 仍可用于手工或 yetone 侧拷贝示例；**poteto adopt 必须忽略它**，改由技能判定是否写 TLA+ 或 UI 走查。已有项目先记 verify 基线，不要借机大修。
- `bin/sstack-install-tlc`：给项目安装 JDK（如缺）和 TLC（`tla2tools.jar` + `tools/tlc`）。poteto 在判定需要形式化模型时调用。
- 项目里的 `scripts/verify.sh`：唯一验收入口。按 `.sstack/preset` 只跑相关语言检查。默认情况下工具缺失则跳过；已启用的步骤失败则整体失败。若存在 `.sstack/require-tlc` 或 `.sstack/require-e2e`，对应步骤改为必跑，缺工具即失败。TLA+ 支持一个模型多份 cfg 和 `*.tlc-flags`，并用临时 `-metadir`。UI 走查可通过 `scripts/verify.d` 钩子满足（不必分叉 verify.sh），走查前必须先构建或确认产物新于源码。钩子退出码 78 表示跳过，必跑模式下算失败。`--quick` 跳过走查，只用于迭代；完整运行较久时请在后台跑、日志落盘。

## 仓库结构

```
SSTACK.md                      # agent 总入口（先读这个）
plugin.json                    # Agent Plugins 清单（Cursor 等可加载）
skills.sh.json                  # 供 npx skills add 发现 flows/*/skills（不依赖 symlink）
.cursor-plugin/plugin.json     # Cursor 插件清单
.claude-plugin/                # Claude Code 市场与插件清单
skills/sstack/                 # /sstack 路由技能
skills/sstack-prompt/          # /sstack-prompt 提示词技能（两套 flow 共用）
skills/sstack-*                # 指向 flows/*/skills/* 的 symlink，供插件和 npx skills add 发现
bin/sstack-install-skills
bin/sstack-init
core/                          # verify、preset、addon（与方法论无关）
flows/poteto/skills/           # sstack-poteto-adopt/correct/verify/garden（源码）
flows/yetone/skills/           # sstack-yetone-adopt/lesson/retro/verify（源码）
```

每个 flow 目录里的 `README.md` 写哲学和来源。yetone flow 的来源列表（Magpie 仓库文件、X 原帖、二手转写及其不确定点）见 [flows/yetone/README.md](flows/yetone/README.md)。

## 许可

MIT，见 [LICENSE](LICENSE)。
