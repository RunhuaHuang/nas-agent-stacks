#!/usr/bin/env bash
# 生成 dsh TLS 反代用的自签证书（10 年期，SAN 覆盖所有用于访问的 IP）。
# 用法: bash gen-cert.sh <LAN_IP> [Tailscale_IP ...]
# 注意：换了访问 IP（如 Tailscale IP 变化）要重跑本脚本，证书 SAN 不含该 IP 时浏览器直接拒绝。
set -euo pipefail

LAN_IP="${1:?用法: bash gen-cert.sh <LAN_IP> [Tailscale_IP ...]}"
shift || true
SANs="IP:${LAN_IP}"
for ip in "$@"; do
    SANs+=",IP:${ip}"
done

mkdir -p tls
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 \
    -keyout tls/key.pem -out tls/cert.pem -days 3650 -nodes \
    -subj "/CN=${LAN_IP}" -addext "subjectAltName=${SANs}"

chmod 600 tls/key.pem
echo "证书已生成: tls/cert.pem（SAN: ${SANs}）。浏览器首次访问 https://${LAN_IP}:3443 需点'继续前往'。"
