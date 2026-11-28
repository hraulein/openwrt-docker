#!/usr/bin/env bash
# 读取 Docker Hub 上某个 tag 的镜像标签，用来判断「这次要不要重新构建」。
# 不用登录，只适合公开仓库；仓库/标签不存在时输出 {} 并返回 0（当作没构建过）。
#
# 用法: hub-labels.sh <namespace/repo> <tag>
# 输出: 单行 JSON，例如 {"org.opencontainers.image.revision":"r34053-af0775ab50"}
set -euo pipefail

REPO="${1:?repo required}"
TAG="${2:?tag required}"
API="https://registry-1.docker.io/v2/${REPO}"
ACCEPT='application/vnd.oci.image.index.v1+json,application/vnd.oci.image.manifest.v1+json,application/vnd.docker.distribution.manifest.list.v2+json,application/vnd.docker.distribution.manifest.v2+json'

TOKEN=$(curl -fsSL --retry 2 "https://auth.docker.io/token?service=registry.docker.io&scope=repository:${REPO}:pull" 2>/dev/null | jq -r '.token // empty') || true
if [ -z "${TOKEN:-}" ]; then
	echo '{}'
	exit 0
fi

# 先取 tag 对应的 manifest；多架构时是 index，再按 amd64 找子 manifest
BODY=$(curl -fsSL --retry 2 -H "Authorization: Bearer ${TOKEN}" -H "Accept: ${ACCEPT}" \
	"${API}/manifests/${TAG}" 2>/dev/null) || {
	echo '{}'
	exit 0
}

DIGEST=$(jq -r 'if .manifests then ([.manifests[] | select(.platform.architecture == "amd64")][0].digest // empty) else empty end' <<<"$BODY")
if [ -n "$DIGEST" ]; then
	BODY=$(curl -fsSL --retry 2 -H "Authorization: Bearer ${TOKEN}" -H "Accept: ${ACCEPT}" \
		"${API}/manifests/${DIGEST}" 2>/dev/null) || {
		echo '{}'
		exit 0
	}
fi

CONFIG=$(jq -r '.config.digest // empty' <<<"$BODY")
if [ -z "$CONFIG" ]; then
	echo '{}'
	exit 0
fi

curl -fsSL --retry 2 -H "Authorization: Bearer ${TOKEN}" "${API}/blobs/${CONFIG}" 2>/dev/null \
	| jq -c '.config.Labels // {}' || echo '{}'
