#!/usr/bin/env bash
# 布局初始化：创建共享目录三件套，部署通用 AGENTS.md 与 git 配置骨架。
# 用法: bash init-layout.sh <NAS_HOME> [<git用户名> <git邮箱>]
# 幂等：已有内容不覆盖；gitconfig 仅在不存在时生成。
set -euo pipefail

HOME_DIR="${1:?用法: bash init-layout.sh <NAS_HOME> [<git用户名> <git邮箱>]}"
GIT_NAME="${2:-{{GIT_NAME}}}"
GIT_EMAIL="${3:-{{GIT_EMAIL}}}"
SRC_DIR="$(cd "$(dirname "$0")" && pwd)"

log()  { printf '\033[32m[init]\033[0m %s\n' "$*"; }
warn() { printf '\033[33m[warn]\033[0m %s\n' "$*" >&2; }

mkdir -p "$HOME_DIR/Agents/config" "$HOME_DIR/Agents/projects" "$HOME_DIR/workspace"
log "目录三件套就绪: $HOME_DIR/Agents/{config,projects} $HOME_DIR/workspace"

deploy() {  # deploy <源> <目标> <说明>
    if [ -e "$2" ]; then
        warn "$2 已存在，未覆盖（$3）"
    else
        cp "$1" "$2"
        chmod "${4:-644}" "$2"
        log "已部署 $2（$3）"
    fi
}

deploy "$SRC_DIR/AGENTS.md" "$HOME_DIR/Agents/config/AGENTS.md" "共享 Agent 规范"

if [ ! -e "$HOME_DIR/Agents/config/gitconfig" ]; then
    cat > "$HOME_DIR/Agents/config/gitconfig" <<EOF
[user]
    name = $GIT_NAME
    email = $GIT_EMAIL
[init]
    defaultBranch = main
[credential]
    helper = store
[http]
    postBuffer = 524288000
EOF
    log "已生成 $HOME_DIR/Agents/config/gitconfig（git 用户: $GIT_NAME）"
else
    warn "gitconfig 已存在，未覆盖"
fi

if [ ! -e "$HOME_DIR/Agents/config/git-credentials" ]; then
    printf 'https://%s:{{GIT_PAT}}@github.com\n' "$GIT_NAME" > "$HOME_DIR/Agents/config/git-credentials"
    chmod 600 "$HOME_DIR/Agents/config/git-credentials"
    warn "git-credentials 已生成骨架（600），PAT 占位符待替换；gitconfig 若非本脚本生成，请自行确认 credential.helper=store"
else
    warn "git-credentials 已存在，未覆盖"
fi

log "完成。下一步：向 git-credentials 写入真实 PAT（chmod 600），然后开始逐栈部署。"
