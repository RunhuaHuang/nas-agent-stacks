# dsh 的原生依赖（koffi / node-pty / @deepseek-ai/dsh-subprocess-local 等）
# 在 Linux 无预编译产物时需要编译链；builder 阶段放行 npm 构建脚本并编译，
# 最终镜像只带走 node_modules，保持 slim。npm >= 11 默认拦截依赖构建脚本，
# 必须显式 --allow-scripts，否则 bash 子进程等原生能力会静默损坏（pitfalls #1）。
FROM node:22-bookworm-slim AS dsh-builder
ARG NPM_REGISTRY=https://registry.npmjs.org
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential python3 \
    && rm -rf /var/lib/apt/lists/*
COPY dsh-version.txt /tmp/dsh-version.txt
RUN allow_args="" \
    && [ "$(npm -v | cut -d. -f1)" -ge 11 ] \
      && allow_args="--allow-scripts=@deepseek-ai/dsh-subprocess-local,koffi,node-pty,@google/genai,protobufjs" \
      || true \
    && npm config set registry ${NPM_REGISTRY} \
    && npm install -g $allow_args "@deepseek-ai/dsh@$(cat /tmp/dsh-version.txt)" \
    && npm cache clean --force \
    && rm -f /tmp/dsh-version.txt

FROM node:22-bookworm-slim

ARG NPM_REGISTRY=https://registry.npmjs.org
COPY --from=ghcr.io/astral-sh/uv:0.11.29 /uv /uvx /usr/local/bin/
RUN apt-get update && apt-get install -y --no-install-recommends \
        git curl ca-certificates jq unzip less locales ripgrep sudo \
    && sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen \
    && mkdir -p /etc/sudoers.d \
    && echo 'node ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/node \
    && chmod 440 /etc/sudoers.d/node \
    && rm -rf /var/lib/apt/lists/*

ENV LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
ENV UV_PYTHON_INSTALL_DIR=/opt/uv-python
# 共享 venv 经 .pth 注入系统 site-packages（机制见 docs/pitfalls.md #15）
RUN uv python install 3.13.14 \
    && PYTHON_BIN=$(uv python find 3.13.14) \
    && ln -sf "$PYTHON_BIN" /usr/local/bin/python \
    && ln -sf "$PYTHON_BIN" /usr/local/bin/python3 \
    && ln -sf "$PYTHON_BIN" /usr/local/bin/python3.13 \
    && SITE_PKG=$(python3 -c 'import site; print(site.getsitepackages()[0])') \
    && echo '/workspace/.venvs-shared/lib/python3.13/site-packages' > "$SITE_PKG/shared-venv.pth"

# @deepseek-ai/dsh 要求 node ^22.19.0 || >=24；基础镜像 tag 前移时在此拦住（pitfalls #2）
COPY --from=dsh-builder /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN node -e 'const p=process.versions.node.split(".").map(Number); if (p[0]<22 || (p[0]===22 && p[1]<19)) { console.error("node >= 22.19.0 required, got " + process.versions.node); process.exit(1); }' \
    && ln -sf /usr/local/lib/node_modules/@deepseek-ai/dsh/lib/bin.js /usr/local/bin/dsh \
    && dsh --version

ENV DSH_HOME=/root/.dsh
ENV UV_TOOL_DIR=/workspace/.uv-tools
ENV UV_TOOL_BIN_DIR=/workspace/.uv-bin
ENV PATH="/workspace/.uv-bin:${PATH}"
WORKDIR /projects
CMD ["dsh", "web"]
