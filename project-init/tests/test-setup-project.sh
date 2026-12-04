#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

run_setup() {
    # HOME 指到临时目录：避免 setup 命中真实的 ~/.local/bin/codegraph
    # （那会让测试顺带跑 codegraph init，行为依赖开发机环境）
    HOME="$TMP_DIR/fakehome" PATH=/usr/bin:/bin bash "$ROOT_DIR/scripts/setup-project.sh" "$1"
}

run_setup "$TMP_DIR" >/dev/null

for file in "$TMP_DIR/CLAUDE.md" "$TMP_DIR/AGENTS.md" "$TMP_DIR/.codex/AGENTS.md" "$TMP_DIR/.agents/AGENTS.md"; do
    if grep -q '<!-- TODO' "$file"; then
        echo "Found placeholder TODO in $file" >&2
        exit 1
    fi
done

if [[ ! -f "$TMP_DIR/.gitignore" ]]; then
    echo "Missing .gitignore" >&2
    exit 1
fi

for pattern in '.claude/' '.codex/' '.agents/' '.codegraph/' 'CLAUDE.md' 'AGENTS.md'; do
    if ! grep -Fq "$pattern" "$TMP_DIR/.gitignore"; then
        echo "Missing gitignore pattern: $pattern" >&2
        exit 1
    fi
done
# .agents/ 整体忽略（它是 .claude/ 的镜像），但不要写成细粒度的 .agents/skills/。
if grep -Fq '.agents/skills/' "$TMP_DIR/.gitignore"; then
    echo "FAIL: 不应把 .agents/skills/ 写进 .gitignore" >&2
    exit 1
fi

# ── 生成的 AGENTS.md 必须把规范目录写成小写 .codex/ ────────────────
# Codex 会把产品名幻觉成 `.Codex/`，字面检查会把已初始化项目当成缺失。
if ! grep -q '\.codex/' "$TMP_DIR/AGENTS.md"; then
    echo "FAIL: generated AGENTS.md 未提及小写 .codex/" >&2
    exit 1
fi
if ! grep -q '大小写不敏感' "$TMP_DIR/AGENTS.md"; then
    echo "FAIL: generated AGENTS.md 缺少大小写不敏感检查说明" >&2
    exit 1
fi
if grep -q '检测是否有.Codex/' "$TMP_DIR/AGENTS.md"; then
    echo "FAIL: generated AGENTS.md 把 .Codex/ 当成检查目标" >&2
    exit 1
fi
if ! grep -q '禁止.*\.Codex/' "$TMP_DIR/AGENTS.md"; then
    echo "FAIL: generated AGENTS.md 未标明禁止检查 .Codex/" >&2
    exit 1
fi

# ── AGENTS.md 为主文件 + CLAUDE.md 只写一行 `@AGENTS.md` 指针 ────────
if [[ "$(tr -d '[:space:]' < "$TMP_DIR/CLAUDE.md")" != "@AGENTS.md" ]]; then
    echo "FAIL: CLAUDE.md 不是一行 @AGENTS.md 指针" >&2
    cat "$TMP_DIR/CLAUDE.md" >&2
    exit 1
fi
# 主文件必须自带 Plan 镜像规则（CLAUDE.md 只是指针，装不了规则）
if ! grep -q '## Plan 文件镜像' "$TMP_DIR/AGENTS.md"; then
    echo "FAIL: 主文件 AGENTS.md 缺少 Plan 镜像规则" >&2
    exit 1
fi

# ── 软连接布局检查 ──────────────────────────────────────────────
# 1. .codex/AGENTS.md 必须是软连接指向 ../AGENTS.md
if [[ ! -L "$TMP_DIR/.codex/AGENTS.md" ]]; then
    echo "FAIL: .codex/AGENTS.md 不是软连接" >&2
    exit 1
fi
AGENTS_LINK=$(readlink "$TMP_DIR/.codex/AGENTS.md")
if [[ "$AGENTS_LINK" != "../AGENTS.md" ]]; then
    echo "FAIL: .codex/AGENTS.md 指向 $AGENTS_LINK（应为 ../AGENTS.md）" >&2
    exit 1
