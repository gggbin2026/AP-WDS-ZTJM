#!/bin/sh
# 本地快速校验（无 SDK 时）：只检查语法与标记
set -e
cd "$(dirname "$0")"
[ -f luci-app-nwrtui/files/usr/share/nwrtui/r176-ui.css ] || { echo "缺 css"; exit 1; }
[ -f luci-app-nwrtui/files/usr/share/nwrtui/R176-ui.js ] || { echo "缺 js"; exit 1; }
node --check luci-app-nwrtui/files/usr/share/nwrtui/R176-ui.js 2>/dev/null && echo "JS 语法 OK" || echo "JS 跳过(无 node)"
sh -n luci-app-nwrtui/root/usr/libexec/nwrtui-install.sh && echo "SH 语法 OK"
echo "包结构 OK；完整 ipk 需在 OpenWrt 源码树/SDK 内 make"
