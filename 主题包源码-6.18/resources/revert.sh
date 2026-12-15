#!/bin/sh
# 可选：回到固件自带界面（从 /rom 的 squashfs 原样恢复，绝不 whiteout）
PATH=/usr/sbin:/usr/bin:/sbin:/bin; export PATH
P=$(cat /etc/nwrt/profile 2>/dev/null || echo ap)
for f in index.html cgi-bin/nwrt-state cgi-bin/nwrt-scan \
         luci-static/ubnt/ubnt-dark.css luci-static/ubnt/fonts/argon.woff2 \
         luci-static/ubnt/nwrt-port-status.js luci-static/ubnt/nwrt-traffic.js \
         luci-static/ubnt/nwrt-24h.js luci-static/ubnt/nwrt-txpower.js \
         luci-static/ubnt/cascade.css luci-static/ubnt/main.css luci-static/ubnt/login.css; do
  [ -f "/rom/www/$f" ] && cp -f "/rom/www/$f" "/www/$f" 2>/dev/null || true
done
sed -i "s|content=\"auto\"|content=\"$P\"|" /www/index.html 2>/dev/null || true
rm -rf /tmp/luci-templatecache* /tmp/luci-indexcache* /tmp/luci-modulecache* 2>/dev/null || true
echo "[revert] 已恢复固件自带界面（$P），Ctrl+F5 查看"
exit 0
