# codex 栈

OpenAI Codex CLI（`@openai/codex`）——TUI 形态。

## 文件清单

| 文件 | 作用 |
|---|---|
| `Dockerfile` | 基础镜像 + `@openai/codex@<codex-version.txt>` |
| `docker-compose.yml` | 挂载共享层 + `./config` 为 `/root/.codex` |
| `codex-version.txt` | 版本锁定（部署时经 `latest-versions.sh --write` 自动取当时最新版） |
| `config/config.toml` | 模型与 provider 配置 |
| `config/auth.json` | API key |

## 占位符

| 占位符 | 位置 | 说明 |
|---|---|---|
| `{{NAS_HOME}}` | compose | 探测结果 |
| `{{MODEL_BASE_URL}}` | config.toml | 渠道地址（含 `/v1`） |
| `{{MODEL_NAME}}` | config.toml（2 处） | 模型名 |
| `{{MODEL_API_KEY}}` | auth.json | 渠道 key |

## 模型通道

**自定义渠道（模板默认形态）**：替换上表占位符。

> ⚠️ **先验证渠道支持 responses 协议**（`docs/pitfalls.md` #14）：codex 走 OpenAI `responses` API（`wire_api = "responses"`），大量中转只实现了 `chat/completions`——那种渠道 codex 用不了。验证：
> ```bash
> curl -sS -o /dev/null -w '%{http_code}\n' <base_url>/responses \
>   -H "Authorization: Bearer <key>" -H 'Content-Type: application/json' \
>   -d '{"model":"<模型名>","input":"hi"}'
> # 返回 200 才算支持；404/400 说明渠道没实现 responses
> ```

**官方 OpenAI 通道**：`auth.json` 填 `{"OPENAI_API_KEY": "sk-官方key"}`；`config.toml` 删除 `model_provider = "custom"` 与 `[model_providers.custom]` 段，`model` 填官方模型名。

## 验证

```bash
docker exec codex codex --version     # 版本号正常输出
docker exec codex codex exec '只回复两个字：成功'   # 非交互冒烟：拿到模型回复即通过
docker exec -it codex codex           # TUI 人工复核（冒烟失败时）
```

`auth.json` 含密钥，填写后 `chmod 600 config/auth.json`。
