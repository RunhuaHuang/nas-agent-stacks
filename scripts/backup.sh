#!/usr/bin/env bash
# 配置级备份：打包各栈目录 + 共享层（~/Agents/config）为带时间戳的 tar 包。
# 只备"配置与会话"（各栈目录本身就小），不含镜像；磁盘空间敏感时优先用本模式。
# 用法: bash backup.sh <备份输出目录> [--stacks "opencode-nas claude-nas ..."]
set -euo pipefail

OUT_DIR="${1:?用法: bash backup.sh <备份输出目录> [--stacks \"opencode-nas claude-nas ...\"]}"
shift || true
STACKS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --stacks) IFS=' ' read -ra STACKS <<< "$2"; shift 2 ;;
        *) echo "未知参数: $1" >&2; exit 1 ;;
    esac
done

HOME_DIR="${HOME:?依赖 HOME 环境变量定位家目录}"
[ ${#STACKS[@]} -eq 0 ] && STACKS=(opencode-nas claude-nas codex-nas kimi-nas dsh-nas)

TS=$(date +%Y%m%d-%H%M%S)
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

log()  { printf '\033[32m[backup]\033[0m %s\n' "$*"; }
warn() { printf '\033[33m[warn]\033[0m %s\n' "$*" >&2; }

DATA_LIST=()
for s in "${STACKS[@]}"; do
    SRC="$HOME_DIR/$s"
    if [ -d "$SRC" ]; then
        DATA_LIST+=("$s")
    else
        warn "跳过不存在的栈目录: $SRC"
    fi
done
[ ${#DATA_LIST[@]} -eq 0 ] && { echo "没有可备份的栈目录" >&2; exit 1; }

log "备份栈: ${DATA_LIST[*]} + 共享层(Agents/config)"
tar -czf "$STAGE/data.tar.gz" -C "$HOME_DIR" \
    --exclude='*/node_modules' \
    "${DATA_LIST[@]}" Agents/config

printf '%s\n' "${DATA_LIST[@]}" > "$STAGE/stacks.txt"
date -Iseconds > "$STAGE/timestamp.txt"
echo "config" > "$STAGE/mode.txt"
( cd "$STAGE" && sha256sum data.tar.gz > manifest.sha256 )

PKG="$OUT_DIR/agent-stacks-backup-$TS-config.tar.gz"
mkdir -p "$OUT_DIR"
tar -czf "$PKG" -C "$STAGE" .
chmod 600 "$PKG"

log "完成: $PKG（$(du -h "$PKG" | cut -f1)）"
warn "备份包含密钥与令牌，离开本机存储前先加密（见 docs/maintenance.md）"