fi

# 2. .claude/CLAUDE.md 必须是软连接指向 ../CLAUDE.md
if [[ ! -L "$TMP_DIR/.claude/CLAUDE.md" ]]; then
    echo "FAIL: .claude/CLAUDE.md 不是软连接" >&2
    exit 1
fi
CLAUDE_LINK=$(readlink "$TMP_DIR/.claude/CLAUDE.md")
if [[ "$CLAUDE_LINK" != "../CLAUDE.md" ]]; then
    echo "FAIL: .claude/CLAUDE.md 指向 $CLAUDE_LINK（应为 ../CLAUDE.md）" >&2
    exit 1
fi

# 3. .codex/{rules,skills,commands,plans,progress} 都应该是软连接指向 ../.claude/<sub>
for sub in rules skills commands plans progress; do
    link="$TMP_DIR/.codex/$sub"
    if [[ ! -L "$link" ]]; then
        echo "FAIL: .codex/$sub 不是软连接" >&2
        exit 1
    fi
    target=$(readlink "$link")
    if [[ "$target" != "../.claude/$sub" ]]; then
        echo "FAIL: .codex/$sub 指向 $target（应为 ../.claude/$sub）" >&2
        exit 1
    fi
done

# 3b. .agents/ 是 .claude/ 的镜像：AGENTS.md 入口 + 与 .codex/ 相同的子目录软连接
if [[ ! -L "$TMP_DIR/.agents/AGENTS.md" ]]; then
    echo "FAIL: .agents/AGENTS.md 不是软连接" >&2
    exit 1
fi
AGENTS_DIR_LINK=$(readlink "$TMP_DIR/.agents/AGENTS.md")
if [[ "$AGENTS_DIR_LINK" != "../AGENTS.md" ]]; then
    echo "FAIL: .agents/AGENTS.md 指向 $AGENTS_DIR_LINK（应为 ../AGENTS.md）" >&2
    exit 1
fi
for sub in rules skills commands plans progress; do
    link="$TMP_DIR/.agents/$sub"
    if [[ ! -L "$link" ]]; then
        echo "FAIL: .agents/$sub 不是软连接" >&2
        exit 1
    fi
    target=$(readlink "$link")
    if [[ "$target" != "../.claude/$sub" ]]; then
        echo "FAIL: .agents/$sub 指向 $target（应为 ../.claude/$sub）" >&2
        exit 1
    fi
done

# 4. git 快捷技能是用户级的，setup 不再拷进项目。
for cmd in z-commit z-push z-commit-push; do
    if [[ -e "$TMP_DIR/.claude/commands/$cmd.md" || -e "$TMP_DIR/.claude/skills/$cmd" || -e "$TMP_DIR/.agents/skills/$cmd" ]]; then
        echo "FAIL: setup 仍把 $cmd 装进了项目" >&2
        exit 1
    fi
done

# 5. .claude/memory/MEMORY.md 应被创建为长期记忆索引模板
if [[ ! -f "$TMP_DIR/.claude/memory/MEMORY.md" ]]; then
    echo "FAIL: .claude/memory/MEMORY.md 未创建" >&2
    exit 1
fi
if [[ ! -f "$TMP_DIR/.claude/.project-init-manifest" ]]; then
    echo "FAIL: setup manifest 未创建" >&2
    exit 1
fi
if command -v python3 >/dev/null 2>&1 && python3 - "$TMP_DIR/.claude/settings.local.json" <<'PY'
import json, sys
allow = set(json.load(open(sys.argv[1]))['permissions']['allow'])
for forbidden in ('Bash(curl:*)', 'Bash(git:*)', 'Read(*)', 'Edit(*)', 'Write(*)', 'WebFetch(*)', 'WebSearch(*)'):
    if forbidden in allow:
        raise SystemExit(f'unsafe default permission: {forbidden}')
PY
then
    :
