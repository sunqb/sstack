# poteto flow

这是 sstack 对 poteto（土豆姐，pstack 作者）公开思路的可复用落地：**少写 markdown，多写检查**。本目录与 `flows/yetone/` 隔离，不要把 yetone 的 `LESSONS.md` 错题本做法混进来。

## 哲学

投资倒金字塔：

1. **确定性代码守卫**（最底层、最先做）：类型、lint、自定义 lint、import 边界、测试。agent 被纠正一次，就把同样的错误变成一条过不去的规则。
2. **验证**：按用户视角驱动应用；用功能地图对照预期；由技能按书面标准判定是否写 TLA+（多步状态机、并发/重试/幂等、一致性、权限、测试覆盖不到的高代价交错；核心算法再考虑 Lean 或性质测试），不用开关；有 UI 则默认做运行时/截图走查。大多数 token 应花在这里。
3. **散文**（最少、最薄）：一份很短的 `AGENTS.md`，只写需要判断力的原则，以及如何构建、测试、跑 `verify`。

铁律：

- 每次纠正都变成确定性检查或 lint，而不是再写一行「不要再犯」。
- **不使用 `LESSONS.md` 作为教训堆放处。** 只用 `docs/corrections.md` 做「纠正 → 现已强制执行它的检查」对照表。没有检查的条目等于还没落地。
- 禁止约 99% 的注释。把代码库当作花园来打理。
- 一条 `scripts/verify.sh` 必须全绿，工作才算完成。构建通过不等于验证通过。

本 flow 是通用工作流，不绑定任何具体产品或技术栈。语言配置通过 `sstack-init --preset` 安装。**不要用 `--with tla,e2e` 决定是否建模或做 UI 走查**：由 `sstack-poteto-adopt`（以及之后的 correct / garden）按技能里的标准自行判定、安装 TLC 或 Playwright，并接到 `verify`。判定需要建模时，规格放在已有的 `spec/` 或 `specs/`（新建优先 `specs/`），`.sstack/require-tlc` 让 TLC 成为必跑步骤；不需要时在 `AGENTS.md` 写一句原因，并在出现新的合格流程时重新判定。

## 本 flow 会装入项目的文件

| 文件 | 作用 |
| --- | --- |
| `AGENTS.md` | 最短操作说明与判断原则 |
| `docs/features.md` | 用户视角功能地图 |
| `docs/corrections.md` | 纠正 → 检查对照表 |
| `docs/sstack/playbooks/` | 给人看的短流程 |
| `skills/` | 给 agent 用的技能说明 |

给 agent 的技能在 `skills/`：`sstack-poteto-adopt`、`sstack-poteto-correct`、`sstack-poteto-verify`、`sstack-poteto-garden`。共享的 `scripts/verify.sh` 与 preset / addon 来自 `core/`，不属于某一种哲学。

## 来源说明

思路来自 poteto（`cursor/plugins` 中的 `pstack`）关于「把纠正按架构→类型→报错指路 lint→行为测试阶梯固化、`no-prose` 删掉多余散文、验证消耗大多数 token、形式化模型四态维护与破坏性反证」的公开分享与迭代，由 sstack 改写成与具体 agent 运行时和模型无关的项目模板。已同步上游 `pstack` 至 `v0.15.51`（`2026-12-04`）的通用方法论部分，不耦合 Cursor 专属模型路由或插件基础设施，也不复制其源码。
