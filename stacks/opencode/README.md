# opencode 栈

OpenCode AI（`opencode-ai`，npm 包）——TUI 形态，`docker exec` 进入；自带免费额度通道，也支持自定义渠道。

## 文件清单

| 文件 | 作用 |
|---|---|
| `Dockerfile` | node22 + uv Python 3.13 基础镜像，npm 装 `opencode-ai@<opencode-version.txt>` |
| `docker-compose.yml` | 挂载共享层 + 本栈配置 |
| `opencode-version.txt` | 版本锁定（部署时经 `latest-versions.sh --write` 自动取当时最新版；升级改这里） |
| `opencode.json` | 主配置（provider/model），已参数化 |
| `.env.example` | 模型通道环境变量模板 → 复制为 `.env` 填写 |
| `.dockerignore` | 构建上下文白名单 |

## 占位符

| 占位符 | 位置 | 说明 |
|---|---|---|
| `{{NAS_HOME}}` | compose 全部挂载路径 | 探测结果 |
| `{{MODEL_NAME}}` | opencode.json（2 处） | 渠道里的默认模型名 |

`MODEL_BASE_URL` / `MODEL_API_KEY` 不走占位符，部署时复制 `.env.example` 为 `.env`（600 权限）填入，opencode.json 里用 `{env:...}` 引用，无需改动。

## 模型通道

**自定义渠道（默认模板形态）**：`.env` 填 `base_url`（含 `/v1`）与 key，`opencode.json` 里 `{{MODEL_NAME}}` 替换为渠道模型名。多模型用户可在 `provider.custom.models` 下仿照条目添加，再把 `model`/`small_model` 分别指向主力/轻量模型。

**官方免费额度**：opencode 自带 zen 免费通道，首次 `docker exec -it opencode opencode` 后按提示浏览器授权即可；此时 `provider.custom` 段可整体删除。

**MCP（可选）**：在 `opencode.json` 顶层加 `mcp` 段，格式为 `mcp/<名称>/local/command(数组)/environment`。例：

```json
"mcp": {
  "websearch": {
    "type": "local",
    "command": ["npx", "-y", "some-mcp-server"],
    "environment": { "API_KEY": "{env:MCP_KEY}" },
    "enabled": true
  }
}
```

注意与 Claude 的 MCP 格式**不通用**（见 `docs/pitfalls.md` #13）。

## 验证

```bash
docker exec opencode opencode --version      # 版本号正常输出
docker exec opencode opencode run '只回复两个字：成功'   # 非交互冒烟：拿到模型回复即通过（官方免费额度需先进 TUI 完成授权）
docker exec -it opencode opencode            # TUI 人工复核（冒烟失败或需交互时）
```

会话数据落在 `./mcp/`（挂载为 `/root/.local/share/opencode`），随栈目录备份。
