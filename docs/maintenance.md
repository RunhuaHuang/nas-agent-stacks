# 维护手册：升级、备份、卸载

## 升级某个 Agent

版本全部锁在各栈目录的 `*-version.txt` 里。升级流程：

```bash
# 0.（可选）批量查哪些栈有新版本——在本仓库目录跑（需要 npm 的机器：PC 或任一容器内）
bash scripts/check-updates.sh

# 1. 写入新版本号（以 opencode 为例；各包名见 check-updates.sh 输出）
echo "x.y.z" > ~/opencode-nas/opencode-version.txt

# 2. 重建并重启（配置与会话数据都在挂载卷里，不会丢）
#    版本文件是 COPY 进镜像的，改动后构建缓存从该层自动失效，不要加 --no-cache
#    （加了会连 apt 层全部重编，NAS 上慢一个数量级）
cd ~/opencode-nas && docker compose build && docker compose up -d

# 3. 验证
docker exec opencode opencode --version
```

注意：
- 升级可能改变配置 schema（CLI 大版本尤其如此）。升级后若启动报配置错误，对照该版本官方文档检查配置文件字段，不要凭旧版本记忆改。
- 五个栈相互独立，逐栈升级、逐栈验证，不要一次全升。
- kimi 的 `tui.toml` 里 `auto_install = false` 已禁止容器内自升级，保证"版本由镜像说了算"。

## 备份

`scripts/backup.sh` 对所有栈做配置级备份（config 模式）：打包各栈目录（排除镜像构建上下文以外的重物）+ 共享层 `~/Agents/config`，输出带时间戳和 sha256 清单的 tar 包。

```bash
# 在 NAS 上（脚本先从本仓库传上去）
bash backup.sh ~/backups            # 备份到 ~/backups/
bash backup.sh ~/backups --stacks "opencode-nas claude-nas"   # 只备指定栈
```

建议 cron（每周日凌晨 3 点，保留最近 8 份——按需调整；示例假设脚本放在 `~/backup.sh`）：

```cron
0 3 * * 0 bash ~/backup.sh ~/backups >> ~/backups/backup.log 2>&1 && ls -t ~/backups/*.tar.gz | tail -n +9 | xargs -r rm
```

**备份包含密钥**（git-credentials、各栈 auth/token 文件），离开 NAS 存储（网盘/传回 PC）前先加密：

```bash
openssl enc -aes-256-cbc -pbkdf2 -in <备份包>.tar.gz -out <备份包>.tar.gz.enc
```

恢复 = 解包后把各栈目录放回原位 + `docker compose up -d`。会话历史在各栈 `config/` 目录里，随包一起恢复。

## 日常运维速查

```bash
docker ps                          # 看五个容器是否都在
docker logs --tail 50 <容器名>      # 看日志（已限轮转，不会撑爆盘）
docker exec -it opencode opencode  # 进入各 Agent TUI（或用收尾时装好的别名 oc/cc/cx/km/dshc）
docker stats --no-stream           # 资源占用
```

## 卸载

```bash
# 单栈
cd ~/opencode-nas && docker compose down && cd ~ && rm -rf ~/opencode-nas

# 全部（先和用户逐项确认）
for s in opencode claude codex kimi dsh; do cd ~/$s-nas && docker compose down; done
docker rmi opencode-nas:latest claude-nas:latest codex-nas:latest kimi-nas:latest dsh-nas:latest caddy:2-alpine node:22-bookworm-slim 2>/dev/null
rm -rf ~/opencode-nas ~/claude-nas ~/codex-nas ~/kimi-nas ~/dsh-nas
# ~/Agents 与 ~/workspace 里是用户数据（代码、会话、共享 venv），必须用户明确确认后再删
# git PAT 的落盘文件删了不算完，去 GitHub → Settings → Developer settings 吊销
```