fi
if ! grep -q "^## 索引$" "$TMP_DIR/.claude/memory/MEMORY.md"; then
    echo "FAIL: .claude/memory/MEMORY.md 缺少 '## 索引' 段" >&2
    exit 1
fi

# 6. additive：第二次跑 setup 不应破坏既有软连接 / MEMORY.md
run_setup "$TMP_DIR" >/dev/null
if [[ ! -L "$TMP_DIR/.codex/AGENTS.md" || "$(readlink "$TMP_DIR/.codex/AGENTS.md")" != "../AGENTS.md" ]]; then
    echo "FAIL: 第二次 setup 破坏了 .codex/AGENTS.md 软连接" >&2
    exit 1
fi
if [[ ! -L "$TMP_DIR/.agents/AGENTS.md" || "$(readlink "$TMP_DIR/.agents/AGENTS.md")" != "../AGENTS.md" ]]; then
    echo "FAIL: 第二次 setup 破坏了 .agents/AGENTS.md 软连接" >&2
    exit 1
fi
if [[ ! -f "$TMP_DIR/.claude/memory/MEMORY.md" ]]; then
    echo "FAIL: 第二次 setup 破坏了 .claude/memory/MEMORY.md" >&2
    exit 1
fi

# ── 大小写变体用例：用户已有 `.Codex/` `.CLAUDE/` `.Agents/`（非规范小写）──
# setup 应该复用它们，而不是在旁边再创建 `.codex/` `.claude/` `.agents/` 平行副本。
CASE_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR" "$CASE_DIR"' EXIT
mkdir -p "$CASE_DIR/.Codex" "$CASE_DIR/.CLAUDE" "$CASE_DIR/.Agents"

run_setup "$CASE_DIR" >/dev/null

# 1. 不能出现平行的 `.codex/` `.claude/` `.agents/` 副本
#    用目录列表做大小写精确比对：macOS 默认文件系统大小写不敏感，
#    `[[ -d "$CASE_DIR/.codex" ]]` 会把用户的 `.Codex` 也算成命中。
if ls -a "$CASE_DIR" | grep -Fxq '.codex' || ls -a "$CASE_DIR" | grep -Fxq '.claude' || ls -a "$CASE_DIR" | grep -Fxq '.agents'; then
    echo "FAIL: setup 在用户已有的 .Codex/.CLAUDE/.Agents 旁边又创建了平行副本" >&2
    ls -la "$CASE_DIR" >&2
    exit 1
fi

# 2. 既有 .Codex/.CLAUDE/.Agents 必须被复用并填进内容
if [[ ! -f "$CASE_DIR/.Codex/AGENTS.md" ]]; then
    echo "FAIL: setup 未在用户已有的 .Codex/ 里写入 AGENTS.md" >&2
    exit 1
fi
if [[ ! -L "$CASE_DIR/.Agents/AGENTS.md" ]]; then
    echo "FAIL: setup 未在用户已有的 .Agents/ 里建立 AGENTS.md 软连接" >&2
    exit 1
fi
if [[ "$(readlink "$CASE_DIR/.Agents/AGENTS.md")" != "../AGENTS.md" ]]; then
    echo "FAIL: .Agents/AGENTS.md 指向 $(readlink "$CASE_DIR/.Agents/AGENTS.md")（应为 ../AGENTS.md）" >&2
    exit 1
fi
if [[ ! -L "$CASE_DIR/.Agents/skills" || "$(readlink "$CASE_DIR/.Agents/skills")" != "../.CLAUDE/skills" ]]; then
    echo "FAIL: .Agents/skills 不是指向 ../.CLAUDE/skills 的软连接" >&2
    exit 1
fi
if [[ ! -f "$CASE_DIR/.CLAUDE/settings.local.json" ]]; then
    echo "FAIL: setup 未在用户已有的 .CLAUDE/ 里写入 settings.local.json" >&2
    exit 1
fi

