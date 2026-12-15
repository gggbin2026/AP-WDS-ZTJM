#!/bin/sh
# 可选：回到 5.4 固件自带界面（从 /rom squashfs 原样恢复，绝不 whiteout）
PATH=/usr/sbin:/usr/bin:/sbin:/bin; export PATH
for f in index.html portal.html ap/index.html bridge/index.html \
         luci-static/vs010-ubnt/css/cascade.css luci-static/vs010-ubnt/fonts/argon.woff2 \
         luci-static/argon/fonts/argon.woff2 luci-static/ubnt/ubnt-dark.css \
         cgi-bin/vs010-nwrt-state; do
  [ -f "/rom/www/$f" ] && cp -f "/rom/www/$f" "/www/$f" 2>/dev/null || true
done
[ -f /rom/usr/lib/lua/luci/view/sysauth.htm ] && \
  cp -f /rom/usr/lib/lua/luci/view/sysauth.htm /usr/lib/lua/luci/view/sysauth.htm 2>/dev/null || true
rm -rf /tmp/luci-templatecache* /tmp/luci-indexcache* /tmp/luci-modulecache* 2>/dev/null || true
echo "[revert] 已恢复 5.4 固件自带界面，Ctrl+F5 查看"
exit 0
