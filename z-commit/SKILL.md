---
name: z-commit
description: >
  把当前 working tree 的改动提交到本地 git，不做 push。
  用户说 /z-commit、提交代码、只 commit、帮我提交时使用。
  先看 diff 生成中文 Conventional Commits message，预览并等确认后再 git add -A && git commit。
license: MIT
---

# z-commit — 提交代码（不走 push）

把当前 working tree 的改动提交到本地 git。不做 push。push 用 `z-push`。

## 执行步骤

1. **前置校验**
   - `git rev-parse --is-inside-work-tree`：确认在 git 仓库里。否则直接提示「当前目录不是 git 仓库」。
   - `git status --short`：扫一下改动范围。无任何输出时直接告知「无需要提交的改动」并退出。
   - `git log -1 --oneline`：commit message 可以对照上次提交的写法。

2. **生成 commit message**
   - 读取 `git diff --stat` 和 `git diff --name-status`，按改动类型（feat / fix / chore / docs / refactor / test 等 Conventional Commits）自动分类。
   - 中文标题，格式 `<type>: <中文简述>`。超过 72 字符则换行写 body。
   - body 列出要点（哪些文件、为什么改），不要照搬整段 diff。
   - 不要把密码、API Key、Token 写进 message，也不要提交这类内容。

3. **预览 + 确认**
   - 先把预览给用户看，等明确同意后再执行。`y` / `Y` / `yes` / 回车确认之外一律中止。
   - 预览格式：
     ```
     ── 计划提交 ─────────────────────────────
     分支: <current branch>
     文件:
       M  src/foo.py
       A  src/bar.py
     Commit message:
       ─────────────────────────────────
       feat: 添加 XX 功能

       - 新增 src/bar.py
       - 修改 src/foo.py 配合 XX 逻辑
       ─────────────────────────────────
     ```

4. **执行提交**
   - `git add -A`（用户已同意则把未跟踪文件也带上）
   - 多行 message 用 heredoc 传入 `git commit -F -`，不要把 message 拆成多次 `-m` 丢正文。

5. **结果汇报**
   - 打印 `git log -1 --stat`，再总结一句「已提交 <short SHA>」。

## 不要做的事

- **不要 push**。push 用 `z-push`。
- **不要 amend**。`--amend` 会改写已有提交，需要时用户自己说。
- **不要跳过确认**。message 看起来简单也要先给用户看。
