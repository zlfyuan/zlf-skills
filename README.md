# zlf-skills

个人维护的 Claude Code / Codex 技能合集。用于跨机器同步、按需挑选安装到 `~/.claude/skills/`。

## 技能列表

| 技能 | 一句话 | 触发方式 | 详细 |
| --- | --- | --- | --- |
| [`karpathy-guidelines/`](./karpathy-guidelines/) | LLM 编码行为准则：编码前先思考、简洁优先、外科手术式改动、目标驱动执行 | 写代码 / 评审 / 重构时自动参考 | [README](./karpathy-guidelines/README.md) |
| [`project-init/`](./project-init/) | 自动检测并初始化编程项目，配置 `.claude/` / `.codex/` / `.agents/` 目录、以 `AGENTS.md` 为主文件（`CLAUDE.md` 只写一行 `@AGENTS.md`）、默认权限、CodeGraph MCP，并维护 `.claude/progress/` 状态追踪 | 启动 Claude Code / Codex、`/loop`、`/goal`，或关键词 `init project` / `初始化项目` / `自主开发` | [README](./project-init/README.md) |
| [`z-branch/`](./z-branch/) | 按 `feat/*`、`fix/*` 等约定新建本地分支，不 commit、不 push | `/z-branch`、新建分支、开分支 | [README](./z-branch/README.md) |
| [`z-commit/`](./z-commit/) | 把当前改动提交到本地 git，不 push | `/z-commit`、提交代码、只 commit | [README](./z-commit/README.md) |
| [`z-push/`](./z-push/) | 把当前分支推到 origin，没有上游时 set-upstream，绝不 force push | `/z-push`、推送、push | [README](./z-push/README.md) |
| [`z-commit-push/`](./z-commit-push/) | 一次确认里提交并推送；已有未推送 commit 时只 push | `/z-commit-push`、提交并推送 | [README](./z-commit-push/README.md) |
| [`web-search/`](./web-search/) | 基于 `curl` 的网络搜索与网页抓取，Google → Bing → Baidu 顺序回退，自动处理反爬 | `/搜索 <关键词> [搜索引擎]` | [README](./web-search/README.md) |

## 安装

技能本体软链到 **`~/.agents/skills/`**（通用技能目录），各代理再从那里软链过去 —— 换机器 / 换代理只改一处：

```bash
# 安装全部
git clone https://github.com/zlfyuan/zlf-skills.git
for skill in karpathy-guidelines project-init web-search z-branch z-commit z-commit-push z-push; do
  ln -s "$(pwd)/zlf-skills/$skill" ~/.agents/skills/
done

# Claude Code：从 ~/.agents/skills/ 软链过去
for skill in karpathy-guidelines project-init web-search z-branch z-commit z-commit-push z-push; do
  ln -s "../../.agents/skills/$skill" ~/.claude/skills/
done

# Codex：同样指向 ~/.agents/skills/（或直接指向仓库）
for skill in karpathy-guidelines project-init web-search z-branch z-commit z-commit-push z-push; do
  ln -s "../../.agents/skills/$skill" ~/.codex/skills/
done

# 或者只挑一个
ln -s "$(pwd)/zlf-skills/project-init" ~/.agents/skills/
```

## 贡献

每个技能以独立目录存在，目录内必须有 `SKILL.md`（或 `skill.md`）+ 可选的 `assets/` / `scripts/` / `config.json` / `hooks.json`。

## License

见各技能目录内声明。`karpathy-guidelines` 继承 MIT。
