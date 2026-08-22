# dsh 栈

DeepSeek 官方 Agent CLI（`@deepseek-ai/dsh`）——**WebUI 形态**：`dsh web` 常驻（3080），前面架一个 Caddy TLS 反代（3443）。

> **为什么必须 TLS 反代**：dsh 前端依赖浏览器安全上下文（`crypto.randomUUID` 等 [SecureContext] API），明文 `http://IP:3080` 会被 Chrome/Safari 判为非安全上下文，WebSocket 事件流与目录选择器全部失效（`docs/pitfalls.md` #6）。明文端口仅保留给 API/curl 调试用。

> **安全边界**：dsh WebUI 本身**没有认证层**，全靠可信网络边界（局域网 / Tailscale）防护。严禁端口转发到公网（AGENTS.md 红线 2）。

## 文件清单

| 文件 | 作用 |
|---|---|
| `Dockerfile` | 两阶段构建（koffi/node-pty 原生依赖，`--allow-scripts` 见坑 #1） |
| `docker-compose.yml` | dsh + dsh-tls（Caddy）两个服务 |
| `dsh-version.txt` | 版本锁定（部署时经 `latest-versions.sh --write` 自动取当时最新版） |
| `config/cordis.patch.yml` | 配置层强制 `0.0.0.0` 绑定（CLI 拒绝 `--host 0.0.0.0`，坑 #8） |
| `Caddyfile` | TLS 反代配置 |
| `gen-cert.sh` | 生成自签证书（SAN 含访问 IP） |

## 占位符

| 占位符 | 位置 | 说明 |
|---|---|---|
| `{{NAS_HOME}}` | compose | 探测结果 |
| `{{LAN_IP}}` | compose（2 处）、Caddyfile（2 处） | 局域网 IP |
| `{{TS_IP}}` / `{{TS_DOMAIN}}` | compose/Caddyfile 注释行 | 仅外网访问模式启用 |

## 模型通道

dsh 走 DeepSeek 官方：`config/.credentials.yaml` 写入（部署时创建，600 权限）：

```yaml
DEEPSEEK_API_KEY: <用户的 DeepSeek API key>
```

## 部署顺序（多两步）

```bash
# 1) 生成自签证书（外网模式把 Tailscale IP 也传进去）
bash gen-cert.sh {{LAN_IP}}        # 或: bash gen-cert.sh {{LAN_IP}} {{TS_IP}}

# 2) 写入 DeepSeek key
printf 'DEEPSEEK_API_KEY: sk-xxx\n' > config/.credentials.yaml && chmod 600 config/.credentials.yaml

# 3) 常规流程：替换占位符 → compose build → up -d
```

外网访问模式追加操作：compose 的 `command` 里取消注释两个 `--trusted-host {{TS_IP}}` / `--trusted-host {{TS_DOMAIN}}`；Caddyfile 站点地址行取消注释 `https://{{TS_IP}}:3443`。

## 验证

```bash
docker exec dsh dsh --version                    # 版本号正常输出
curl -sk -o /dev/null -w '%{http_code}\n' https://{{LAN_IP}}:3443   # 200/3xx 算通
```

浏览器打开 `https://{{LAN_IP}}:3443`——自签证书首次访问需点"高级 → 继续前往"（或导入信任）。WebSocket 连接正常、能选目录，说明安全上下文生效。
