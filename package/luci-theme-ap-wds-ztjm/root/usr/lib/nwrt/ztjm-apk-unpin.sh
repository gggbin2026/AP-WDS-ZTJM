#!/bin/sh
# apk add <文件路径> 会把包名钉进 /etc/apk/world, 导致 apk upgrade 静默失效
# 用法: 安装后执行一次. 幂等.
command -v apk >/dev/null 2>&1 || exit 0
W=/etc/apk/world
[ -f "$W" ] || exit 0
if grep -q '^luci-theme-ap-wds-ztjm' "$W" 2>/dev/null; then
  # 换成"虚拟满足"条目: 保留依赖满足, 不再钉版本文件路径
  apk add --no-commit luci-theme-ap-wds-ztjm 2>/dev/null && \
    sed -i 's#^luci-theme-ap-wds-ztjm.*#luci-theme-ap-wds-ztjm#' "$W" 2>/dev/null
  apk fix 2>/dev/null
fi
exit 0
