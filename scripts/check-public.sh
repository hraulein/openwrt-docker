#!/usr/bin/env bash
# 公开发布前的脱敏检查。
# 仓库会被公开，镜像也会被公开 pull，任何东西都会被人看到。
#
# 用法：
#   1) 把私有词（主机名、内网域名、内网网段…）写进 .private-terms（已 gitignore，一行一个）
#   2) ./scripts/check-public.sh
# 有命中返回 1，并打印位置。
set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

# 通用密钥/订阅特征，所有仓库都该防
SECRET_PATTERNS=(
  "ghp_[A-Za-z0-9]{20,}"
  "github_pat_[A-Za-z0-9_]{20,}"
  "sk-[A-Za-z0-9]{20,}"
  "BEGIN (OPENSSH|RSA|EC|PGP) PRIVATE KEY"
  "Authorization: *Bearer [A-Za-z0-9]"
  "(password|passwd|secret|token)[\"' ]*[:=][\"' ]*[A-Za-z0-9/+_-]{12,}"
  "https?://[^ ]*(subscribe|subscription|sub\\?token|clash)[^ ]*"
  "^proxies:"
  "^proxy-groups:"
)

fail=0
scan() {
  local label="$1" pattern="$2"
  local hits
  hits=$(grep -RInE --exclude-dir=.git --exclude-dir=node_modules \
           --exclude='check-public.sh' --exclude='.private-terms' \
           -- "$pattern" . 2>/dev/null)
  if [ -n "$hits" ]; then
    echo "!! $label"
    printf '%s\n' "$hits" | sed 's/^/   /'
    fail=1
  fi
}

# 私有词：从 .private-terms 读（不存在就跳过）
if [ -f .private-terms ]; then
  while IFS= read -r term; do
    [ -z "$term" ] && continue
    case "$term" in \#*) continue ;; esac
    scan "私有信息: $term" "$term"
  done < .private-terms
else
  echo "· 没有 .private-terms，跳过私有词检查（建议把你的内网信息写进去）"
fi

for p in "${SECRET_PATTERNS[@]}"; do scan "疑似敏感内容: $p" "$p"; done

if [ "$fail" -eq 0 ]; then
  echo "OK：没有发现需要脱敏的内容"
else
  echo
  echo "有命中：确认是否必须提交，不必须就删掉或换成占位符。"
fi
exit "$fail"
