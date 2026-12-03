---
name: z-commit-push
description: >
  先按 z-commit 的规则提交当前改动，再推送到上游。
  用户说 /z-commit-push、提交并推送、commit 然后 push 时使用。
  已有未推送 commit 时跳过 commit，只 push。绝不 force push。
license: MIT
---

# z-commit-push — 一次性提交并推送

把 `z-commit` 和 `z-push` 合在一次确认里：先生成 message、提交，再推送到上游。

## 执行步骤

1. **本地工作区检查**
   - 不是 git 仓库 → 退出。
   - **先检查未推送的 commit**（`git log @{u}..HEAD` 不为空）→ 跳过 commit，直接提示「已有 N 个本地提交待推送，是否继续推送？」。用户同意则只 push，否则退出。
   - 没有未推送 commit 且 `git status --short` 为空 → 告知「无需要提交的改动」并退出。

2. **生成 commit message + 预览**
   - 与 `z-commit` 同一套：看 `git diff --stat` + `git diff --name-status`，写 Conventional Commits 风格的中文 message。
   - 预览同时显示计划 commit 摘要、push 目标、待推提交数。
   - 不要把密码、API Key、Token 写进 message，也不要提交这类内容。

3. **统一确认**
   - commit 和 push 放在同一段预览里，等用户明确同意后再执行。
   - 预览格式：
     ```
     ── 计划 ─────────────────────────────
     分支: <branch>
     目标: origin/<branch>
     提交消息:
       feat(<scope>): <中文简述>

       <要点>
     上游状态: 已设置 / 首次推送（会 --set-upstream）
     ─────────────────────────────────
     ```

4. **执行**
   - 已有上游：`git add -A`，再用 heredoc 把 message 传给 `git commit -F -`，然后 `git push origin <branch>`。
   - 没有上游：最后一步用 `git push --set-upstream origin <branch>`。

5. **结果汇报**
   - 成功：`git log -1 --stat`，加一句「已提交并推送 <short SHA> 到 origin/<branch>」。
   - commit 成功但 push 失败：保留 commit。告诉用户本地已经提交，可以再跑 `z-push`，并给出远端 stderr 摘要。

## 不要做的事

- **不要 force push**。失败就停下，让用户决定。
- **不要只 add 一部分**。默认 `git add -A`。用户要挑文件时，改走 `z-commit`，由用户指定路径。
- **不要在 commit 里嵌 `Signed-off-by` 等额外标记**，除非用户显式要求。
