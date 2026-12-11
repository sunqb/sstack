---
name: sstack-poteto-adopt
description: 用 sstack 的 poteto 流程接管或接入当前项目。Use for /sstack poteto, /sstack-poteto-adopt, or when the user says「用 sstack 的 poteto 流程接管这个项目」、要落地 poteto、或把项目改成检查优先的工作流。由 agent 执行 init、按标准判定并自行补上 TLA+、UI 走查与真实外部依赖冒烟、改写文档并跑 verify；不要创建 LESSONS.md，不要使用 --with tla,e2e。已有项目先记基线、不大修。
---

# sstack-poteto-adopt

在当前工作目录（项目根）把 poteto flow 真正落地。你亲自做完，最后只向人类交付证据。

不要在接管时预先堆满尚未在本仓库见过的规则或模板式检查。先把 init 后的 verify 和仓库已有检查跑起来；只有已经能从本仓库看出的重复错误，才写成检查并记入 `docs/corrections.md`。没有依据的示例规则不要留。更好的做法是改代码结构或写规则脚本，让该错误不可能再发生。

`sstack-init` 会把所选 flow 的技能以及共享的 `/sstack`、`/sstack-prompt` 链接到 `.agents/skills/` 与 `.claude/skills/`。接管之后就可以用 `/sstack-prompt`。

## 步骤

1. 解析 SSTACK_ROOT（见 `$SSTACK_ROOT/SSTACK.md` 或本技能 symlink 的真实路径）。若项目已有 `.sstack/flow` 且不是 `poteto`，停下说明，不要混装。
2. 探测技术栈（支持单语言、多语言与 `lang:subdir`）：
   - 单仓库根目录信号：`package.json` → `typescript`；`pyproject.toml` / `requirements.txt` / `setup.py` 等 → `python`；`pom.xml` / `build.gradle` / `build.gradle.kts` → `java`；`go.mod` → `go`。
   - **多语言混合 / 前后端分离仓库**（如 `backend/go.mod` + `web/package.json`）：不要退化成 `shell` 丢掉内置静态门禁！使用逗号分隔的 `lang:subdir`（例如 `--preset go:backend,typescript:web`，或根+子目录混用 `--preset typescript,go:backend`）。若根目录无语言信号，`sstack-init` 会自动扫描一层子目录生成 `lang:subdir`；若根与子目录同时有代码，显式传入完整 `--preset`。
   - 只有确实没有任何支持语言的仓库，才使用 `shell`。
3. 缺了跑 verify 所需要的工具时，先尝试自己安装（例如 `go`、`node`/`npm`、`python3`、`ruff`/`mypy`/`pytest`、`mvn`/`gradle`、JDK）。装不上就记录下来。**但是**：一旦下面第 6 步判定需要 TLA+、第 7 步判定需要 UI 走查、或第 8 步判定本机可运行真实外部冒烟，对应工具不得以「缺失则 skip」结束，必须安装成功或把失败当作阻塞。
4. 执行：
   `$SSTACK_ROOT/bin/sstack-init . --flow poteto --preset <detected>`
   （若 `sstack-init` 已能自动探测出准确的多语言 `lang:subdir`，也可省略 `--preset`）。
   不要加 `--force`。**不要加 `--with tla,e2e`。** poteto 由本技能判定是否建模、是否做 UI 走查，不走开关。不要初始化 yetone 文件。已有同类配置（例如已有 `eslint.config.js`）时，`init` 会在对应语言目录内跳过 `eslint.config.mjs` 或 `tsconfig.strict.json`。
