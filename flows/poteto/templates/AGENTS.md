# AGENTS.md

## 怎么跑

- 构建：`<填写构建命令，例如 npm run build>`
- 测试：`<填写测试命令，例如 npm test>`
- 验证：`bash scripts/verify.sh`（全绿才算完成；不要用「构建通过」或 `verify.sh --quick` 代替）
- 完整 verify 较久时，在后台跑并把日志落到文件，例如 `mkdir -p logs && bash scripts/verify.sh >logs/verify.log 2>&1`

## 目录

- `<src 或等价目录>`：`<一句话说明>`
- `<测试目录>`：`<一句话说明>`
- `docs/features.md`：用户视角功能地图，改功能先改这张表
- `docs/corrections.md`：纠正（含 agent 自己反复踩到的错）→ 已强制检查的对照表
- `scripts/verify.sh`：唯一验收入口；扩展钩子放 `scripts/verify.d/`
- 若有形式化模型：放在已有的 `spec/` 或 `specs/`（不要并列建两套；新建时优先 `specs/`）

## 自动执行（不要把这些步骤推给人类）

- 用户一旦纠正你，或你自己反复踩到同一个错，立即把纠正写成确定性检查（lint / 测试 / 类型 / 边界规则），先让 verify 因这条检查失败，再修代码直到全绿，并在 `docs/corrections.md` 留一行对照。不要等人类再说一次，不要创建 `LESSONS.md`。
- 在声称完成、可以合并或已经修好之前，必须自己跑完整的 `bash scripts/verify.sh`，并把输出作为证据。构建通过或 `--quick` 通过不等于完成。
- 能写成检查的规则不要写进本文件。本文件只保留判断原则和上面的自动循环。
- 对照 `docs/features.md` 的可观察预期验证。少写注释。
- 纯逻辑的 reducer / 状态机要有单元测试；UI 走查不能代替。
- UI 走查前必须先构建，或确认产物新于源码。不要用已发布的包或陈旧产物过关。
- 若有形式化模型：改到被建模的流程时，先更新 `spec/` 或 `specs/` 里的模型，再改代码；`bash scripts/verify.sh` 必须跑 TLC。
- 项目已接入 sstack 时，可用 `/sstack-prompt` 复述目标、改深提示词、采访或提出更狠的目标。

## 形式化验证

- `<adopt 之后改成下面二者之一：要么写明 spec/ 或 specs/ 下 *.tla 对应哪段代码；要么用一句说明为什么当前没有形式化模型，并写明一旦出现多步状态机、并发/重试/幂等、一致性、权限模型或测试覆盖不到的高代价交错，必须重新判定并补上模型。>`
