---
name: sstack
description: Agent-first sstack workflows (poteto or yetone) and the shared /sstack-prompt techniques. Use for /sstack, /sstack poteto, /sstack yetone, or when the user says「用 sstack 接管这个项目」, mentions poteto/yetone 流程, or asks to adopt a project with sstack. For restating goals, deepening a prompt, interviewing the user, teaching vocabulary, or fiercer goals, route to sstack-prompt. Read SSTACK.md, route to the matching skill, and execute it yourself — do not hand commands back to the human.
---

# sstack

这是 `/sstack` 的主入口。人类只指定流程（或继续使用已接入的流程）；探测、改文件、跑验证、收集证据都由你执行。提示词相关的请求改走 `/sstack-prompt`。

## 解析 SSTACK_ROOT

按下面顺序解析，找到含 `bin/sstack-init` 和 `SSTACK.md` 的目录：

1. 本技能所在仓库：对 symlink 取真实路径，再向上查找。若本技能位于插件缓存或完整 checkout 里，通常就是仓库根目录。
2. 环境变量 `$SSTACK_ROOT`。
3. `$HOME/sstack`（且其中有 `bin/sstack-init`）。

若仍找不到（例如只通过 `npx skills add` 装了技能目录，没有完整仓库）：由你克隆 `https://github.com/sunqb/sstack.git` 到 `$HOME/sstack`（若该目录已存在但不是这份仓库，改用一个空目录并说明路径），然后把 `SSTACK_ROOT` 设为该目录。不要把克隆步骤丢回给人类。

找不到且无法克隆就停下来说明，不要猜测路径。

## 阅读与路由

先阅读 `$SSTACK_ROOT/SSTACK.md`，再按用户的话选择**一个**技能，打开对应文件并完整执行。

调用约定：

- `/sstack-prompt`，`/sstack prompt`，或「复述目标」「改深提示词」「采访我」「专业词汇」「更狠的目标」「狂想级目标」→ `skills/sstack-prompt/SKILL.md`（与 flow 无关；按该技能选择手段）
- `/sstack poteto`，或「用 sstack 的 poteto 流程接管 / 接入 / 落地」→ `flows/poteto/skills/sstack-poteto-adopt/SKILL.md`
- `/sstack yetone`，或「用 sstack 的 yetone 流程接管 / 接入 / 落地」→ `flows/yetone/skills/sstack-yetone-adopt/SKILL.md`
- `/sstack` 或「用 sstack 接管」且未指定 flow：
  - 项目已有 `.sstack/flow` → 按该文件走对应 flow（已接入则不要重新 init，除非用户明确要求重新接管）
  - 没有 `.sstack/flow` → 停下来只问选 poteto 还是 yetone，不要猜测，不要两套一起装
- poteto 项目中的纠正、别再这样、你写错了，或你自己反复踩到同一个错 → `sstack-poteto-correct`
- yetone 项目中记一条教训 → `sstack-yetone-lesson`
- yetone 定期复盘 → `sstack-yetone-retro`
- 验证、给证据、跑检查 → 该 flow 的 verify 技能
- poteto 定期打扫 → `sstack-poteto-garden`

已接入项目以 `.sstack/flow` 为准。用户指定的 flow 与它不一致时，先说明再停，不要擅自改。

两套 flow 隔离。不要同时写入 `docs/corrections.md` 和 `LESSONS.md` 来「各做一点」。

你负责跑命令、改文件、收集证据。人类只看结果。

## 接管与日常：先跑起来，再固化重复错误

Skill 本质上是保存下来的提示词。用 sstack 接管项目时，不要一上来堆满规则、模板检查或还没在这个仓库见过的禁令。

1. 先从现状把检查跑起来：执行 `sstack-init` 之后，优先跑仓库里已有的测试 / lint，以及新装上的 `scripts/verify.sh`。观察 agent 反复翻车的模式。
2. 同一个错误重复出现时，再固化。这里不限于用户纠正：agent 自己反复踩到的错也要写成检查或错题本条目，不必等用户再说一次。
   - poteto：按 `sstack-poteto-correct` 写成 lint、测试或类型规则，并在 `docs/corrections.md` 留一行对照。
   - yetone：按 `sstack-yetone-lesson` 写入 `LESSONS.md`；满 3 个不同日期再升格到 `docs/code-standards.md`。
3. 更好的做法是写规则脚本，或调整代码结构，让这类错误根本不可能发生。不要只往 `AGENTS.md` 里再加一段提醒。

这不是叫你不要用 sstack，而是不要预先堆规则。没有依据的示例规则不要留在仓库里。
