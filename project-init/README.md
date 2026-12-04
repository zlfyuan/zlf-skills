# project-init

> 自动检测并初始化编程项目 —— 让每个新 clone 的仓库秒级具备 Claude / Codex 协作所需的基础设施。

## 它解决什么问题

新 clone 一个仓库后，每次都要手动：

- 写 `CLAUDE.md` / `AGENTS.md`
- 配 `.claude/settings.local.json` 权限
- 跑 `codegraph init`
- 建 `.claude/progress/` 状态追踪目录
- 决定哪些文件进 `.gitignore`

`project-init` 把这套流程打包成一个**只增不删**（additive-only）的脚本组合，幂等可重跑。

## 触发时机

| 触发方式 | 入口 |
|---------|------|
| **SessionStart hook**（推荐） | 每个会话开始时自动检测 + 初始化 |
| **手动关键词** | `init project` / `setup project` / `初始化项目` / `项目初始化` |
| **直接跑脚本** | `bash scripts/setup-project.sh <dir>` |
| **自主开发循环** | `/loop` / `/goal` —— 强制执行 `.claude/progress/` 状态追踪 |

详见 [`SKILL.md`](./SKILL.md) 的"工作流程"章节。

## 产物结构

初始化完成后，目标项目会得到：

```
<your-project>/
├── AGENTS.md                     # ★ 项目约定主文件（含 Plan 镜像规则）
├── CLAUDE.md                     # 只写一行 `@AGENTS.md`（Claude Code 的 @ 导入）
├── .gitignore                    # 自动加入 .claude/ .codex/ .agents/ .codegraph/ 等
├── .claude/
│   ├── settings.local.json       # 默认权限 + plansDirectory
│   ├── rules/  skills/  commands/  plans/
│   ├── progress/                 # 🌀 自主开发状态追踪
│   │   ├── README.md
│   │   └── problems.md
│   ├── .project-init-manifest     # setup 创建清单，供安全 teardown 使用
│   └── .init-done                # 幂等性标记
├── .codex/                       # 镜像目录 —— 内容全部软连接到 .claude/
│   └── AGENTS.md                 #   → ../AGENTS.md
├── .agents/                      # 镜像目录 —— 给 AGENTS.md 生态的工具
│   └── AGENTS.md                 #   → ../AGENTS.md
└── .codegraph/                   # 由 codegraph init 创建
```

项目约定**只有一份** —— 根目录 `AGENTS.md`。Claude Code 通过 `CLAUDE.md` 里的 `@AGENTS.md` 导入读它，Codex / Cursor 等直接读它。

`.codex/` 和 `.agents/` 里的 `rules/` `skills/` `commands/` `plans/` `progress/` 也都是软连接到 `.claude/` 的同名目录 —— 同一份项目配置对所有代理可见，不做第二份拷贝。

`z-commit`、`z-push`、`z-commit-push` 是和本技能同级的用户级技能，不由 setup 拷进项目。

## 脚本清单

| 脚本 | 用途 | 可独立运行 |
|------|------|-----------|
| [`scripts/auto-init.sh`](./scripts/auto-init.sh) | Hook 入口：检测项目类型 + 调度 init | ✗（依赖 hook 配置） |
| [`scripts/detect-code-project.sh`](./scripts/detect-code-project.sh) | 判定当前目录是否是编程项目 | ✓ |
| [`scripts/setup-project.sh`](./scripts/setup-project.sh) | **核心**：执行完整初始化（audit → create） | ✓ |
| [`scripts/teardown-project.sh`](./scripts/teardown-project.sh) | 反向操作：清理 setup 产物（带指纹识别） | ✓ |
| [`scripts/inject-plan-mirror.sh`](./scripts/inject-plan-mirror.sh) | 批量迁移：把 Plan 镜像规则追加到已有项目 | ✓ |
| [`scripts/plan-mirror-rules.sh`](./scripts/plan-mirror-rules.sh) | **共享 lib**：Plan 镜像规则块 + `pmr_inject` 函数 | ✗（仅 source） |
| [`scripts/agents-mirror.sh`](./scripts/agents-mirror.sh) | **共享 lib**：主文件生成 / 指针识别 / 正文合并 | ✗（仅 source） |

## 关键设计

### Additive-Only（只增不删）

- **已有文件 → 保留不动**。`AGENTS.md` / `settings.local.json` 等已存在时**绝不覆盖**
- **已有 `CLAUDE.md` → 内容不丢**。收敛成指针前，正文先并入主文件 `AGENTS.md`
- **`settings.local.json` → 智能合并**。只补缺失的推荐权限，已有权限完全保留
- **已有目录 → 保留不动**。`mkdir -p` 幂等
- 重跑 `setup-project.sh` 是安全的
- teardown 只删除创建清单中的文件和软连接，用户新增内容会保留

