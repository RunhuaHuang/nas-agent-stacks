# 部署 Runbook

按阶段顺序执行。前提：5 个问题已问完、确认单已获用户确认。下文 `<NAS_HOME>` 指用户的家目录，`<栈名>` 为 `opencode|claude|codex|kimi|dsh` 之一，栈目录统一叫 `<栈名>-nas`。

## 阶段 0：环境探测（在 NAS 上执行）

```bash
# 通过 ssh 执行；每条失败都要停下来向用户报告，不要猜
docker version && docker compose version   # Docker ≥ 20.10，Compose v2
uname -m                                    # x86_64 / aarch64（模板均支持；dsh/kimi 原生依赖会在目标架构现场编译，arm64 构建较慢属正常）
df -h "$HOME"                               # 剩余空间：每栈预留 1.5GB，装 claude 可选组件（Chromium）再 +1.5GB
free -m                                     # 常驻内存预算：每栈 200~400MB；总可用 <2GB 时提醒用户减栈
whoami && echo "$HOME"                      # → {{NAS_USER}} / {{NAS_HOME}}
ip -4 addr show | grep inet                 # → {{LAN_IP}}（取局域网网卡地址）
ss -tlnp | grep -E '58080|3080|3443'        # 端口占用检查；冲突则与用户商定新端口并同步改 compose
docker ps -a --format '{{.Names}}'          # 已有同名容器（opencode/claude/codex/kimi/dsh/dsh-tls）要先处理
```

网络探测（决定 npm 源 build 参数）：

```bash
curl -sI -m 5 https://registry.npmjs.org >/dev/null && echo NPM=official || echo NPM=mirror
# NPM=official → build 时 --build-arg NPM_REGISTRY=https://registry.npmjs.org（默认值，可省）
# NPM=mirror   → --build-arg NPM_REGISTRY=https://registry.npmmirror.com
# 注意：基础镜像 node:22-bookworm-slim 与 ghcr.io 的 uv 镜像也要能拉取；拉取超时的 NAS 需先配 Docker 镜像加速（让用户在 Docker daemon 配置 registry-mirrors，这属于用户侧操作）
```

## 阶段 1：布局初始化

一次即可，所有栈共享。把本仓库 `shared/` 下的两个文件传到 NAS 后执行：

```bash
bash init-layout.sh "$HOME" "<git用户名>" "<git邮箱>"
```

（不带后两个参数执行的话，生成的 gitconfig 里会留下 `{{GIT_NAME}}` 占位符，记得回来补替换。）

脚本做四件事（幂等，重复执行不覆盖已有内容）：
1. 创建三件套目录：`~/Agents/config`、`~/Agents/projects`、`~/workspace`；
2. 部署通用版 `AGENTS.md` 到 `~/Agents/config/AGENTS.md`；
3. 生成 `~/Agents/config/gitconfig`（替换 `{{GIT_NAME}}`/`{{GIT_EMAIL}}`）和空的 `git-credentials`（稍后填 PAT）。

然后写 git 凭据（PAT 只落在这里，600 权限）：

```bash
printf 'https://<git用户名>:<真实PAT>@github.com\n' > ~/Agents/config/git-credentials
chmod 600 ~/Agents/config/git-credentials
```

外网访问模式（问题 4 选 B）在此安装 Tailscale：

```bash
curl -fsSL https://tailscale.com/install.sh | sh
tailscale up        # 让用户在弹出的链接里完成账号授权
tailscale ip -4     # → {{TS_IP}}
tailscale status    # → {{TS_DOMAIN}}（形如 xxx.tailxxxx.ts.net）
```

## 阶段 2：逐栈部署

**先取最新版（默认动作，一次性做）**：在部署机（本仓库所在目录）执行：

```bash
bash scripts/latest-versions.sh --write
```

五个栈的版本文件会被写为各 CLI 当前最新版（原则：**装最新、装完锁**——版本文件记录部署时刻的版本，之后不再漂移）。查询失败时保留预置版本并向用户说明。

