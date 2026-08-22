# 进阶案例：Syncthing 双端同步（NAS ↔ 电脑）

> **本文是作者的实际用法，不在标准部署流程内。**适合"白天在电脑上写代码、晚上让 NAS 上的 Agent 跑任务"的节奏；不需要双端同步的用户用 git 拉推即可。

## 思路

电脑与 NAS 之间用 Syncthing 双向同步项目目录，两端看到同一份文件：

```
电脑 ~/nas-project/projects/  ⇄  NAS ~/Agents/projects/  （容器内 /projects）
```

Agent 在 NAS 容器里改的文件，几秒后出现在电脑上；反之亦然。

## 要点（作者踩过的）

1. **只同步 `projects/`，不同步 `workspace/`**——后者是容器基础设施（共享 venv、缓存），跨机器同步毫无意义还会撑爆同步盘。
2. **AGENTS.md 也在同步范围内**（`~/Agents/config/`）：作者把共享规范当配置代码维护，电脑上改、NAS 上生效。同步临时文件（`.syncthing.*.tmp`）出现是正常现象。
3. **路径里带空格要整段替换**：作者电脑上的项目根目录名含空格（形如 `My MacBook`），AGENTS.md 里的路径映射规则因此明确写了"路径整体替换勿拆分"，避免 Agent 拆词处理出错。
4. **版本控制与同步的关系**：同步的是工作区（含未提交内容），git 仍然是正式的版本边界；同步冲突文件（`*.sync-conflict-*`）要定期清理。

## 在共享 AGENTS.md 里加一段路径映射

```
电脑路径 /Users/<你>/<项目根>/projects/<路径> → 容器内 /projects/<路径>
NAS 路径  /home/<nas用户>/Agents/projects/<路径> → 容器内 /projects/<路径>
```

容器里的 Agent 收到任一侧的路径都能换算到 `/projects` 下。
