# verify.d

把可执行钩子放进本目录。`scripts/verify.sh` 会按文件名排序依次执行。

约定：

- 只执行带可执行权限的文件；忽略 `README.md` 与以 `.` 开头的文件。
- **退出码：** `0` 通过；`78`（可用环境变量 `SSTACK_HOOK_SKIP` 覆盖）表示跳过；其他非 0 使整个 verify 失败。
- 缺可选工具或外部环境时不要 `exit 0` 假装通过，应 `exit 78` 并打印原因。若该钩子满足一项必跑检查（项目里有 `.sstack/require-e2e`、`.sstack/require-tlc` 或 `.sstack/require-live-smoke`，且钩子声明了对应能力），`78` 也算失败。
- **声明能力的方式**：
  - **UI 走查（`e2e`）**：文件名含 `e2e` 或非 `live` 的 `smoke`（如 `e2e-flow.sh`、`ui-smoke.sh`），或在钩子里写 `# sstack-satisfies: e2e`。有此钩子且无 `playwright.config.*` 时，`verify.sh` 不会仅因存在 `e2e/` 目录强跑 Playwright。
  - **真实外部依赖冒烟（`live-smoke`）**：文件名匹配 `live*` / `*-live*` / `*live-smoke*` / `*verify-live*`（如 `verify-live.sh`、`live-smoke.sh`），或在钩子里写 `# sstack-satisfies: live-smoke`。满足 `.sstack/require-live-smoke`；不会误充作 `e2e` 钩子。
  - **形式化检查（`tlc`）**：文件名含 `tla` / `tlc`，或写 `# sstack-satisfies: tlc`。
- UI 走查钩子必须先构建，或调用 `scripts/check-artifact-fresh.sh <产物目录> <源码目录...>` 确认产物新于源码。不要拿已经发布的包或陈旧的 `dist/` 过关。
- 迭代可用 `bash scripts/verify.sh --quick`（跳过 UI 走查与 live-smoke）或 `--offline`（只跳过 live-smoke）；完整跑一次才是完成与真实可用的证据。完整 verify 较久时请在后台跑，并把日志落到文件（例如 `logs/verify.log`）。
- 不要在钩子里再次调用 `scripts/verify.sh`，以免递归。