# 3. settings.local.json 里的 plansDirectory 必须与实际目录大小写一致
if command -v python3 >/dev/null 2>&1; then
    PLANS_DIR=$(python3 -c "import json; print(json.load(open('$CASE_DIR/.CLAUDE/settings.local.json'))['plansDirectory'])")
    if [[ "$PLANS_DIR" != ".CLAUDE/plans" ]]; then
        echo "FAIL: settings.local.json plansDirectory=$PLANS_DIR（应为 .CLAUDE/plans 与实际目录大小写一致）" >&2
        exit 1
    fi
fi

# 4. teardown 应能识别变体并清理
if ! bash "$ROOT_DIR/scripts/teardown-project.sh" "$CASE_DIR" --dry-run >/dev/null 2>&1; then
    echo "FAIL: teardown --dry-run 异常退出" >&2
    exit 1
fi

# 5. teardown --yes 应清理 setup 产物，同时默认保留 settings.local.json
PATH=/usr/bin:/bin bash "$ROOT_DIR/scripts/teardown-project.sh" "$CASE_DIR" --yes >/dev/null 2>&1
if [[ ! -f "$CASE_DIR/.CLAUDE/settings.local.json" ]]; then
    echo "FAIL: teardown 默认误删了 settings.local.json" >&2
    exit 1
fi
if [[ -e "$CASE_DIR/.Codex" ]]; then
    echo "FAIL: teardown 未清理变体 .Codex 产物" >&2
    exit 1
fi
if [[ -e "$CASE_DIR/.Agents" ]]; then
    echo "FAIL: teardown 未清理变体 .Agents 产物" >&2
    exit 1
fi
rm -rf "$CASE_DIR"

# ── detector / auto-init on a source-only project ───────────────────────
DETECT_DIR="$(mktemp -d)"
for file in a.py b.py c.py d.py e.py; do touch "$DETECT_DIR/$file"; done
if [[ "$(PATH=/usr/bin:/bin bash "$ROOT_DIR/scripts/detect-code-project.sh" "$DETECT_DIR")" != "CODE_PROJECT" ]]; then
    echo "FAIL: source-only project detection failed" >&2
    exit 1
fi
if ! PATH=/usr/bin:/bin bash "$ROOT_DIR/scripts/auto-init.sh" "$DETECT_DIR" >/dev/null; then
    echo "FAIL: auto-init failed for source-only project" >&2
    exit 1
fi
if [[ ! -f "$DETECT_DIR/.claude/.init-done" ]]; then
    echo "FAIL: auto-init did not create initialization marker" >&2
    exit 1
fi
for cmd in z-commit z-push z-commit-push; do
    if [[ -e "$DETECT_DIR/.claude/commands/$cmd.md" || -e "$DETECT_DIR/.codex/skills/$cmd" ]]; then
        echo "FAIL: auto-init 仍把 $cmd 装进了项目" >&2
        exit 1
    fi
done
# .init-done 已在时 hook 直接跳过，不再补装技能，也不新建 .codex。
AGENTS_ONLY="$(mktemp -d)"
mkdir -p "$AGENTS_ONLY/.claude"
date -u +"%Y-%m-%dT%H:%M:%SZ" > "$AGENTS_ONLY/.claude/.init-done"
if ! PATH=/usr/bin:/bin bash "$ROOT_DIR/scripts/auto-init.sh" "$AGENTS_ONLY" >/dev/null; then
    echo "FAIL: 已有 .init-done 时 auto-init 不应失败" >&2
    rm -rf "$AGENTS_ONLY"
    exit 1
fi
if [[ -d "$AGENTS_ONLY/.codex" || -L "$AGENTS_ONLY/.codex" ]]; then
    echo "FAIL: 已有 .init-done 时 auto-init 不应新建 .codex" >&2
    rm -rf "$AGENTS_ONLY"
    exit 1
fi
rm -rf "$DETECT_DIR" "$AGENTS_ONLY"

