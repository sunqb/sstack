---
name: sstack
description: Agent-first sstack workflows (poteto or yetone). Use for /sstack, /sstack poteto, /sstack yetone, or when the user says「用 sstack 接管这个项目」, mentions poteto/yetone 流程, or asks to adopt a project with sstack. Read SSTACK.md, route to the matching flow skill, and execute it yourself — do not hand commands back to the human.
---

# sstack

这是 `/sstack` 的主入口。人类只指定流程（或继续使用已接入的流程）；探测、改文件、跑验证、收集证据都由你执行。

## 解析 SSTACK_ROOT

按下面顺序解析，找到含 `bin/sstack-init` 和 `SSTACK.md` 的目录：

1. 本技能所在仓库：对 symlink 取真实路径，再向上查找。若本技能位于插件缓存或完整 checkout 里，通常就是仓库根目录。
2. 环境变量 `$SSTACK_ROOT`。
3. `$HOME/sstack`（且其中有 `bin/sstack-init`）。

若仍找不到（例如只通过 `npx skills add` 装了技能目录，没有完整仓库）：由你克隆 `https://github.com/sunqb/sstack.git` 到 `$HOME/sstack`（若该目录已存在但不是这份仓库，改用一个空目录并说明路径），然后把 `SSTACK_ROOT` 设为该目录。不要把克隆步骤丢回给人类。

找不到且无法克隆就停下来说明，不要猜测路径。

## 阅读与路由

先阅读 `$SSTACK_ROOT/SSTACK.md`，再按用户的话选择**一个** flow，打开对应技能并完整执行。

调用约定：

- `/sstack poteto`，或「用 sstack 的 poteto 流程接管 / 接入 / 落地」→ `flows/poteto/skills/sstack-poteto-adopt/SKILL.md`
- `/sstack yetone`，或「用 sstack 的 yetone 流程接管 / 接入 / 落地」→ `flows/yetone/skills/sstack-yetone-adopt/SKILL.md`
- `/sstack` 或「用 sstack 接管」且未指定 flow：
  - 项目已有 `.sstack/flow` → 按该文件走对应 flow（已接入则不要重新 init，除非用户明确要求重新接管）
  - 没有 `.sstack/flow` → 停下来只问选 poteto 还是 yetone，不要猜测，不要两套一起装
- poteto 项目中的纠正、别再这样、你写错了 → `sstack-poteto-correct`
- yetone 项目中记一条教训 → `sstack-yetone-lesson`
- yetone 定期复盘 → `sstack-yetone-retro`
- 验证、给证据、跑检查 → 该 flow 的 verify 技能
- poteto 定期打扫 → `sstack-poteto-garden`

已接入项目以 `.sstack/flow` 为准。用户指定的 flow 与它不一致时，先说明再停，不要擅自改。

两套 flow 隔离。不要同时写入 `docs/corrections.md` 和 `LESSONS.md` 来「各做一点」。

你负责跑命令、改文件、收集证据。人类只看结果。
