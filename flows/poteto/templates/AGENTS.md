# AGENTS.md

## 怎么跑

- 构建：`<填写构建命令，例如 npm run build>`
- 测试：`<填写测试命令，例如 npm test>`
- 验证：`bash scripts/verify.sh`（全绿才算完成；不要用「构建通过」、`verify.sh --quick` 或 `verify.sh --offline` 代替）
- 完整 verify 较久时，在后台跑并把日志落到文件，例如 `mkdir -p logs && bash scripts/verify.sh >logs/verify.log 2>&1`

## 目录

- `<src 或等价目录>`：`<一句话说明>`
- `<测试目录>`：`<一句话说明>`
- `docs/features.md`：用户视角功能地图（含可机读检查标识），改功能先改这张表
- `docs/corrections.md`：纠正（含 agent 自测踩到的错）→ 已强制检查的对照表
- `scripts/verify.sh`：唯一验收入口；扩展钩子放 `scripts/verify.d/`
- 若有形式化模型：放在已有的 `spec/` 或 `specs/`（不要并列建两套；新建时优先 `specs/`）

## 自动执行（不要把这些步骤推给人类）

- **交付前挑刺自测与遇错自修内循环**：声称完成前必须像挑刺测试员一样跑通主路径及失败 / 阻塞 / 恢复 / 取消 / 重跑 / 空态或筛选态。自测中只要发现任何阻塞、报错不透明、无法恢复/重跑或假绿信号，立即按 `sstack-poteto-correct` 写成必败检查 → 修复 → 完整 verify 全绿 → 记 `docs/corrections.md`，不要把未验通的异常路径交回给人类，不要创建 `LESSONS.md`。
- **机械核对功能覆盖**：`docs/features.md` 每行都必须带可机读检查标识（存在 `.sstack/require-feature-map` 时由 `scripts/verify.sh` 机械校验），不得拿单一 happy-path 脚本掩盖漏测功能。
- **区分离线回归与真实外部冒烟**：涉及真实外部 CLI / API / 鉴权 / 容器的项目，须区分离线 mock 回归与真实冒烟（`scripts/verify.d/verify-live.sh` / `.sstack/require-live-smoke`），不得用 `--quick`、`--offline` 或纯 mock 绿灯宣称真实可用。
- **完整 verify 作为唯一证据**：声称完成、可合并或已修好前，必须自己跑完整 `bash scripts/verify.sh` 并交出输出。
- **少写散文多写检查**：能写成检查的规则不要堆进本文件。纯逻辑 reducer / 状态机要有单元测试；UI 走查前必须先构建或确认产物新于源码。
- **形式化模型优先**：若存在形式化模型，改到被建模流程时先更新 `spec/` 或 `specs/`，再改代码；`bash scripts/verify.sh` 必须跑 TLC。
- 项目已接入 sstack 时，可用 `/sstack-prompt` 复述目标、改深提示词、采访或提出更狠的目标。

## 形式化验证

- `<adopt 之后改成下面二者之一：要么写明 spec/ 或 specs/ 下 *.tla 对应哪段代码；要么用一句说明为什么当前没有形式化模型，并写明一旦出现多步状态机、并发/重试/幂等、一致性、权限模型或测试覆盖不到的高代价交错，必须重新判定并补上模型。>`