# ── teardown must preserve pre-existing shared directories ─────────────
SAFE_DIR="$(mktemp -d)"
mkdir -p "$SAFE_DIR/.claude" "$SAFE_DIR/.codex" "$SAFE_DIR/.agents" "$SAFE_DIR/.codegraph"
printf user > "$SAFE_DIR/.claude/keep.txt"
printf user > "$SAFE_DIR/.codex/keep.txt"
printf user > "$SAFE_DIR/.agents/keep.txt"
printf user > "$SAFE_DIR/.codegraph/keep.txt"
PATH=/usr/bin:/bin bash "$ROOT_DIR/scripts/teardown-project.sh" "$SAFE_DIR" --yes >/dev/null
for file in "$SAFE_DIR/.claude/keep.txt" "$SAFE_DIR/.codex/keep.txt" "$SAFE_DIR/.agents/keep.txt" "$SAFE_DIR/.codegraph/keep.txt"; do
    if [[ ! -f "$file" ]]; then
        echo "FAIL: teardown 删除了用户文件 $file" >&2
        exit 1
    fi
done
rm -rf "$SAFE_DIR"

# ── teardown 必须清掉 .agents/ 镜像目录（软连接 + 目录本身）─────────────
CLEAN_DIR="$(mktemp -d)"
run_setup "$CLEAN_DIR" >/dev/null
if [[ ! -L "$CLEAN_DIR/.agents/AGENTS.md" ]]; then
    echo "FAIL: setup 未创建 .agents/AGENTS.md 软连接" >&2
    exit 1
fi
PATH=/usr/bin:/bin bash "$ROOT_DIR/scripts/teardown-project.sh" "$CLEAN_DIR" --yes >/dev/null 2>&1
if [[ -e "$CLEAN_DIR/.agents" || -L "$CLEAN_DIR/.agents" ]]; then
    echo "FAIL: teardown 未清理 .agents/ 镜像目录" >&2
    ls -la "$CLEAN_DIR" >&2
    exit 1
fi
# 指针形态的 CLAUDE.md 是 project-init 产物 → teardown 应清掉
if [[ -f "$CLEAN_DIR/CLAUDE.md" ]]; then
    echo "FAIL: teardown 未清理指针文件 CLAUDE.md" >&2
    exit 1
fi
rm -rf "$CLEAN_DIR"

# ── CLAUDE.md → AGENTS.md 同步 ──────────────────────────────────────────
# 用户已有真实 CLAUDE.md 时，AGENTS.md 应由它镜像生成（Codex 侧适配），
# 而不是 project-init 的英文占位模板 —— 两份文件各写一遍必然漂移。
MIRROR_DIR="$(mktemp -d)"
REFRESH_DIR=""
trap 'rm -rf "$TMP_DIR" "$CASE_DIR" "$MIRROR_DIR" ${REFRESH_DIR:+"$REFRESH_DIR"}' EXIT
cat > "$MIRROR_DIR/CLAUDE.md" <<'MIRROR_EOF'
# CLAUDE.md

**会话开始之前：**

- 检测项目根是否有 `.claude/` 或 `.codex/`（大小写不敏感）。

写代码一定要写注释⚠️

禁止将含有密码、API Key、Token 的代码提交到 Git

## Plan 文件镜像（重要）

harness 默认把 plan 写到 `~/.claude/plans/<session>.md`。
每次调用 `ExitPlanMode` 之前必须先执行镜像步骤。

<!-- CODEGRAPH_START -->

## CodeGraph

用 `codegraph explore` 查代码。
<!-- CODEGRAPH_END -->
MIRROR_EOF

run_setup "$MIRROR_DIR" >/dev/null

# 1. CLAUDE.md 的项目约定必须同步到 AGENTS.md
if ! grep -qF '写代码一定要写注释' "$MIRROR_DIR/AGENTS.md"; then
    echo "FAIL: AGENTS.md 没有同步 CLAUDE.md 的项目约定" >&2
    exit 1
fi
if ! grep -qF '禁止将含有密码、API Key、Token 的代码提交到 Git' "$MIRROR_DIR/AGENTS.md"; then
    echo "FAIL: AGENTS.md 没有同步 CLAUDE.md 的密钥禁令" >&2
    exit 1
