#!/usr/bin/env bash
# 查询五个 CLI 的当前最新版本。首次部署前在部署机（本仓库目录）运行：
#   bash scripts/latest-versions.sh           # 只查看
#   bash scripts/latest-versions.sh --write   # 查看并写入各栈版本文件（推荐，部署默认动作）
# 原则：装最新、装完锁——版本文件记录部署时刻的版本，之后不再漂移。
# registry 自动选择：默认 npmjs，3 秒不可达切 npmmirror。
set -euo pipefail
cd "$(dirname "$0")/.."

REG="${NPM_REGISTRY:-https://registry.npmjs.org}"
if ! curl -s -m 3 -o /dev/null "$REG/opencode-ai"; then
    REG="https://registry.npmmirror.com"
    echo "[info] npmjs 不可达，改用 $REG" >&2
fi

fetch() {  # fetch <npm包名> → 输出版本号（无 python 依赖的解析）
    curl -s -m 10 "$REG/$1/latest" \
        | grep -oE '"version"[[:space:]]*:[[:space:]]*"[^"]+"' | head -1 \
        | sed 's/.*"\([0-9][^"]*\)"$/\1/'
}

# 栈名:npm包名:版本文件
ITEMS=(
    "opencode:opencode-ai:stacks/opencode/opencode-version.txt"
    "claude:@anthropic-ai/claude-code:stacks/claude/claude-version.txt"
    "codex:@openai/codex:stacks/codex/codex-version.txt"
    "kimi:@moonshot-ai/kimi-code:stacks/kimi/kimi-version.txt"
    "dsh:@deepseek-ai/dsh:stacks/dsh/dsh-version.txt"
)

WRITE="${1:-}"
FAILED=0
for item in "${ITEMS[@]}"; do
    IFS=':' read -r stack pkg vf <<< "$item"
    ver=$(fetch "$pkg")
    if [ -z "$ver" ]; then
        echo "[warn] $stack($pkg) 版本查询失败，保留 $vf 现值（$(cat "$vf" 2>/dev/null || echo 缺失)）"
        FAILED=1; continue
    fi
    if [ "$WRITE" = "--write" ]; then
        printf '%s\n' "$ver" > "$vf"
        echo "$stack  $ver  → 已写入 $vf"
    else
        echo "$stack  $ver（当前文件: $(cat "$vf" 2>/dev/null || echo 缺失)）"
    fi
done
[ "$FAILED" -eq 0 ] || exit 1
