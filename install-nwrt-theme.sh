#!/bin/sh
# R182 主题自安装 / 升级：自动识别 opkg(24.10,5.4线) 与 apk(25.12+,6.x线)
# 用法: sh install-nwrt-theme.sh [包路径或URL]
set -e
PKG="$1"; NAME="luci-theme-nwrt"
if command -v apk >/dev/null 2>&1; then
  echo "[R182] 检测到 apk (6.x 内核线)"
  if [ -n "$PKG" ]; then apk add --allow-untrusted --upgrade "$PKG"
  else apk add --upgrade "$NAME" || echo "未找到本地包，请指定 .apk 路径"; fi
elif command -v opkg >/dev/null 2>&1; then
  echo "[R182] 检测到 opkg (5.4 内核线)"
  if [ -n "$PKG" ]; then opkg install --force-reinstall "$PKG"
  else opkg update && opkg install "$NAME"; fi
else echo "[R182] 未识别包管理器"; exit 1; fi
# 设为默认主题
uci -q set luci.main.mediaurlbase='/luci-static/nwrt'
uci -q set luci.themes.NWRT='/luci-static/nwrt'; uci commit luci
/etc/init.d/uhttpd restart >/dev/null 2>&1 || true
echo "[R182] 完成，浏览器 Ctrl+F5 强刷生效"
echo "[R182] 卸载: opkg remove $NAME  或  apk del $NAME"
