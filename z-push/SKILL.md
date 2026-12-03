---
name: z-push
description: >
  把当前分支推送到 origin。没有上游时自动 git push --set-upstream，绝不 force push。
  用户说 /z-push、推送、push、推到远端时使用。本地有未提交改动则先停下，让用户先走 z-commit。
license: MIT
---

# z-push — 推送到远端（不做 commit）

把当前分支推送到 `origin` 对应的远端分支。如果上游还没设置，自动 `git push --set-upstream origin <branch>`。

## 执行步骤

1. **前置校验**
   - `git rev-parse --is-inside-work-tree`：不是 git 仓库则提示并退出。
   - `git status --porcelain`：若有未提交改动，立即提示「本地有未提交改动，先跑 z-commit 或手动提交」并退出。
   - `git rev-parse --abbrev-ref HEAD`：拿到当前分支名。

2. **发现远端**
   - `git remote -v`：若没配 `origin`，提示用户先 `git remote add origin <url>` 并退出。
   - `git config --get-regexp '^branch\.'`：检查当前分支是否已有上游配置。

3. **预览 + 确认**
   - 先把预览给用户看，等明确同意后再执行。
   - 预览格式：
     ```
     ── 计划推送 ─────────────────────────────
     分支: <branch>
     目标: <remote>/<branch>
     提交数量: N  (git rev-list --count @{u}..HEAD)
     上游状态: 已设置 / 首次推送
     ─────────────────────────────────
     ```

4. **执行推送**
   - 已有上游：`git push origin <branch>`
   - 没有上游：`git push --set-upstream origin <branch>`，并说明这是首次推送、会建立 tracking。
   - 远端拒绝（例如 non-fast-forward）→ 打印远端说明并停下。告诉用户先 `git pull --rebase` 或 `git fetch && git merge`。

5. **结果汇报**
   - 成功后打印 `git log -1 --oneline`，加一句「已推送到 origin/<branch>」。
   - 失败时保留远端 stderr，并提示常见修复路径。

## 不要做的事

- **不要 commit**。`z-push` 只 push。提交用 `z-commit`。
- **不要 force push**。`--force` / `--force-with-lease` 都不会自动加。用户明示才能用。
- **不要 push 多个分支**。只动当前分支。
- **不要改 user.email / user.name**。若 git 提示 "please tell me who you are"，让用户自己配置。
