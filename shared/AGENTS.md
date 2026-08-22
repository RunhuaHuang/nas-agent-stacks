# 共享 Agent 规范（部署到 ~/Agents/config/AGENTS.md）

> 本文件会被注入所有 Agent 容器（opencode / claude / codex / kimi / dsh 的规范路径），是整套部署里唯一"所有 Agent 共读"的行为约定。用户部署后可自行增删，但建议保留结构。

## Python 开发规则

- 容器内 Python 使用 `python` 或 `python3`；二者均在标准 `PATH` 中，实际解释器为 Python 3.13。
- 依赖与虚拟环境统一优先使用 `uv`（已在 `PATH` 中），不要在系统环境执行全局 `pip install`。
- 新的、值得维护的 Python 项目：在 `/projects/<项目名>` 中执行 `uv init`，用 `uv add` / `uv add --dev` 管理依赖，用 `uv run` 执行脚本、测试和工具。
- 已有 `pyproject.toml` 的项目：先阅读其配置与锁文件；通常执行 `uv sync`，再使用 `uv run <命令>`。如项目明确要求 Poetry、Conda 等工具，遵循项目现有约定，不要擅自迁移。
- 只有 `requirements.txt` 的旧项目：在项目目录执行 `uv venv`，再 `uv pip install -r requirements.txt`；不要把依赖装进系统 Python。
- 一次性脚本：先确认所需包是否已在共享 venv（`python3 -c 'import <包>'` 直接测）；命中则直接 `python3 <脚本>`；仅当包不在共享 venv 且不值得安装时，才用 `uv run --with <包> python <脚本>`。
- 虚拟环境必须放在项目目录，`.venv/` 不提交到 Git。
- 需要编译型依赖或额外系统库时，先说明缺少的包和原因；不要假设宿主机路径在容器内存在。

## 共享 Python 包与工具

Python 包和 uv 工具通过 `/workspace` 挂载实现**全容器共享，装一次全局可用**。

- 共享 venv 路径：`/workspace/.venvs-shared`（经 `.pth` 注入，系统 `python3` 启动即加载，直接 `import` 即可）。
- 安装/升级/卸载（装一次所有容器生效）：
  `uv pip install --python /workspace/.venvs-shared/bin/python <包>`
- 查看：`uv pip list --python /workspace/.venvs-shared/bin/python`
- 带 CLI 的包：补软链 `sudo ln -sfn /workspace/.venvs-shared/bin/<cmd> /usr/local/bin/<cmd>`。
- 分层原则：**项目依赖走项目 venv + `uv run`**，共享 venv 只放通用工具库。
- uv 全局工具：`uv tool install <包名>`（工具目录 `/workspace/.uv-tools`，可执行文件在 `/workspace/.uv-bin`，已在 PATH）。

## 路径约定

- 项目代码一律在 `/projects`（NAS 上为 `~/Agents/projects`）；**`/workspace` 只放容器基础设施（共享 venv、uv 缓存与工具），不要在 `/workspace` 下创建或读取项目。**
- NAS 上传的文件经 `/home/<用户>` 整目录挂载，容器内同路径可达。

## sudo 与文件权限（以非 root 用户运行时）

- 改 root 拥有的文件：`echo ... | sudo tee <目标>` 或 `sudoedit`。
- 临时文件放当前用户家目录（如 `/home/node/`），不要放 `/tmp` 再 `sudo cp`（属主会变 root）。
- `sudo mkdir` / `sudo ln -sfn` / `sudo rm -rf` / `sudo chown` 直接用；装包优先装进共享 venv（免 sudo）。
- 操作前 `[ -w <路径> ]` 测可写性，避免直接写被拒。

## Agent 配置修改

修改任何 CLI（OpenCode / Claude Code / Codex / Kimi Code / dsh）的配置前，必须先确认该 CLI **当前版本**的有效配置结构，再做最小修改；禁止套用其他 CLI 的配置格式；修改后运行对应 CLI 验证，失败立即回滚。

尤其注意 MCP 配置格式互不通用：Claude 用 `mcpServers/stdio/command(字符串)/args/env`，OpenCode 用 `mcp/local/command(数组)/environment`。

## 本文件的修改规则（同样适用于一切配置文件）

- 完整重写：`cat >` / `printf >` 都安全。
- 局部替换：用 Python 读文件 → 按行切片替换 → 写回。
- **禁用** `head 原文 | cat 片段 | tail 原文 | tee 原文` 这类自读自写流水线：`tee` 启动瞬间以 `O_TRUNC` 清空目标文件，上游读到的是空内容，结果只剩中间片段。