fi

# 2. Claude 专属内容必须剔除
if grep -qF 'ExitPlanMode' "$MIRROR_DIR/AGENTS.md"; then
    echo "FAIL: AGENTS.md 残留 Claude 专属的 ExitPlanMode" >&2
    exit 1
fi

# 3. Plan 镜像规则整段换成 Codex 措辞
if ! grep -qF '每次退出 plan 模式之前' "$MIRROR_DIR/AGENTS.md"; then
    echo "FAIL: AGENTS.md 的 Plan 镜像规则没有换成 Codex 措辞" >&2
    exit 1
fi

# 4. CodeGraph 段落要保留
if ! grep -qF '<!-- CODEGRAPH_START -->' "$MIRROR_DIR/AGENTS.md"; then
    echo "FAIL: AGENTS.md 丢失了 CodeGraph 段落" >&2
    exit 1
fi

# 5. 不能残留英文占位模板
if grep -qF 'Describe the repository purpose' "$MIRROR_DIR/AGENTS.md"; then
    echo "FAIL: AGENTS.md 仍是英文占位模板" >&2
    exit 1
fi

# 6. CLAUDE.md 收敛成一行指针（内容已搬进主文件 AGENTS.md）
if [[ "$(tr -d '[:space:]' < "$MIRROR_DIR/CLAUDE.md")" != "@AGENTS.md" ]]; then
    echo "FAIL: CLAUDE.md 没有收敛成 @AGENTS.md 指针" >&2
    cat "$MIRROR_DIR/CLAUDE.md" >&2
    exit 1
fi

# 7. teardown 不得删掉已同步（= 用户内容）的 AGENTS.md
bash "$ROOT_DIR/scripts/teardown-project.sh" "$MIRROR_DIR" </dev/null >/dev/null 2>&1 || true
if [[ ! -f "$MIRROR_DIR/AGENTS.md" ]]; then
    echo "FAIL: teardown 删除了已同步的 AGENTS.md" >&2
    exit 1
fi
rm -rf "$MIRROR_DIR"

# ── AGENTS.md 仍是模板时，重跑 setup 应从 CLAUDE.md 刷新 ────────────────
REFRESH_DIR="$(mktemp -d)"
run_setup "$REFRESH_DIR" >/dev/null
if ! grep -qF 'Describe the repository purpose and the main workflows for contributors.' "$REFRESH_DIR/AGENTS.md"; then
    echo "FAIL: 没有 CLAUDE.md 时 AGENTS.md 应回退到 project-init 模板" >&2
    exit 1
fi
cat > "$REFRESH_DIR/CLAUDE.md" <<'REFRESH_EOF'
# CLAUDE.md

项目约定：写代码一定要写注释⚠️
REFRESH_EOF
# 第二次跑：没有新文件可建 → 走「已完全初始化」的早退分支，仍必须同步 AGENTS.md
REFRESH_OUT=$(run_setup "$REFRESH_DIR" 2>&1)
if ! printf '%s' "$REFRESH_OUT" | grep -qF '[SYNC] AGENTS.md'; then
    echo "FAIL: 已初始化项目重跑 setup 没有触发 AGENTS.md 同步" >&2
    exit 1
fi
if ! grep -qF '写代码一定要写注释' "$REFRESH_DIR/AGENTS.md"; then
    echo "FAIL: AGENTS.md 仍是模板时没有从 CLAUDE.md 刷新" >&2
    exit 1
fi
if grep -qF 'Describe the repository purpose' "$REFRESH_DIR/AGENTS.md"; then
    echo "FAIL: 刷新后 AGENTS.md 仍残留模板占位" >&2
    exit 1
fi
# 刷新后 CLAUDE.md 应收敛成指针
if [[ "$(tr -d '[:space:]' < "$REFRESH_DIR/CLAUDE.md")" != "@AGENTS.md" ]]; then
    echo "FAIL: 刷新后 CLAUDE.md 没有收敛成 @AGENTS.md 指针" >&2
    exit 1
