---
name: z-branch
description: >
  从当前 HEAD 新建本地 git 分支。分支名必须是 <type>/<slug>，例如 feat/*、fix/*。
  用户说 /z-branch、新建分支、开分支、拉一条功能分支时使用。
  先改写成合法名字，预览并等确认后再 git switch -c。不 commit，不 push。
license: MIT
---

# z-branch — 新建本地分支

从当前 `HEAD` 拉一条新的本地分支并切过去。不 commit，不 push。提交用 `z-commit`，推送用 `z-push`。

用户写成 `/feat/...` 时，前导 `/` 只是路径写法。真正的分支名是 `feat/...`，不能以 `/` 开头。

## 允许的分支名

只有这一种形式：`<type>/<slug>`。

| type | 何时用 |
| --- | --- |
| `feat` | 新功能 |
| `fix` | 修缺陷。`bugfix`、`hotfix` 也归到这里 |
| `docs` | 只改文档 |
| `style` | 格式、空白，不改行为 |
| `refactor` | 重构，不改外部行为 |
| `perf` | 性能 |
| `test` | 只加或改测试 |
| `build` | 构建、依赖、打包 |
| `ci` | CI 和工作流 |
| `chore` | 上面都不覆盖的杂项 |
| `revert` | 回滚已有改动 |

`slug` 规则：

- 一段小写 kebab-case：`[a-z0-9]+(-[a-z0-9]+)*`
- 长度 2–48
- 中文意图译成短英文，不把中文、空格、下划线、大写留在名字里
- 用户给了票号时放在最前并小写：`feat/abc-123-add-login`
- 不要第二层斜杠。范围写进 slug：`feat/auth-add-login`

创建前用这条正则自检，不匹配就改写，不要把非法名字交给 git：

```
^(feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert)/[a-z0-9]+(-[a-z0-9]+)*$
```

别名只在预览里改写，不新增 type：`feature` → `feat`，`bugfix` / `hotfix` → `fix`，`doc` → `docs`，`tests` → `test`。

## 执行步骤

1. **前置校验**
   - `git rev-parse --is-inside-work-tree`：不是 git 仓库则提示并退出。
   - `git status`：rebase、merge、cherry-pick、revert 进行中则停下。
   - `git rev-parse --abbrev-ref HEAD` 和 `git log -1 --oneline`：预览里要写当前分支和起点。
   - 用户没说这条分支做什么、也没给名字：先问一句，不要自己编 slug。
   - type 有两种都说得通、而且差别大（例如只说「改一下登录」）：先问是 `feat` 还是 `fix`。其余情况选最接近的 type，在预览里写一句理由。

2. **定名字**
   - 用户给了已合法的全名：用它。
   - 用户给了描述或不合法的名字：按上表改写成合法名。预览里同时写出原话和改写结果。
   - 起点默认是当前 `HEAD`。用户指定了起点才用那个 commit-ish，并用 `git rev-parse --verify <start>^{commit}` 确认它存在。不 fetch。

3. **撞名**
   - `git show-ref --verify --quiet refs/heads/<name>` 已存在：不要创建，也不要切换。告诉用户分支已在本地，要切过去请明确说。
   - 本地没有、但 `refs/remotes/origin/<name>` 已存在：不要建同名本地分支。告诉用户远端已有这条分支。要跟踪它必须另一次明确同意，然后才 `git switch --track origin/<name>`。

4. **预览 + 确认**
   - 先把预览给用户看，等明确同意后再执行。`y` / `Y` / `yes` / `好` / `可以` / `确认` / 回车之外一律中止。
   - 工作区不干净时照实写。未提交改动会跟着到新分支，这是 git 的默认行为。
   - 预览格式：
     ```
     ── 计划建分支 ─────────────────────────
     当前: <branch 或 detached @ short-sha>
     新分支: feat/add-login
     起点: HEAD (abc1234 上次提交说明)
     工作区: 干净 / 有未提交改动，会带到新分支
     改写: feature/Add_Login → feat/add-login
     ─────────────────────────────────
     ```
   - 没有改写时省略「改写」行。起点不是 `HEAD` 时写成 `起点: <start>`。

5. **执行**
   - 从当前 `HEAD`：`git switch -c <name>`
   - 用户指定了起点：`git switch -c <name> <start>`
   - 失败就停下，保留 git 的报错。不要加 `--force`，不要删掉或改名已有分支后再试。

6. **结果汇报**
   - 打印 `git status -sb`，加一句「已创建并切换到 <name>」。

## 不要做的事

- **不要 commit，不要 push。**
- **不要创建白名单外的分支**，包括 `main`、`dev`、`release/*`、`wip/*`，以及把 `feature`、`hotfix` 原样留下来。
- **不要删除、重命名、reset。**
- **不要为了找起点去 fetch 或 pull。**
