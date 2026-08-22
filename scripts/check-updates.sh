#!/usr/bin/env bash
# 对比各栈版本文件与 npm registry 最新版。在有 npm 的机器上运行（PC 或任一已部署容器内）。
# 用法: bash scripts/check-updates.sh
set -euo pipefail
cd "$(dirname "$0")/.."

check() {  # check <栈名> <npm包名> <版本文件相对路径>
    local stack="$1" pkg="$2" vf="$3" cur latest
    cur=$(cat "$vf" 2>/dev/null || echo "缺失")
    if latest=$(npm view "$pkg" version 2>/dev/null); then
        if [ "$cur" = "$latest" ]; then
            printf '%-10s %-32s %s（最新）\n' "$stack" "$pkg" "$cur"
        else
            printf '%-10s %-32s %s → 可升级 %s\n' "$stack" "$pkg" "$cur" "$latest"
        fi
    else
        printf '%-10s %-32s %s（registry 查询失败，检查网络）\n' "$stack" "$pkg" "$cur"
    fi
}

check opencode opencode-ai                     stacks/opencode/opencode-version.txt
check claude   @anthropic-ai/claude-code       stacks/claude/claude-version.txt
check codex    @openai/codex                   stacks/codex/codex-version.txt
check kimi     @moonshot-ai/kimi-code          stacks/kimi/kimi-version.txt
check dsh      @deepseek-ai/dsh                stacks/dsh/dsh-version.txt
