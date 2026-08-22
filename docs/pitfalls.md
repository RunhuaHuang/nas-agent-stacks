# 踩坑清单（改模板前必读）

这套方案里的很多设计"看起来可以简化"，简化后会在几小时或几天后以奇怪的方式炸掉。动任何模板之前，先过一遍这份清单。

## 构建类

### 1. npm ≥ 11 默认拦截依赖的构建脚本 → dsh/kimi 原生依赖静默损坏
- **症状**：dsh 起 bash 子进程报错、node-pty 相关功能失效，但 `npm install -g` 本身不报错。
- **原因**：npm 11 起默认不执行依赖包的 install 脚本，koffi / node-pty 等原生包没编译就装上了。
- **解法**：模板的 builder 阶段用了 `--allow-scripts=koffi,node-pty,...` 显式放行（见 `stacks/dsh/Dockerfile`）。升级 npm 或新增原生依赖时要把包名补进这个列表。

### 2. kimi / dsh 要求 node ≥ 22.19 → 基础镜像一升级就坏
- **解法**：两个 Dockerfile 里保留了 `node -e '...process.exit(1)'` 的版本闸门，构建期直接失败而不是运行期出玄学问题。**不要删这段**。

### 3. arm64 NAS 构建 dsh/kimi 特别慢
- **原因**：原生依赖无 arm64 预编译产物，要现场跑编译链。
- **解法**：正常现象，不是卡死。低内存机器构建期间不要并发装多个栈。

### 4. 国内 NAS 拉不动镜像/装不了包
- **解法**：npm 走模板的 `NPM_REGISTRY` build 参数（npmmirror）；Docker Hub / ghcr 拉取超时要用户在 Docker daemon 配 `registry-mirrors`（用户侧操作，Agent 给出配置片段让用户粘贴）。

## 运行时与网络类

### 5. 容器访问宿主机服务必须配 host-gateway
- **症状**：容器里连不上跑在 NAS 本机的服务。
- **解法**：模板 compose 里的 `extra_hosts: ["host.docker.internal:host-gateway"]`，容器内用 `host.docker.internal` 访问宿主机。删掉这行后所有指向宿主机的 base_url 都会失效。

### 6. dsh WebUI 必须走 HTTPS，否则 WebSocket 和目录选择器全挂
- **症状**：`http://IP:3080` 打开后页面在，但事件流、目录选择等功能异常。
- **原因**：dsh 前端依赖浏览器安全上下文（`crypto.randomUUID` 等 [SecureContext] API），明文 HTTP + IP 直连会被 Chrome/Safari 判为非安全上下文。
- **解法**：模板默认带 Caddy TLS 反代（3443，自签证书）。不要省略。

### 7. 浏览器对 IP 直连不发送 SNI → 自签证书匹配失败
- **解法**：`stacks/dsh/Caddyfile` 里的 `default_sni {{LAN_IP}}` 就是为此。证书 SAN 必须包含用户实际用来访问的**每一个** IP（LAN 与 Tailscale），换 IP 访问就要重跑 `gen-cert.sh`。

### 8. dsh 拒绝 `--host 0.0.0.0` → 容器外访问不了
- **解法**：`stacks/dsh/config/cordis.patch.yml` 在配置层强制全接口绑定。**该文件里的 `!!js` 标签是 dsh 自己的格式，标准 YAML 校验器会报错——这是正常的，不要"修复"它。**

### 9. 容器日志无限增长撑爆系统盘
- **解法**：模板 compose 统一配了 `logging: json-file, max-size 10m, max-file 3`。新增栈时照抄。

### 10. NAS 时钟不准 → API 鉴权偶发 401
- **解法**：确认 NAS 开了 NTP。症状特征：白天好的，半夜批量失败。

## 权限类

### 11. 容器读不了挂载目录 / 写出的文件宿主机打不开
- **原因**：容器用户与宿主目录的 UID/GID 不匹配（常见于 NAS 厂商把家目录设为 `770 用户:管理组`）。
- **解法**：在 compose 里给服务加 `group_add: ["<宿主目录属组的 gid>"]`（`stat -c %g <目录>` 查询）。模板默认不含，按需加。

### 12. `tee` 自读自写把配置文件清空
- **症状**：`head 原文 | cat 片段 | tee 原文` 跑完，文件只剩中间片段。
- **原因**：`tee` 启动瞬间以 `O_TRUNC` 清空目标，上游 head 读到的已经是空文件。
- **解法**：改配置用 Python 读文件→改→写回，或整体重写（`cat >`）。这条同时写给容器里的 Agent 看——共享 AGENTS.md 里有同样约定。

## CLI 配置格式类

### 13. Claude 与 OpenCode 的 MCP 配置格式不通用
- **Claude**（settings.json）：`mcpServers/stdio/command(字符串)/args/env`
- **OpenCode**（opencode.json）：`mcp/local/command(数组)/environment`
- 混用必然失效。修改任一 CLI 配置前先查该版本的有效 schema。

### 14. codex 自定义渠道只支持 responses 协议
- **症状**：config.toml 配了 OpenAI 兼容 base_url，codex 一调用就报错。
- **原因**：codex 默认 `wire_api = "responses"`，很多中转只实现了 `chat/completions`。
- **解法**：部署前先验证渠道支持 `/v1/responses`；不支持就换渠道或放弃 codex 栈。

### 15. 共享 venv 的机制是 .pth 注入
- 镜像构建时往系统 site-packages 写了 `shared-venv.pth` 指向 `/workspace/.venvs-shared/...`，所以容器内 `python3` 不激活任何环境就能 import 共享包。**重建镜像不会丢它，但换 Python 小版本路径会变**（`.venvs-shared/lib/python3.13/...` 里的版本号要跟着改）。

## 语义类（软约束，但违反会逐步混乱）

### 16. `/workspace` 与 `/projects` 的分工不能混
- `/workspace`（NAS 的 `~/workspace`）只放容器基础设施：共享 venv、uv 缓存与工具；项目代码一律 `/projects`（NAS 的 `~/Agents/projects`）。项目一旦落进 `/workspace`，备份边界、清理策略、心智模型全部乱掉。

### 17. 版本用 `*-version.txt` 锁定，不用 latest
- 所有栈的升级是"改版本文件 → 重建镜像"的显式动作。任何"顺手改成 latest 省得维护"的想法都会在某个深夜以行为漂移的方式还回来。
