# 部署前必问的 5 个问题

Agent 一次性向用户提出以下 5 个问题（可以分条让用户逐个回答，但不要问这 5 个之外的问题——其余全部有默认值，放在确认单里）。每题附"追问逻辑"，按用户的回答决定是否追问。

## 问题 1：NAS 怎么连？

> 你的 NAS 局域网 IP、SSH 端口、登录账号和密码（或密钥）是什么？账号需要能跑 `docker` 命令。
> （如果没开 SSH：群晖在"控制面板 → 终端机和 SNMP"开启；威联通在"Telnet/SSH"设置里开启；其他系统查对应开关。）

- Agent 拿到后先验证连通：`ssh <user>@<ip> -p <port> 'docker ps'`。
- **如果 `docker ps` 报权限错误**：追问"是否愿意把该账号加入 docker 组（`sudo usermod -aG docker <user>`，重新登录生效）？"，用户不愿意则要求全程 sudo。
- 同时自动探测：`whoami`、`echo $HOME`、`uname -m`、`df -h`，结果写进确认单。

## 问题 2：装哪几个 Agent？

> 要部署哪几个？可多选：
> ① **OpenCode** —— 免费额度起步友好，TUI
> ② **Claude Code** —— 生态最全（skills/插件），TUI
> ③ **Codex** —— OpenAI 系，TUI（注意：自定义渠道必须支持 responses 协议）
> ④ **Kimi Code** —— Moonshot 系，带网页端
> ⑤ **DeepSeek dsh** —— DeepSeek 官方 Agent，带网页端
> 没有偏好的话我建议先装 ①＋你常用的那个。

- 默认推荐组合：opencode + 用户最熟悉的一个。
- 每多装一个栈约增加 1~1.5GB 磁盘与 200~400MB 常驻内存，低配 NAS（≤4GB 内存）要提示用户控制数量，并说明可以以后随时补装。

## 问题 3：每个所选 Agent 的模型通道

> 对你选的每一个 Agent，模型走哪条通道？
> - **A. 官方**：有官方账号/API key（告诉我哪家，我告诉你需要给我什么）
> - **B. 自定义渠道/中转**：直接给我 `base_url` 和 `api_key`，我帮你写进对应配置

- 选 B 的逐栈追问三项：`base_url`、`api_key`、要用的默认模型名。
- **codex 选 B 时必须校验**：渠道需支持 OpenAI `responses` 协议（不确定就让用户问渠道方，或先用 curl 试 `/v1/responses` 端点）；只支持 `chat/completions` 的渠道 codex 用不了。
- **claude 选 B 时追问三槽映射**：渠道里用哪个模型顶替 opus（主力）/ sonnet（日常）/ haiku（轻量）？给出建议格式：`opus=模型A, sonnet=模型B, haiku=模型C`。选 A 则跳过。
- 各栈具体的配置落点（写进哪个文件、什么格式）见 `stacks/<name>/README.md` 的"模型通道"一节，Agent 自己掌握，不用问用户。

## 问题 4：需要外网访问吗？

> 除了在家里的局域网用，你需要在外面（手机/公司）也能访问这些 Agent 的网页端吗？
> - **A. 不需要** —— 纯内网，最简单最安全
> - **B. 需要** —— 我会给你装 Tailscale（免费的加密组网，手机装个 App 登录同一账号就能访问），需要你注册一个 Tailscale 账号

- 选 B 的追问：Tailscale 账号是否已有？（没有则引导注册，然后 Agent 在 NAS 上 `curl -fsSL https://tailscale.com/install.sh | sh && tailscale up`，让用户在浏览器完成授权，取回 `tailscale ip -4` 和 `tailscale status` 里的域名）
- 选 B 才会启用：dsh 的 `--trusted-host` 追加 Tailscale IP/域名、自签证书 SAN 追加 Tailscale IP。
- **无论选什么都不允许公网端口转发**（见 AGENTS.md 红线 2）。

## 问题 5：git 凭据