5. **不要留下模板占位符。** 阅读代码、测试、已有 README 和目录结构，重写：
   - `AGENTS.md`：真实的构建 / 测试 / verify 命令和目录说明；必须保留并写清下面的自动规则（不可删）：
     - 交付前挑刺自测与遇错自修内循环：主路径与失败/阻塞/恢复/取消/重跑/空态或筛选态全部走通；自测中发现任何阻塞、报错不透明或假绿信号，立即按 `sstack-poteto-correct` 写成必败检查 → 修复 → 全绿 → 更新 `docs/corrections.md`，不要创建 `LESSONS.md`。
     - 声称完成之前必须自己跑完整的 `bash scripts/verify.sh`，把输出当作证据。构建通过、`--quick` 通过或 `--offline` 通过均不等于完成。
     - 区分「离线 mock 回归」与「真实外部依赖冒烟」（`verify-live` / `.sstack/require-live-smoke`），禁止拿纯 mock 绿灯宣称真实可用。
     - 若有形式化模型：改到被建模的流程时，先更新 `spec/` 或 `specs/` 里的模型，再改代码；verify 必须跑 TLC。项目里已有其中一个目录就沿用；都没有、需要新建时优先用 `specs/`，不要并列建两套。
     - 纯逻辑的 reducer / 状态机要有单元测试；UI 走查前必须先构建或确认产物新于源码。
   - `docs/features.md`：按新 6 列表格从**用户视角**列出真实功能、`ID`、操作步骤、可观察预期（含异常/恢复）及可机读的 `检查标识`（测试名、检查 ID 或 `文件路径::检查标识`）。**删掉所有 `示例：` 行**，同时**创建 `.sstack/require-feature-map`**，让 `scripts/verify.sh` 机械核对「功能地图的每一行都在测试/E2E/verify.d/specs 里有真实检查」。已有项目若功能地图暂未全部补齐检查，先写清待补项并在报告标明基线；新项目或本轮交付前必须启用 `.sstack/require-feature-map` 且全绿。
   - `docs/corrections.md`：保留表头；只有真有已落地检查时才写数据行。
6. **形式化验证判定**（必做，写进证据）。对照下面的标准，检查本仓库是否存在需要建模的流程：
   - 多步状态机，例如订单、支付、审批、会话的生命周期
   - 并发、重试、幂等
   - 缓存或副本一致性
   - 权限模型
   - 任何「出错代价高、而普通测试到不了全部交错」的流程
   - 核心算法：优先考虑 Lean 证明或性质测试；若它仍是有状态协议，同时写 TLA+

   **若任一条适用：**
   - 在 `spec/` 或 `specs/` 下为这些流程写 TLA+ 规格（`*.tla` + 配套 `*.cfg`；同一模型可配多份 cfg，额外参数写在 `*.tlc-flags`）。状态空间要小到几秒内能跑完，并写出关键安全不变性（必要时再加活性）。
   - 自己安装 TLC：运行 `$SSTACK_ROOT/bin/sstack-install-tlc .`（若缺 JDK，该脚本会先试系统包管理器，失败则下载便携 Eclipse Temurin JRE 到 `~/.sstack/tools/jdk`；并把 `tools/tla2tools.jar` 与 `tools/tlc` 放到项目里）。不要把安装推给人类，也不要因为 apt 失败就停下来——先跑这个脚本。
   - 在项目里创建 `.sstack/require-tlc`（内容任意，存在即生效）。这样 `scripts/verify.sh` 会把 TLC 当成**必跑**步骤：缺工具、缺规格或缺 `.cfg` 都是失败，而不是 skip。
   - 在 `docs/features.md` 写明模型 ↔ 代码的对应（哪个规格描述哪段代码 / 哪个用户流程）。

   **若一条都不适用：**
   - 不要生成空规格。在 `AGENTS.md` 写**一句**说明：为什么当前没有形式化模型；并写明一旦出现上述流程，必须重新判定并补上模型。
