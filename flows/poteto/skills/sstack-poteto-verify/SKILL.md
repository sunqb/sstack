---
name: sstack-poteto-verify
description: 在 poteto 流程项目里跑 scripts/verify.sh，机械校验 docs/features.md 覆盖度，区分离线 mock 与真实外部依赖冒烟，并在交付前执行逆向/恢复路径挑刺自测与遇错自修内循环。Use for /sstack-poteto-verify. 声明了 feature-map、TLA+、UI 走查或 live-smoke 时均必须实跑通过，不得用 --quick 或 --offline 代替完整验收。
---

# sstack-poteto-verify

你是**交付前的最后一道挑刺测试员**，不要只跑一条 happy-path 就交差。

1. 在项目根运行完整的 `bash scripts/verify.sh`（**禁止加 `--quick` 或 `--offline`**）。完整运行可能要一两分钟或更久：在后台跑跑完再读日志（如 `logs/verify.log`）。`--quick` 和 `--offline` 只用于迭代，不能当作完成或真实可用的证据。
2. 报告 passed / skipped / failed。解释每一项 skip 是否可接受。任何 fail 都意味着未完成；先修再跑，除非有你无法排除的外部阻塞。
3. **`docs/features.md` 机械覆盖校验（硬标准）**：
   - 检查输出中的 `feature-map` 结果。若存在 `.sstack/require-feature-map`，必须看到 `pass: feature-map`（且功能表中不得残留 `示例：` 行、占位符、裸文件路径或未在测试/E2E/`scripts/verify.d/`/`specs/` 中找到的检查标识）。
   - 同时人工对照功能地图与实际改动，确认没有漏列用户功能。功能地图有条目却没有对应检查，或新增了功能却未入表时，先补齐再继续。
4. 若存在 `.sstack/require-tlc` 或 `spec/`、`specs/` 下的 `*.tla`：必须看到 TLC 的 `pass:`。出现 skip 或因缺少 TLC / `.cfg` 失败时，先安装（`$SSTACK_ROOT/bin/sstack-install-tlc .`）或修好规格，再跑，不要当作可接受的 skip。
5. 若存在 `.sstack/require-e2e`：必须实际跑 UI 走查（Playwright 或声明了 e2e 的 `scripts/verify.d` 钩子）。不要让人类手动 export URL；必要时补 Playwright `webServer` 或等价启动方式。走查必须先构建，或确认产物新于源码；拿陈旧 `dist/` 或已发布包过关不算数。钩子因缺工具而退出 78 时，必跑模式下算失败。
   - **实测走查三条不变量**：
     1. 驱动前及任何失败/异常驱动后必须先做健康检查（或复位/重启到已知干净态），不带卡死页面或脏状态继续驱动；
     2. 已采集的截图/录像/日志等证据必须在清理流程后仍保留在约定位置，且实际核对存在；
     3. 每次走查启动的进程与失败残留必须在收尾彻底清理，不遗留后台孤儿进程或脏数据。因外部前提不可达的功能，必须写明具体前提与尝试路径。
6. **真实外部依赖冒烟分层（硬标准）**：
   - 存在 `.sstack/require-live-smoke` 时，必须看到 live-smoke 钩子（`verify-live` / `live-smoke` / `# sstack-satisfies: live-smoke`）的 `pass:`；退出码 78 或被 `--offline` 跳过均不算通过。
   - 若项目集成了真实外部 CLI / API / 鉴权 / 容器且本机具备条件，但尚未接入或未开启 `.sstack/require-live-smoke`，先补上真实冒烟钩子并实跑通过，验证真实参数、本机凭据与错误协议解析（禁止只靠 `--profile headless` 之类的 mock 参数蒙混过关）。
   - **最终汇报必须显式分层列出**：
     - **已跑通真实外部依赖的路径**（给出实际命令与输出证据）；
     - **仅跑了离线 / mock 的路径**（明确说明尚未经过真实外部验证，禁止拿纯 mock 绿灯宣称真实可用）；
     - **因外部条件缺失而无法实测的路径**（给出具体缺失项与阻塞原因）。
7. **逆向/恢复路径必测 + 遇错自修内循环（交付前硬门槛）**：
   - 凡涉及状态流转或交互闭环的功能，必须核对测试与 E2E 走查是否同时覆盖**主路径 + 失败 / 阻塞 / 恢复 / 取消 / 重跑 / 空态或筛选态**；只跑通 happy-path 视作验证不完整，先补功能行检查标识与对应测试。
   - **自测中一旦发现任何阻塞、报错信息不透明、无法恢复/重跑、参数漂移或假绿信号**：**严禁带着已知问题或未验通的异常路径交回给人类！** 必须立即原地进入 `sstack-poteto-correct`：
     1. 按 `sstack-poteto-correct` 的四层修复阶梯新增会必败的检查（并同步写进 `docs/features.md` 检查标识）；
     2. 确认检查先失败；
     3. 修复代码并跑完整 `bash scripts/verify.sh` 直到全绿；
     4. 在 `docs/corrections.md` 记录一条「已强制」对照；
     5. 回到本流程继续挑刺复验，直到所有主路径与逆向路径全部验通。
8. 把完整命令输出和上述分层清单交给人类，不要用「构建通过」或口头保证代替。
