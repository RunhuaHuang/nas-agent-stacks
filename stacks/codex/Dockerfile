FROM node:22-bookworm-slim

# 国内网络构建时传 --build-arg NPM_REGISTRY=https://registry.npmmirror.com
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

COPY codex-version.txt /tmp/codex-version.txt
RUN npm config set registry ${NPM_REGISTRY} \
    && npm install -g "@openai/codex@$(cat /tmp/codex-version.txt)" \
    && npm cache clean --force \
    && rm -f /tmp/codex-version.txt

ENV UV_TOOL_DIR=/workspace/.uv-tools
ENV UV_TOOL_BIN_DIR=/workspace/.uv-bin
ENV PATH="/workspace/.uv-bin:${PATH}"
WORKDIR /workspace
CMD ["sleep", "infinity"]