fi
rm -rf "$REFRESH_DIR"

# ── 存量项目：AGENTS.md 是独立主文件 + CLAUDE.md 是手写内容 ──────────
# CLAUDE.md 的独有内容必须先并入 AGENTS.md，再收敛成指针 —— 不能丢内容。
MERGE_DIR="$(mktemp -d)"
printf '# AGENTS.md\n\n主文件里已有的约定：只保留一份。\n' > "$MERGE_DIR/AGENTS.md"
printf '# CLAUDE.md\n\nCLAUDE.md 里独有的约定：必须并进主文件。\n' > "$MERGE_DIR/CLAUDE.md"
run_setup "$MERGE_DIR" >/dev/null
if ! grep -qF 'CLAUDE.md 里独有的约定：必须并进主文件。' "$MERGE_DIR/AGENTS.md"; then
    echo "FAIL: CLAUDE.md 的独有内容没有并入 AGENTS.md" >&2
    exit 1
fi
if [[ "$(tr -d '[:space:]' < "$MERGE_DIR/CLAUDE.md")" != "@AGENTS.md" ]]; then
    echo "FAIL: CLAUDE.md 没有收敛成 @AGENTS.md 指针" >&2
    exit 1
fi
# 重跑不应重复合并
MERGE_BEFORE="$(cat "$MERGE_DIR/AGENTS.md")"
run_setup "$MERGE_DIR" >/dev/null
if [[ "$(cat "$MERGE_DIR/AGENTS.md")" != "$MERGE_BEFORE" ]]; then
    echo "FAIL: 第二次 setup 重复合并 / 改动了主文件 AGENTS.md" >&2
    exit 1
fi
rm -rf "$MERGE_DIR"

# ── 旧版 project-init 占位 CLAUDE.md → 直接指针化，不做无意义合并 ─────
# 占位模板的内容与新的主文件模板等价，合并进去只会产生重复段落。
LEGACY_DIR="$(mktemp -d)"
printf '# CLAUDE.md\n\n<!-- project-init: placeholder -->\n\nThis file provides working guidance for Claude Code when contributing to this repository.\n\n## Project Overview\n\n- Describe the repository purpose and primary user workflow.\n' > "$LEGACY_DIR/CLAUDE.md"
run_setup "$LEGACY_DIR" >/dev/null
if [[ "$(tr -d '[:space:]' < "$LEGACY_DIR/CLAUDE.md")" != "@AGENTS.md" ]]; then
    echo "FAIL: 旧占位 CLAUDE.md 没有收敛成 @AGENTS.md 指针" >&2
    exit 1
fi
if grep -qF 'Describe the repository purpose and primary user workflow.' "$LEGACY_DIR/AGENTS.md"; then
    echo "FAIL: 旧占位模板被并进了主文件 AGENTS.md" >&2
    exit 1
fi
rm -rf "$LEGACY_DIR"

# ── teardown 剥离 .gitignore 块：多段同名块都要清干净 ───────────────────
GITIGNORE_DIR="$(mktemp -d)"
# .gitignore 必须在 setup 之前就存在（否则 setup 会把它写进 manifest，
# teardown 直接删整个文件，就测不到「剥离」这条路径了）。
# 前两行是用户自己的忽略项 —— 剥离时必须原样保留。
printf '%s\n' 'node_modules/' '.claude/' '# project-init generated local agent files' '.claude/' '.codex/' '.codegraph/' '' '# project-init generated local agent files' 'CLAUDE.md' 'AGENTS.md' > "$GITIGNORE_DIR/.gitignore"
run_setup "$GITIGNORE_DIR" >/dev/null
bash "$ROOT_DIR/scripts/teardown-project.sh" "$GITIGNORE_DIR" --yes >/dev/null 2>&1
if grep -qF 'project-init generated local agent files' "$GITIGNORE_DIR/.gitignore"; then
    echo "FAIL: teardown 没剥掉 .gitignore 里的 project-init 块" >&2
    exit 1
