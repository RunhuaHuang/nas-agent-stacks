# nas-agent-stacks

> 在 NAS 上部署你的 AI 编程助手舰队 —— 一套经过生产验证的多 Agent 容器化方案，**本仓库写给 AI Agent 读**：把它交给你的 Agent，回答 5 个问题，Agent 就能帮你在自己的 NAS 上搭出同样的环境。

## 这是什么

把多个 AI 编程 CLI（OpenCode、Claude Code、Codex、Kimi Code、DeepSeek dsh）各自装进独立的 Docker 容器，常驻在你的 NAS 上：

- **统一模式**：每个 Agent 一个 Compose 栈，同一套基础镜像（node 22 + uv Python 3.13），版本全部锁定，互不干扰；
- **共享层**：一份 `AGENTS.md` 行为规范和一套 skills 注入所有 Agent；共享 Python venv（装一次全局可用）；统一 git 凭据；
- **三种形态**：TUI 型（`docker exec` 进入）、WebUI 型（kimi / dsh 自带网页端）、可选 TLS 反代（dsh 需要安全上下文才能正常工作）；
- **模型通道自由**：每个 Agent 独立选择官方通道或自定义渠道（base_url + api_key），互不绑定。

```
                    ┌────────────────────────────────────────────┐
                    │                NAS (Docker)                │
                    │                                            │
  ssh your-nas      │  opencode    claude    codex    kimi  dsh  │
  ─────────────────►│  (TUI)       (TUI)     (TUI)    (Web)(Web) │
                    │     │          │        │       │     │    │
                    │     └────┬─────┴────┬───┴───────┴──┐  │    │
                    │          ▼          ▼              ▼  ▼    │
                    │   /home/<you>/Agents/config    端口      │
                    │   (AGENTS.md + skills + git)  58080/3080  │
                    │   /home/<you>/Agents/projects  (+3443 TLS)│
                    │   /home/<you>/workspace (共享 venv 等)    │
                    └────────────────────────────────────────────┘
```

## 使用方法（人类用户看这里）

**第一步**：确保 NAS 已开启 SSH，且账号有 Docker 权限（`docker ps` 能跑通）。

**第二步**：把下面这段话发给你的 AI Agent（Claude Code / OpenCode / Codex 等任一）：

```text
请阅读 nas-agent-stacks 仓库（我会给你本地路径，或已克隆到当前目录）。
先读它的 README.md 和 AGENTS.md，然后严格按照仓库里的流程操作：
向我提出 docs/questions.md 中列出的 5 个问题，出确认单给我确认，
再按 docs/deploy-workflow.md 在我的 NAS 上部署。过程中遵守 AGENTS.md 的全部红线。
```

**第三步**：回答 5 个问题（NAS 怎么连、装哪几个 Agent、模型通道、是否要外网访问、git 凭据），过一眼 Agent 给你的确认单，剩下的交给它。

## 仓库地图

| 路径 | 内容 | 谁读 |
|---|---|---|
| `AGENTS.md` | Agent 操作手册：工作流、占位符规则、红线 | Agent 必读 |
| `docs/questions.md` | 5 个必问问题 + 确认单模板 | Agent 必读 |
| `docs/deploy-workflow.md` | 部署 runbook：探测 → 初始化 → 逐栈部署 → 验证 | Agent 必读 |
| `docs/pitfalls.md` | 踩坑清单（这套方案最值钱的部分，改模板前先读） | Agent 必读 |
| `docs/maintenance.md` | 升级、备份、卸载 | Agent / 人 |
| `stacks/<name>/` | 五个栈的参数化模板（Dockerfile、compose、配置）+ 各栈 README | Agent 按所选栈读 |
| `shared/` | 通用版 AGENTS.md（部署到 NAS 的共享规范）+ 目录初始化脚本 | Agent |
| `scripts/latest-versions.sh` | 部署前取各 CLI 当前最新版写入版本文件（默认动作） | Agent 必读 |
| `scripts/check-updates.sh` | 对比已锁定版本与 registry 最新版（升级前用） | Agent / 人 |
| `scripts/backup.sh` | 配置备份脚本 | Agent / 人 |
| `cases/` | 作者实战案例（模型网关聚合、Syncthing 双端同步），**不在主流程内** | 想进阶的人 |

## 默认值一览

不问用户的問題都有默认值，部署前会出现在确认单里供修改：

| 项 | 默认值 |
|---|---|
| 部署目录 | `~/<栈名>-nas/`（如 `~/opencode-nas/`），共享层在 `~/Agents/` 与 `~/workspace/` |
| 时区 | `Asia/Shanghai` |
| npm 源 | 自动探测：海外 `registry.npmjs.org`，国内 `registry.npmmirror.com`（构建参数） |
| WebUI 端口 | kimi `58080`，dsh `3080`（明文）+ `3443`（TLS，自签证书） |
| 软件版本 | 部署时自动取各 CLI **当前最新版**并锁定到 `*-version.txt`（`scripts/latest-versions.sh --write`；查询失败才回退预置值），升级见 `docs/maintenance.md` |
| 容器日志 | json-file，单文件 10MB × 3 份轮转 |
| 备份 | 默认不启用定时，提供 `scripts/backup.sh` 手动/自建 cron |

## 设计原则

1. **版本锁定，不用 latest**：每个 CLI 的版本钉在 `*-version.txt`，升级是显式动作；
2. **隔离优先**：Agent 之间只共享"规范与工具"（AGENTS.md / skills / venv / git），运行环境完全隔离；
3. **踩坑沉淀在文档里**：为什么 dsh 必须 TLS 反代、为什么 npm ≥11 要 `--allow-scripts`、为什么不能 tee 自读自写——见 `docs/pitfalls.md`；
4. **密钥永不入库**：所有模板只含 `{{占位符}}`，真实密钥只落在 NAS 上的本地文件（600 权限）。

## English Summary

**nas-agent-stacks** is an agent-readable playbook for running multiple AI coding CLIs (OpenCode, Claude Code, Codex, Kimi Code, DeepSeek dsh) as isolated Docker Compose stacks on a home NAS — with shared rules/skills/venv, pinned versions, optional WebUIs behind TLS, and a 5-question guided deployment flow. Hand this repo to your AI agent, answer 5 questions, and it deploys the whole fleet on your NAS. Docs are in Chinese; configuration templates are language-neutral.

## 许可与反馈

本仓库源自一套已运行数月的生产部署经验的提炼。欢迎 issue 交流你的 NAS 型号上的适配情况。