> 注意：最新版 CLI 偶尔会改配置 schema。装完后若某栈启动报配置字段错误，按报错信息对照该版本官方文档调整对应配置文件（AGENTS.md 红线 3），不要照旧版本记忆改。

然后对每个用户选定的栈，执行同一套循环：

```bash
# 1) 拷贝模板到 NAS（scp/rsync 本仓库 stacks/<栈名>/ → <NAS_HOME>/<栈名>-nas/）
# 2) 替换占位符（sed -i 's|{{LAN_IP}}|…|g' …，各栈 README 列出全部占位符）
# 3) 校验：grep -r '{{' <栈目录> 必须无输出；JSON/YAML/TOML 按 AGENTS.md 的命令做语法校验；
#    替换过占位符的 compose 再跑 docker compose config -q 静态验证渲染结果
# 4) 构建：
cd <NAS_HOME>/<栈名>-nas && docker compose build --build-arg NPM_REGISTRY=<探测结果>
# 5) 启动：
docker compose up -d
# 6) 验证：见各栈 README 的"验证"一节——优先用非交互冒烟命令（一条消息拿到模型回复即算通），
#    命令不可用或需要交互授权时再进 TUI 人工复核
```

逐栈注意事项（细节看各栈 README）：

- **opencode**：`.env` 写入 `MODEL_BASE_URL`/`MODEL_API_KEY` 后 `chmod 600 .env`；
- **claude**：`settings.json` 填通道环境变量；自定义渠道时按三槽映射填三个模型名；
- **codex**：`config.toml` 填 `base_url` 与模型名，`auth.json` 填 key 后 `chmod 600 config/auth.json`；构建前再确认一次渠道支持 responses 协议；
- **kimi**：`config.toml` 填通道后 `chmod 600 config/config.toml`；随机生成 `server.token`（`openssl rand -hex 16`）并在收尾时告知用户（WebUI 登录用）；
- **dsh**：先跑 `bash gen-cert.sh`（生成 `tls/cert.pem`/`key.pem`，SAN 含 LAN 与 Tailscale IP）；compose 里 `--trusted-host` 按外网模式增删；启动后 `dsh` 与 `dsh-tls` 两个容器都要 healthy。

每栈完成后立即验证，失败处理：保留报错 → 检查是否踩了 `docs/pitfalls.md` 里的已知坑 → 修复重试一次 → 仍失败则 `docker compose down` 回滚该栈并向用户报告。

## 阶段 3：收尾

1. **共享 venv 初始化**（任一已启动的容器内执行一次，所有容器经 `/workspace` 挂载共享）：

```bash
docker exec <任一栈容器> uv venv /workspace/.venvs-shared --python 3.13
docker exec <任一栈容器> uv pip install --python /workspace/.venvs-shared/bin/python requests rich
```

2. **宿主机快捷命令**（可选，问用户要不要；写入 NAS 上的 `~/.bashrc`）：

```bash
alias oc='docker exec -it opencode opencode'
alias cc='docker exec -it claude claude'
alias cx='docker exec -it codex codex'
alias km='docker exec -it kimi kimi'
alias dshc='docker exec -it dsh dsh'
```

3. **向用户交付**：
   - 各 Agent 进入方式（exec 别名 / WebUI 地址：`http://{{LAN_IP}}:58080`、`https://{{LAN_IP}}:3443`，dsh 首次访问自签证书需点"继续前往"）；
   - kimi WebUI 的 token（阶段 2 生成的 `server.token` 内容）；
   - 项目代码放 `~/Agents/projects`，容器内路径 `/projects`；
   - 升级/备份方式照 `docs/maintenance.md` 给出速查。

## 回滚

- 单栈：`cd <栈目录> && docker compose down`，删除该栈目录；共享层不受影响。
- 全部：逐栈 down 后删除 `~/Agents`、`~/workspace`（**删除前必须再次向用户确认**，里面可能有会话数据和代码）。
- 凭据文件单独处理：`~/Agents/config/git-credentials` 删除即解除 PAT 落盘（PAT 本身要去 GitHub 吊销才算数）。