> 容器里的 Agent 需要帮你 clone/push 代码。请提供：
> 1. git 用户名（如 `nas-agent`，这是提交记录里显示的名字，建议与个人日常提交区分开）
> 2. git 邮箱（建议用 GitHub noreply 邮箱格式：`<用户名>@users.noreply.github.com`）
> 3. 一个 GitHub Personal Access Token（Settings → Developer settings → Personal access tokens，勾选 repo 权限；这是给 NAS 上所有 Agent 共用的）

- 追问（可选，不阻塞）："git 上除了 GitHub 还有别的平台（Gitee/自建 GitLab）要配吗？"
- PAT 只写入 `~/Agents/config/git-credentials`（600 权限），确认单里不显示。

---

## 确认单模板

5 个问题问完、探测做完后，**先给用户看这张确认单，用户回复确认后才进入部署**：

```markdown
## 部署方案确认单

**NAS 环境**（探测结果）
- 地址：192.168.x.x:22，用户 xxx，架构 x86_64/arm64
- Docker 26.x / Compose v2.x ✅
- 磁盘剩余 xxxGB（预计占用 x.xGB）✅
- 将部署到 /home/xxx/ 下

**部署内容**
| 栈 | 通道 | 形态 | 端口 |
|---|---|---|---|
| opencode | 自定义渠道 <已提供> | TUI | - |
| claude | 自定义渠道 <已提供>，三槽映射 opus=A/sonnet=B/haiku=C | TUI | - |
| dsh | 官方 DeepSeek key <已提供> | WebUI | 3080 + 3443(TLS) |

**外网访问**：否（纯内网）/ 是（Tailscale，IP 100.x.x.x，域名 xxx.ts.net）

**共享层**
- 规范文件：~/Agents/config/AGENTS.md（通用模板，可后续自定义）
- 项目代码目录：~/Agents/projects
- 共享 Python venv：~/workspace/.venvs-shared
- git 身份：xxx / xxx@users.noreply.github.com，token <已提供>

**默认值**（不改就按这个来）
- 时区 Asia/Shanghai；npm 源 自动（海外/npmmirror）；容器日志 10MB×3 轮转
- 软件版本：部署时自动取各 CLI 当前最新版并锁定（此处展示实际锁定值）

**安装顺序**：共享层 → 逐栈（每栈装完即验证）→ 收尾
有问题现在改，回复"确认"开始部署。
```

---

## 变量表（Agent 内部填写，不展示给用户）

问完问题、做完探测后，把全部取值整理进这张表；替换占位符时逐项对照，用掉一项勾一项（`grep -r '{{'` 终检通过后再销毁）：

| 变量 | 值 | 用于 | 已用 |
|---|---|---|---|
| `NAS_USER` / `NAS_HOME` | | 全部 compose 挂载路径 | ☐ |
| `LAN_IP` | | dsh compose/Caddyfile/gen-cert、验证 URL | ☐ |
| `TS_IP` / `TS_DOMAIN`（仅外网模式） | | dsh compose/Caddyfile/gen-cert | ☐ |
| opencode `MODEL_BASE_URL` / `MODEL_API_KEY` / `MODEL_NAME` | | `.env`、`opencode.json` | ☐ |
| claude `ANTHROPIC_BASE_URL` / `ANTHROPIC_AUTH_TOKEN` / `OPUS_MODEL` / `SONNET_MODEL` / `HAIKU_MODEL` | | `settings.json` | ☐ |
| codex `MODEL_BASE_URL` / `MODEL_API_KEY` / `MODEL_NAME` | | `config.toml`、`auth.json` | ☐ |
| kimi `MODEL_BASE_URL` / `MODEL_API_KEY` / `MODEL_NAME` | | `config.toml` | ☐ |
| dsh `DEEPSEEK_API_KEY` | | `config/.credentials.yaml` | ☐ |
| `GIT_NAME` / `GIT_EMAIL` / `GIT_PAT` | | init-layout、`git-credentials` | ☐ |
