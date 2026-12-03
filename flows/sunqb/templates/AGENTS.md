# AGENTS.md

本文件是项目的长期规则手册。改代码前先读本文件，再按模块、接口、错误现象等关键字检索 [LESSONS.md](LESSONS.md)。复杂变更同时读 [docs/specs/README.md](docs/specs/README.md)。

## 怎么跑

- 构建：`<adopt 时填写项目真实构建命令>`
- 测试：`<adopt 时填写项目真实测试命令>`
- 完整验证：`bash scripts/verify.sh`；`--quick` 只用于迭代，不能作为完成证据。
- 真实环境验证：按最新 `reproPath` 使用真实数据和真实接口闭环；只跑 mock 不算完成。无法访问时明确写 `BLOCKED`，不要伪造证据。

## 缺陷闭环：先证伪，再修码

1. **Triager 只读排查**：严禁改代码、编译测试、写台账或 LESSONS。不得默认提单或重开就是 Bug；先核对最新复现入参、接口契约、规格、测试筛选条件、实时数据、旧包/缓存/历史脏数据和上游传参。复杂问题可只读查测试库、只读 SSH 查日志或用无头浏览器核查，禁止写测试环境。
2. **主协调器硬闸门**：仅当 `owner` 属于本端且 `fixClosesLatestRepro=true` 才允许改码。其他结论一律 `NEEDS_USER_CONFIRM` 或 `BLOCKED`。完整输出字段见 `docs/sstack/playbooks/defect-gate.md`。
3. **Fixer 最小修复**：只改批准的 `affectedFiles`。需要越界、触及共享模块或破坏并行边界时立即停手，交主协调器重新编排。
4. **独立 Diff Reviewer**：用独立只读上下文对照 diff、最新复现和验证证据逐项复核。只有 `PASS` 才能记 `FIXED_PENDING_REVIEW`；`REJECT` 由主协调器安全撤销本次改动并转 `NEEDS_USER_CONFIRM`。

只读排查最多并行 4 个；修复最多并行 2 个，且必须属于不同独立业务模块、不改共享底层、文件零重叠。涉及共享模块或文件交集一律串行；共享模块修改后重新安装本地依赖并回归下游测试。

所有子 Agent 都不得写 `docs/sstack/task-ledger.md` 或 `LESSONS.md`，只有主协调器可以落盘。不得自动执行 git/svn commit、push 或流转外部工单。

## 设计红线

- 如无必要不引入额外修改；不得把 `sideFindings` 或无关重构打包进修复。
- 不得为迎合上游不规范输出或历史脏数据加入去虚词、去「的」、去括号、通配符、正则硬猜实体匹配等特例启发式补丁。
- 不得在读接口用 `LIKE` 扫 JSON 串做兜底补偿。
- 上游模型输出、提示词或产品口径问题停止改码，返回 `NEEDS_USER_CONFIRM`。
- 修复事务必须覆盖全部实际改动文件：记录 pre-fixer 工作树状态，Fixer 每次写入前保存该文件 pre-image（含意外越界与新建文件），完成后记录 post-fixer 清单。撤销前先比较当前文件与 post-fixer 清单；只有一致且 pre-image 完整才恢复全部实际改动。任何并发修改差异或缺失 pre-image 都停止自动撤销、保留现场并转人工。禁止 `git reset --hard`、`git clean` 或任何会误删用户改动的宽范围命令。

## 需求与复杂功能

按 **Spec → Implement → Review → Verify → Record** 执行。复杂或跨模块变更先在 `docs/specs/` 明确边界、接口契约、新老数据兼容和回滚口径，再实现。遵守项目既有代码风格，不顺手重排无关存量代码；独立 Diff 复核、单测和真实环境验证缺一不可。

## 规则手册与病历本

- 每次缺陷解决、联调踩坑、误判返工或用户纠正后，由主协调器立即按 `sstack-sunqb-lesson` 更新 `LESSONS.md`，不等定期复盘。
- 新病历在顶部使用 `L-NNN`：现象 → 根因 → 排查 → 解决 → 预防。同类复发在原条目追加日期和证据，不重复开号。
- 有普适性的教训同步提炼到本文件，并在两处互相链接。病历保存证据，手册只保留长期规则；规则不再适用时回链病历重审并移除过期约束。
- 能写成测试、lint 或类型约束的预防措施同时落地，但不得以检查代替病历证据。

## 通知与交付

遵循 [docs/reporting.md](docs/reporting.md)。`FIXED_PENDING_REVIEW` 静默；仅跨端/产品、`NOT_A_BUG` 核实、归属存疑或阻塞按角色通知。代码改完后先用 2～3 条简体中文白话概括核心改动与新老数据处理，再列文件、测试和真实环境证据。

项目接入 sstack 后可用 `/sstack-prompt` 复述目标、改深提示词或采访需求；它不改变上述闸门。