### AGENTS.md 主文件 + CLAUDE.md 指针

项目约定只写一份在根目录 `AGENTS.md`（跨工具通用标准）；根目录 `CLAUDE.md` 只写一行 `@AGENTS.md` —— Claude Code 的 `@` 导入语法会把主文件带进上下文（`scripts/agents-mirror.sh`）。

**主文件来源**：

| 情况 | 行为 |
|------|------|
| `AGENTS.md` 不存在，`CLAUDE.md` 有真实约定 | `[NEW]` 从 `CLAUDE.md` 镜像生成 |
| `AGENTS.md` 不存在，`CLAUDE.md` 也没有 | `[NEW]` 调 `claude /init` 生成代码库感知内容再镜像；CLI 不可用则写自带模板 |
| `AGENTS.md` 仍是没动过的模板，`CLAUDE.md` 有真实约定 | `[SYNC]` 重新镜像 |
| `AGENTS.md` 已有真实内容 | `[KEEP]` 原样保留（它就是主文件） |

**`CLAUDE.md` 收敛成指针**：

| 情况 | 行为 |
|------|------|
| `CLAUDE.md` 不存在 | `[NEW]` 写一行 `@AGENTS.md` |
| `CLAUDE.md` 已经是指针 | `[KEEP]` |
| `CLAUDE.md` 是手写内容 | `[MERGE]` 正文先并入 `AGENTS.md`，再重写为指针（**不丢内容**） |

镜像时的可移植化处理：标题换成 `AGENTS.md`、剔除 Claude 专属内容（`/compact`、`ExitPlanMode`）、
Plan 镜像规则整段换成可移植措辞、`CLAUDE.md` 没有「会话开始之前」检查时补上标准块。

### Plan 文件镜像（关键）

harness 默认把 plan 写到全局 `~/.claude/plans/<session>.md`（**项目外**，git 无法追踪）。本 skill 在主文件 `AGENTS.md` 中自动注入**镜像规则**（`.codex/AGENTS.md`、`.agents/AGENTS.md` 是根 `AGENTS.md` 的软连接，随之生效）：

> Plan mode 退出之前，必须把 plan 文件从 `~/.claude/plans/` 复制到 `.claude/plans/`（项目级副本，可 git 追踪）

行为矩阵：

| 文件状态 | 行为 |
|---------|------|
| 主文件不存在 | `[NEW]` 创建并嵌入规则 |
| 主文件已含规则 | `[KEEP]` |
| 主文件缺规则 | `[KEEP]` + 自动追加规则 ✅ |

> `CLAUDE.md` 是指针文件，**不会**被注入任何规则（`pmr_inject` 识别到 `@AGENTS.md` 直接跳过）。

详见 [SKILL.md 的 Plan 镜像章节](./SKILL.md#-plan-文件镜像规则自动注入)。

### 自主开发循环（`/loop` / `/goal`）

启用后强制执行 4 条规则：

1. **状态追踪** → `.claude/progress/`（README + stage-NNN + problems）
2. **开发-验证闭环** → 每个模块编译通过才推进
3. **最终用户视角验证** → 端到端走一遍
4. **5 次上限** → 同问题超过 5 次未解 → 记入 problems.md 并跳过

模板见 [`assets/`](./assets/) 目录。

## 资源模板（`assets/`）

| 文件 | 用途 |
|------|------|
| [`assets/progress-README.md`](./assets/progress-README.md) | `.claude/progress/README.md` 的源码模板 |
| [`assets/stage-template.md`](./assets/stage-template.md) | 单个 stage-NNN.md 的格式 |
| [`assets/problems.md`](./assets/problems.md) | 踩坑记录模板 |

## 测试

```bash
bash tests/test-setup-project.sh
```

测试覆盖：fresh project init、idempotent re-run、`.gitignore` 合并、Plan mirror 自动注入、CLAUDE→AGENTS 同步、`.agents/` 镜像布局与 teardown 剥离等。

## 安装

```bash
# 软链整个目录
ln -s "$(pwd)/project-init" ~/.claude/skills/project-init

# 或只软链到 Codex
ln -s "$(pwd)/project-init" ~/.codex/skills/project-init
```

启用 SessionStart hook 让它自动跑：

```jsonc
// ~/.claude/settings.json
{
  "hooks": {
    "SessionStart": [{
      "type": "command",
      "command": "bash ~/.claude/skills/project-init/scripts/auto-init.sh"
    }]
  }
}
```

## 相关链接

- 详细行为规范：[`SKILL.md`](./SKILL.md)
- 父仓库说明：[`../README.md`](../README.md)
- CodeGraph MCP: https://github.com/colbymchenry/codegraph
