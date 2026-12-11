---
name: sstack
description: Agent-first sstack workflows (poteto, yetone, or sunqb) and shared /sstack-prompt techniques. Use for /sstack, /sstack poteto, /sstack yetone, /sstack sunqb, or when the user says「用 sstack 接管这个项目」, mentions a supported flow, or asks to adopt a project with sstack. For prompt work, route to sstack-prompt. Read SSTACK.md, route to one matching skill, and execute it yourself.
---

# sstack

这是 `/sstack` 的主入口。人类只指定流程（或继续使用已接入的流程）；探测、改文件、跑验证、收集证据都由你执行。提示词相关的请求改走 `/sstack-prompt`。

## 解析 SSTACK_ROOT

按下面顺序解析，找到含 `bin/sstack-init` 和 `SSTACK.md` 的目录：

1. 本技能所在仓库：对 symlink 取真实路径，再向上查找。若本技能位于插件缓存或完整 checkout 里，通常就是仓库根目录。
2. 环境变量 `$SSTACK_ROOT`。
3. `$HOME/sstack`（且其中有 `bin/sstack-init`）。

若仍找不到：由你克隆 `https://github.com/sunqb/sstack.git` 到 `$HOME/sstack`（若该目录已存在但不是这份仓库，改用一个空目录并说明路径），然后把 `SSTACK_ROOT` 设为该目录。不要把克隆步骤丢回给人类。找不到且无法克隆就停下来说明，不要猜测路径。

## 阅读与路由

先阅读 `$SSTACK_ROOT/SSTACK.md`，再按用户的话选择**一个**技能，打开对应文件并完整执行。

- `/sstack-prompt`、`/sstack prompt` 或提示词改写 / 采访 / 重新定框等 → `skills/sstack-prompt/SKILL.md`。
- `/sstack poteto` 或「用 poteto 接管」→ `flows/poteto/skills/sstack-poteto-adopt/SKILL.md`。
- `/sstack yetone` 或「用 yetone 接管」→ `flows/yetone/skills/sstack-yetone-adopt/SKILL.md`。
- `/sstack sunqb` 或「用 sunqb 接管 / 初始化多角色闸门」→ `flows/sunqb/skills/sstack-sunqb-adopt/SKILL.md`。
- `/sstack` 未指定 flow：已有 `.sstack/flow` 则沿用；没有则停下来只问选 poteto、yetone 还是 sunqb，不猜测，不多套混装。
- poteto 中的纠正或重复错误 → `sstack-poteto-correct`。
- yetone 中记教训/定期复盘 → `sstack-yetone-lesson` / `sstack-yetone-retro`。
- sunqb 中缺陷排查与修复 → `sstack-sunqb-triage`；独立 Diff 复核 → `sstack-sunqb-review`；即时病历 → `sstack-sunqb-lesson`。
- 验证、给证据、跑检查 → 当前 flow 的 verify 技能。
- poteto 定期打扫 / 散文瘦身（`no-prose`）→ `sstack-poteto-garden`。

已接入项目以 `.sstack/flow` 为准。用户指定的 flow 与它不一致时先说明再停，不要擅自改。三套 flow 隔离：poteto 禁止 `LESSONS.md`；yetone 的错题满 3 天升格；sunqb 使用 `AGENTS.md + LESSONS.md` 即时双轨沉淀，不创建 poteto 的 `docs/corrections.md`。

你负责跑命令、改文件、收集证据。人类只看结果。

## 接管与日常：先跑起来，再固化真实错误

Skill 本质上是保存下来的提示词。接管时不要额外堆满没有仓库证据的规则、模板检查或禁令；各 flow 已明示的核心闸门不在此列。

1. 执行 `sstack-init` 后，优先跑仓库已有测试/lint 和新装上的 `scripts/verify.sh`，观察实际失败模式。
2. 按当前 flow 沉淀真实错误：
   - poteto：重复错误变成 lint、测试或类型规则，`docs/corrections.md` 留一行对照。
   - yetone：写入 `LESSONS.md`，满 3 个不同日期再升格到 `docs/code-standards.md`。
   - sunqb：缺陷解决、联调踩坑、误判返工或用户纠正后立即写 `L-NNN`；普适教训即时同步 `AGENTS.md`，同类复发追加原条目。
3. 能写规则脚本或调整结构让错误不可能发生时，优先这样做，不只增加文字提醒。

没有依据的示例规则不要留在仓库里。sunqb 的多角色隔离可使用目标工具原生 subagent；不支持时按独立只读轮次等价执行，不能自审签发 PASS。
