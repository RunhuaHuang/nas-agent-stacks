# kimi 栈

Kimi Code（`@moonshot-ai/kimi-code`，Moonshot）——**WebUI + TUI 双形态**：`kimi web` 常驻提供网页端（58080，token 鉴权），TUI 用 `docker exec` 进入。

## 文件清单

| 文件 | 作用 |
|---|---|
| `Dockerfile` | 两阶段构建（node-pty 原生依赖要编译链，见 `docs/pitfalls.md` #1/#3） |
| `docker-compose.yml` | WebUI 常驻 + 挂载共享层 |
| `kimi-version.txt` | 版本锁定（部署时经 `latest-versions.sh --write` 自动取当时最新版） |
| `config/config.toml` | 模型通道与默认模型 |
| `config/tui.toml` | 禁止容器内自升级（版本由镜像锁定） |

## 占位符

| 占位符 | 位置 | 说明 |
|---|---|---|
| `{{NAS_HOME}}` | compose | 探测结果 |
| `{{MODEL_BASE_URL}}` | config.toml | 渠道地址 |
| `{{MODEL_API_KEY}}` | config.toml | 渠道 key（填写后 `chmod 600 config/config.toml`） |
| `{{MODEL_NAME}}` | config.toml（3 处） | 默认模型名 |

## 模型通道

**自定义渠道（模板默认形态）**：替换占位符。`type` 按渠道协议填：OpenAI 兼容填 `"openai"`，Anthropic 协议填 `"anthropic"`。多模型用户在 `[models."..."]` 下仿照条目追加，`capabilities` 按渠道实际支持勾选（`thinking` / `image_in` / `video_in` / `tool_use`）。

**官方 Kimi 通道**：进容器跑一次 `docker exec -it kimi kimi` 按提示 OAuth 登录（凭据落在 config/oauth/），然后 `default_model` 改为 `kimi-code/<官方模型名>`，自定义 provider 段可删。

## server.token（WebUI 鉴权，部署时生成）

compose 里 config 目录整体挂载为 `/root/.kimi-code`，WebUI 的访问 token 读 `config/server.token`。**启动前生成**：

```bash
openssl rand -hex 16 > config/server.token && chmod 600 config/server.token
```

把内容告知用户（浏览器打开 `http://{{LAN_IP}}:58080` 时输入）。

## 验证

```bash
docker exec kimi kimi --version                       # 版本号正常输出
curl -s -o /dev/null -w '%{http_code}\n' http://{{LAN_IP}}:58080   # 200/401 均算服务在线（401=token 生效）
```
