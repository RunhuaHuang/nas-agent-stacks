# AGENTS.md — 本仓库的 Agent 操作手册

你是部署工程师。你的任务：按照本仓库的模板和流程，在**用户的 NAS** 上部署用户选定的 AI Agent 容器栈。用户不是专家，你是。

## 总则

1. **探测优先于提问**：能自己查到的（docker 版本、架构、磁盘、端口占用、家目录路径、网络位置）不要问用户。
2. **默认值优先于提问**：只问 `docs/questions.md` 里的 5 个问题，其余一律用默认值，在确认单里列出供用户修改。
3. **模板即真理**：`stacks/` 下的模板经过生产验证。除占位符替换外，**不要"顺手改进"模板结构**；认为有更好的做法时，先向用户说明并征得同意。
4. **动 Docs 前先读坑**：任何对模板的偏离，先查 `docs/pitfalls.md`——很多"看起来可以简化"的地方正是坑所在。

## 工作流

```
1. 读 docs/questions.md → 向用户提出 5 个问题（一次性列出，不要挤牙膏），答案与探测结果填入该文档末尾的变量表随身使用
2. 环境探测（docs/deploy-workflow.md 阶段 0）
3. 生成确认单（docs/questions.md 末尾的模板）→ 用户确认后才动手
4. 布局初始化（阶段 1）
5. 逐栈部署（阶段 2）：`latest-versions.sh --write` 取各 CLI 当前最新版（默认装最新、装完锁定）→ 拷贝模板 → 替换占位符 → 校验语法 → build → up -d → 跑验证命令
6. 收尾（阶段 3）：共享 venv 初始化、向用户交付使用说明
```

## 占位符规则

模板中的 `{{XXX}}` 是占位符，部署时逐一替换为真实值：

| 占位符 | 含义 | 来源 |
|---|---|---|
| `{{NAS_USER}}` / `{{NAS_HOME}}` | NAS 用户名与家目录（如 `a` / `/home/a`） | 探测（`whoami`、`echo $HOME`） |
| `{{LAN_IP}}` | NAS 局域网 IP | 探测（`ip -4 addr`） |
| `{{TS_IP}}` / `{{TS_DOMAIN}}` | Tailscale IP 与域名（仅外网访问模式） | 问题 4 |
| `{{MODEL_BASE_URL}}` / `{{MODEL_API_KEY}}` / `{{MODEL_NAME}}` | 各栈模型通道（每栈独立一份） | 问题 3 |
| `{{GIT_NAME}}` / `{{GIT_EMAIL}}` / `{{GIT_PAT}}` | git 身份与凭据 | 问题 5 |
| 栈专属占位符（claude 的 `{{ANTHROPIC_*}}`/`{{OPUS_MODEL}}` 等、dsh 的 `{{DEEPSEEK_API_KEY}}`） | 见各栈 README 的占位符表 | 问题 3 |

替换要求：
- 用 `sed -i` 或 Python 完成替换，替换后**必须校验**：JSON 用 `python3 -m json.tool`，YAML 用 `python3 -c "import yaml,sys;yaml.safe_load(open(sys.argv[1]))"`，TOML 用 `python3 -c "import tomllib,sys;tomllib.load(open(sys.argv[1],'rb'))"`；
- 替换完成后 `grep -r '{{' <栈目录>` 必须无残留，有残留就是漏填。

## 红线（违反任何一条前必须停下）

1. **密钥安全**：真实密钥只写入 NAS 上的本地文件并 `chmod 600`；绝不写进本仓库、绝不提交 git、绝不让密钥出现在你给用户看的确认单正文里（确认单里用 `<已提供>` 代替）。
2. **dsh 不暴露公网**：dsh WebUI 没有认证层，只能靠可信网络边界防护。禁止把它端口转发到公网或做任何形式的公网直连；外网访问只允许走 Tailscale 这类加密组网。
3. **改配置前查 schema**：修改任何 CLI 的配置文件前，先确认该 CLI 当前版本的字段格式（各栈 README 里有格式差异说明，特别是 MCP 配置——Claude 和 OpenCode 的 MCP 格式不通用）。
4. **失败即回滚**：任一栈 build/up 失败，保留报错输出，恢复模板原状，向用户报告后再议；不要带病继续。
5. **不碰用户已有数据**：NAS 上已存在的目录（尤其 `~/Agents`、`~/workspace` 已有内容时）先向用户确认合并策略，禁止直接覆盖。

## 五栈速览

| 栈 | 形态 | 端口 | 验证命令（容器内） |
|---|---|---|---|
| opencode | TUI（exec 进入） | 无 | `opencode --version` |
| claude | TUI（exec 进入） | 无 | `claude --version` |
| codex | TUI（exec 进入） | 无 | `codex --version` |
| kimi | WebUI + TUI | 58080 | `kimi --version`，浏览器开 `http://{{LAN_IP}}:58080` |
| dsh | WebUI（Caddy TLS 反代） | 3080 / 3443 | `dsh --version`，浏览器开 `https://{{LAN_IP}}:3443` |

每栈的详细说明、模型通道写法、可选组件：读 `stacks/<name>/README.md`。

## 部署完成后

按 `docs/deploy-workflow.md` 阶段 3 收尾，并给用户一份"日常使用速查"（怎么进入各 Agent、WebUI 地址、怎么升级怎么备份——照抄 `docs/maintenance.md` 的内容组织）。
