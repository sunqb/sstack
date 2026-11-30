---
name: sstack-poteto-verify
description: 在 poteto 流程项目里跑 scripts/verify.sh，对照 docs/features.md 收集证据（测试输出、TLC 结果、截图、跳过原因）。Use for /sstack-poteto-verify. 若项目声明了形式化模型或 UI 走查，这些步骤必须实际跑过，不能 skip，也不能用 --quick 代替完整运行。
---

# sstack-poteto-verify

1. 在项目根运行完整的 `bash scripts/verify.sh`（不要加 `--quick`）。完整运行可能要一两分钟或更久：在后台跑，日志落到 `logs/verify.log`（或等价位置），跑完再读日志。`--quick` 只用于迭代，不能当作完成的证据。
2. 报告 passed / skipped / failed。解释每一项 skip 是否可接受。任何 fail 都意味着未完成；先修再跑，除非有你无法排除的外部阻塞。
3. 若存在 `.sstack/require-tlc` 或 `spec/`、`specs/` 下的 `*.tla`：必须看到 TLC 的 `pass:`。出现 skip 或因缺少 TLC / `.cfg` 失败时，先安装（`$SSTACK_ROOT/bin/sstack-install-tlc .`）或修好规格，再跑，不要当作可接受的 skip。
4. 若存在 `.sstack/require-e2e`：必须实际跑 UI 走查（Playwright 或声明了 e2e 的 `scripts/verify.d` 钩子）。不要让人类手动 export URL；必要时补 Playwright `webServer` 或等价启动方式。走查必须先构建，或确认产物新于源码；拿陈旧 `dist/` 或已发布包过关不算数。钩子因缺工具而退出 78 时，必跑模式下算失败。
5. 对照 `docs/features.md` 里受影响的用户路径，以及其中的模型 ↔ 代码对应。纯逻辑 reducer / 状态机还应有单元测试；功能地图有条目却没有对应检查时，先补检查再声称完成。
6. 把命令输出交给人类，不要用「构建通过」或口头保证代替。