fi
if grep -qFxq 'AGENTS.md' "$GITIGNORE_DIR/.gitignore" || grep -qFxq 'CLAUDE.md' "$GITIGNORE_DIR/.gitignore"; then
    echo "FAIL: teardown 剥离后仍残留 CLAUDE.md / AGENTS.md 条目" >&2
    exit 1
fi
if ! grep -qFxq 'node_modules/' "$GITIGNORE_DIR/.gitignore"; then
    echo "FAIL: teardown 剥离时误删了用户自己的忽略项" >&2
    exit 1
fi
CLAUDE_IGNORE_COUNT=$(grep -cFx '.claude/' "$GITIGNORE_DIR/.gitignore" || true)
if [[ "$CLAUDE_IGNORE_COUNT" -ne 1 ]]; then
    echo "FAIL: teardown 剥离时误删了用户自己的 .claude/ 忽略项" >&2
    exit 1
fi
rm -rf "$GITIGNORE_DIR"

# ── setup 补 .gitignore 缺失条目时不得新起同名块 ───────────────────────
MERGE_DIR="$(mktemp -d)"
printf '%s\n' 'node_modules/' '# project-init generated local agent files' '.claude/' '.codex/' '.codegraph/' > "$MERGE_DIR/.gitignore"
run_setup "$MERGE_DIR" >/dev/null
BLOCK_COUNT=$(grep -cFx '# project-init generated local agent files' "$MERGE_DIR/.gitignore" || true)
if [[ "$BLOCK_COUNT" -ne 1 ]]; then
    echo "FAIL: setup 补缺失条目时新起了第 ${BLOCK_COUNT} 个 project-init 块" >&2
    exit 1
fi
for entry in 'CLAUDE.md' 'AGENTS.md' '.claude/' '.codex/' '.agents/' '.codegraph/'; do
    if ! grep -Fxq "$entry" "$MERGE_DIR/.gitignore"; then
        echo "FAIL: setup 后 .gitignore 缺少条目 $entry" >&2
        exit 1
    fi
done
if ! grep -Fxq 'node_modules/' "$MERGE_DIR/.gitignore"; then
    echo "FAIL: setup 改动了用户自己的 .gitignore 条目" >&2
    exit 1
fi
rm -rf "$MERGE_DIR"

# ── teardown 不得整份删掉含用户内容的 .gitignore ─────────────────────────
# 旧判据「文件 ≤ 7 行即认为是 setup 建的」会误删用户自己的忽略项
# （例：用户原本只有 `node_modules/` 一行，setup 补完条目后刚好 ≤ 7 行）。
KEEP_DIR="$(mktemp -d)"
printf 'node_modules/\n' > "$KEEP_DIR/.gitignore"
run_setup "$KEEP_DIR" >/dev/null
bash "$ROOT_DIR/scripts/teardown-project.sh" "$KEEP_DIR" --yes >/dev/null 2>&1
if [[ ! -f "$KEEP_DIR/.gitignore" ]]; then
    echo "FAIL: teardown 整份删掉了含用户内容的 .gitignore" >&2
    exit 1
fi
if ! grep -Fxq 'node_modules/' "$KEEP_DIR/.gitignore"; then
    echo "FAIL: teardown 删掉了用户自己的 .gitignore 条目" >&2
    exit 1
fi
if grep -qFxq 'AGENTS.md' "$KEEP_DIR/.gitignore"; then
    echo "FAIL: teardown 没剥掉 .gitignore 里的 project-init 条目" >&2
    exit 1
fi
if grep -qFxq '.agents/skills/z-commit/' "$KEEP_DIR/.gitignore"; then
    echo "FAIL: teardown 没剥掉 Codex skill 的 gitignore 条目" >&2
    exit 1
fi
rm -rf "$KEEP_DIR"

echo "setup-project regression checks passed (incl. case-variant reuse + CLAUDE→AGENTS sync)"
