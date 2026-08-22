# 进阶案例：用模型网关聚合所有 Agent 的模型通道

> **本文是作者的实际架构，不在标准部署流程内。**如果你的模型渠道多而杂（官方几家 + 中转几家 + 免费额度），可以参考；只是用一两个渠道的话，走主流程的"每栈直接配 base_url + key"即可。

## 思路

在 NAS（或任意常开机器）上跑一个 **new-api**（同类：one-api 等）聚合网关，把所有上游（GLM、DeepSeek、Kimi、Gemini、Doubao、MiniMax……）收成一个统一的 OpenAI/Anthropic 兼容端点。五个 Agent 全部只认这个端点：

- **换模型不改配置**：上游增删、key 轮换都在网关侧完成，Agent 配置文件不动；
- **一个 key 走天下**：每个 Agent 只拿到网关的 key，上游真实 key 不落各栈；
- **用量可观测**：网关自带调用统计与限额。

## 接入方式（每栈一行 base_url）

网关跑在 NAS 本机时，容器内用 `http://host.docker.internal:3000/v1` 访问（compose 已带 host-gateway）：

| 栈 | 接入位置 | 要点 |
|---|---|---|
| opencode | `opencode.json` provider 段 | OpenAI 兼容；模型逐个在网关侧配好后写进 models |
| claude | `settings.json` 环境变量 | 网关需开 Anthropic 协议端点；三槽映射见下 |
| codex | `config.toml` model_providers | **网关必须实现 responses 协议**，new-api 需确认版本支持 |
| kimi | `config.toml` providers | type 按网关暴露的协议填 |
| dsh | 官方 DeepSeek key | dsh 只认官方，不经网关 |

## claude 的三槽映射实例

作者的映射（GLM 当主力、MiniMax 当日常、DeepSeek 当杂役）：

```json
"ANTHROPIC_BASE_URL": "http://host.docker.internal:3000",
"ANTHROPIC_DEFAULT_OPUS_MODEL": "glm-5.2",
"ANTHROPIC_DEFAULT_SONNET_MODEL": "minimax-m3",
"ANTHROPIC_DEFAULT_HAIKU_MODEL": "deepseek-v4-flash"
```

## 注意

- 网关本身是多用户服务，暴露面只在局域网/Tailscale 内，不要公网直连；
- 所有对话与代码都会经过网关进程——网关部署在哪台机器，信任边界就在哪；
- 网关挂了所有 Agent 一起哑，网关容器要配 `restart: unless-stopped` 并纳入备份。
