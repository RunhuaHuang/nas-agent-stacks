# claude 栈

Claude Code（`@anthropic-ai/claude-code`）——TUI 形态，生态最全（skills/插件市场）。

## 文件清单

| 文件 | 作用 |
|---|---|
| `Dockerfile` | 基础镜像 + `claude-code@<claude-version.txt>`（可选组件见下） |
| `docker-compose.yml` | 挂载共享层 + `./config` 为 `/root/.claude` |
| `claude-version.txt` | 版本锁定（部署时经 `latest-versions.sh --write` 自动取当时最新版） |
| `config/settings.json` | 环境变量与权限（模型通道在这里配） |
| `config/CLAUDE.md` | 内容仅一行 `@AGENTS.md`，把共享规范导入 Claude |
| `config/claude.json` | 跳过首次交互 onboarding（headless 必须） |

## 占位符

| 占位符 | 位置 | 说明 |
|---|---|---|
| `{{NAS_HOME}}` | compose | 探测结果 |
| `{{ANTHROPIC_BASE_URL}}` | settings.json | 自定义渠道地址（Anthropic 协议，一般以 `/` 结尾不含 `/v1`，以渠道文档为准） |
| `{{ANTHROPIC_AUTH_TOKEN}}` | settings.json | 渠道令牌 |
| `{{OPUS_MODEL}}` / `{{SONNET_MODEL}}` / `{{HAIKU_MODEL}}` | settings.json | 三槽映射（见下） |

## 模型通道

**自定义渠道（模板默认形态）**：替换上述占位符即可。三槽映射是关键——Claude 内部按 opus/sonnet/haiku 三档调用模型，走渠道时用环境变量把三档分别指到渠道里的模型：

```json
"ANTHROPIC_MODEL": "{{OPUS_MODEL}}",
"ANTHROPIC_DEFAULT_OPUS_MODEL": "{{OPUS_MODEL}}",
"ANTHROPIC_DEFAULT_SONNET_MODEL": "{{SONNET_MODEL}}",
"ANTHROPIC_DEFAULT_HAIKU_MODEL": "{{HAIKU_MODEL}}"
```

建议：opus 给渠道里最强的模型，sonnet 给日常主力，haiku 给便宜快速的（用于杂役任务）。

**官方 Anthropic 通道**：删除 settings.json `env` 里的 `ANTHROPIC_BASE_URL`、`ANTHROPIC_AUTH_TOKEN` 和四个模型映射变量，`ANTHROPIC_API_KEY` 填官方 `sk-ant-` key。

## 可选组件（默认不装）

文档处理（officecli，.NET CLI）与浏览器自动化（playwright + chromium，+1.5GB 磁盘）。要装的话在 Dockerfile 末尾 `WORKDIR` 之前追加：

```dockerfile
COPY officecli-version.txt playwright-version.txt /tmp/
RUN npm install -g "@officecli/officecli@$(cat /tmp/officecli-version.txt)" \
        "playwright@$(cat /tmp/playwright-version.txt)" \
    && npm cache clean --force
ENV PLAYWRIGHT_BROWSERS_PATH=/ms-playwright
RUN playwright install --with-deps chromium \
    && CHROMIUM_BIN=$(find /ms-playwright -type f -path '*/chrome-headless-shell-linux64/chrome-headless-shell' -print -quit) \
    && test -n "$CHROMIUM_BIN" && ln -sf "$CHROMIUM_BIN" /usr/local/bin/chromium \
    && mv /usr/local/bin/officecli /usr/local/bin/officecli-orig \
    && printf '%s\n' '#!/bin/bash' 'export DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1' 'exec /usr/local/bin/officecli-orig "$@"' > /usr/local/bin/officecli \
    && chmod 755 /usr/local/bin/officecli
```

（officecli 的包装脚本是为 .NET 全球化问题加的启动环境，别去掉。追加组件时还要：创建 `officecli-version.txt`、`playwright-version.txt` 两个版本文件，并在 `.dockerignore` 里追加 `!officecli-version.txt` 和 `!playwright-version.txt`，否则构建上下文里没有它们。）

## 验证

```bash
docker exec claude claude --version     # 版本号正常输出
docker exec claude claude -p '只回复两个字：成功'   # 非交互冒烟：拿到模型回复即通过
docker exec -it claude claude           # TUI 人工复核（冒烟失败时）
```

低内存 NAS（≤4GB）不建议加装 chromium 组件。
