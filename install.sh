#!/bin/sh
# R187 增量补丁安装：只覆盖本轮改动的文件，不动其它配置
set -e
B=$(cd "$(dirname "$0")" && pwd)
if command -v apk >/dev/null 2>&1 && ! command -v opkg >/dev/null 2>&1; then PM=apk; else PM=opkg; fi
echo "[*] 包管理: $PM"
cp -a "$B/files/." /
D=/www/luci-static/nwrt
[ -d /usr/share/luci/static ] && D=$(dirname "$(find /usr/share/luci -name 'nwrt-page.css' 2>/dev/null | head -1)")
mkdir -p "$D"; cp -f "$B/theme/luci-theme-nwrt/htdocs/luci-static/nwrt/." "$D/" 2>/dev/null || true
V=/usr/lib/lua/luci/view/themes/nwrt
[ -d "$V" ] || V=/usr/share/luci/view/themes/nwrt
mkdir -p "$V"; cp -f "$B/theme/luci-theme-nwrt/luasrc/view/themes/nwrt/." "$V/"
cp -f "$B/theme/luci-theme-nwrt/usr/lib/nwrt/nwrt-state.sh" /usr/lib/nwrt/ 2>/dev/null || true
chmod +x /usr/lib/nwrt/*.sh
[ -x /usr/lib/nwrt/nwrt-hw.sh ] && /usr/lib/nwrt/nwrt-hw.sh >/tmp/nwrt-hw.json 2>/dev/null || true
uci -q set luci.main.mediaurlbase=/luci-static/nwrt; uci -q set luci.main.mediaurl=/luci-static/nwrt; uci -q commit luci
rm -f /tmp/run/nwrt-state/*.json /tmp/luci-indexcache /tmp/luci-modulecache/* 2>/dev/null
/etc/init.d/rpcd restart >/dev/null 2>&1 || true
echo "[✓] R187 已安装（登录提示/主客切换/Ping 默认目标/深浅切换）"
