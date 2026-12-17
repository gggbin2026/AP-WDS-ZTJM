#!/bin/sh
# 用法：把 ipk 传到此目录后执行  sh install-ztjm-theme.sh
# 顺序：base -> ap -> wds -> luci；opkg 失败则回落到手工解压
set -e
D=$(cd "$(dirname "$0")" && pwd)
order="ztjm-theme-base ztjm-theme-ap ztjm-theme-wds ztjm-theme-luci"
if command -v opkg >/dev/null 2>&1; then
  for p in $order; do
    f=$(ls "$D"/${p}_*.ipk 2>/dev/null | head -n1)
    [ -n "$f" ] && opkg install "$f" || echo "跳过 $p（未找到 ipk）"
  done
else
  echo "无 opkg，按安装说明手工解压 base 包到 /"
fi
/etc/init.d/uhttpd restart >/dev/null 2>&1 || true
echo "完成：/cgi-bin/luci/admin/ztjm/ap  |  /admin/ztjm/wds  |  /admin/ztjm/backend"
