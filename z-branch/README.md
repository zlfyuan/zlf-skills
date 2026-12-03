# z-branch

从当前 `HEAD` 新建本地分支并切过去。分支名只能是 `<type>/<slug>`，例如 `feat/add-login`、`fix/order-amount`。完整 type 列表见 [`SKILL.md`](./SKILL.md)。

和 [`project-init`](../project-init/) 同级的用户级技能。装到 `~/.claude/skills/z-branch`、`~/.codex/skills/z-branch` 后，在任意仓库里用 `/z-branch` 或「新建分支」触发。

提交用 [`z-commit`](../z-commit/)，推送用 [`z-push`](../z-push/)。