7. **UI 运行时验证判定**（必做）。若项目有用户界面（web / 桌面 / 移动），默认补上运行时 / 截图走查，把它接到 `scripts/verify.sh`，并创建 `.sstack/require-e2e`。优先 Playwright；也可以把项目已有的冒烟脚本（如 `ego-browser` 走查脚本）做成 `scripts/verify.d` 钩子（文件名含 `e2e` 或非 `live` 的 `smoke`，或文件里写 `# sstack-satisfies: e2e`），这样不必分叉 `verify.sh`。若使用自定义 `verify.d` 钩子且无 `playwright.config.*`，`verify.sh` 不会因存在 `e2e/` 目录误调 Python 版 `playwright`。配置应能自行拉起应用（例如 Playwright `webServer`），不要依赖人类先 export 一个 URL。没有 UI 的库则不要硬加 e2e。
   - 走查前必须先构建，或用 `scripts/check-artifact-fresh.sh` 确认产物新于源码。不要用已经发布的包或陈旧的 `dist/` 过关。
   - 走查与单测必须覆盖主路径 + 失败/阻塞/恢复/取消/重跑/空态或筛选态，并在 `docs/features.md` 中各自标注检查标识。
   - 纯逻辑 reducer / 状态机除走查外还应补单测；走查不能代替单元测试。
   - 钩子缺工具时用退出码 78 表示跳过，不要 `exit 0`。存在 `.sstack/require-e2e` 时，退出码 78 也算失败。
8. **真实外部依赖冒烟判定**（必做，写进证据）。把验证明确分为两层：
   - **离线回归层**：单测 + mock/fixture E2E（允许 `--offline` 跳过真实外部依赖，但不能据此宣称真实可用）。
   - **真实外部冒烟层**：凡项目对外暴露真实适配器或集成外部 CLI / API / 鉴权 / 数据库 / 容器，必须评估真实冒烟覆盖：
     - 编写 `scripts/verify.d/verify-live.sh`（或文件名含 `live-smoke`/`verify-live`/`live-*`，或写 `# sstack-satisfies: live-smoke`），对真实入口参数、本机已存凭据/环境变量透传、以及真实错误协议解析做最小只读或幂等冒烟。注意不要把 `live-smoke` 混写成 `e2e` 钩子。
     - **若本机已具备运行条件**（目标 CLI / 凭据 / 测试账号 / 容器可用）：创建 `.sstack/require-live-smoke`，要求每次完整 `verify.sh` 实跑通过；退出码 78 在必跑模式下算失败。
     - **若本机暂缺外部条件**（例如缺真实账号/密钥/内网环境）：写好 `verify-live.sh` 并在缺环境时返回退出码 78，**不要**创建 `.sstack/require-live-smoke`，并在报告中明确标注「仅跑了离线/mock 的路径」与「真实外部未验通原因」，禁止拿 mock 绿灯替代。
     - 纯本地无外部依赖的库/计算模块：判定为不适用并写明原因即可。
9. 跑 `bash scripts/verify.sh`。完整运行可能要一两分钟或更久：在后台跑，日志落到 `logs/verify.log`（或等价位置）。迭代可用 `--quick`（跳过 UI 走查与 live-smoke）或 `--offline`（只跳过 live-smoke），但不得用这两个参数的结果宣称完成或真实可用。
   - **新项目 / 空仓库：** 修代码、模型、测试或配置，直到全绿（包括 `feature-map`、`tlc`、`e2e` 与已启用的 `live-smoke`），或指出无法在本次排除的阻塞（缺权限、失败输出原文）。
   - **已有项目：** 把这一次输出记为基线（passed / skipped / failed 及原因）。不要借接管之机做大修。只修 init 引入的问题（例如互相冲突的配置），以及把已有检查接到 verify 这种小改动。预先存在的失败写进报告，不要声称「已完成 / 全绿」。
   - 若第 6 步决定了建模，这次新增或已接入的 TLC 步骤必须实际出现 `pass:`，不得以 skip 交差。若模型来不及在接管时写完，把判定结果和后续工作写进报告，不要写一个空规格充数。
10. 向人类只报告：选用的 preset（含多语言 `lang:subdir`）、`docs/features.md` 与 `.sstack/require-feature-map` 覆盖情况、形式化判定结果（建了哪些模型，或为什么没有）、UI 走查是否接入、真实外部依赖冒烟判定结果（明确区分「仅离线/mock」与「真实依赖已验通」）、改写了哪些文档、verify 的 passed/skipped/failed（已有项目要标明这是基线还是全绿）、仍然缺的工具。不要让人类去执行上述任何一步。
