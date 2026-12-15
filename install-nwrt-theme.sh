#!/bin/sh
# 路由器上一键安装/升级：自动识别 opkg(24.10/内核5.4线) 或 apk(25.12/内核6.x线)
set -e
B=https://github.com/你的账号/你的仓库/releases/latest/download
T=/tmp/luci-theme-nwrt
mkdir -p $T && cd $T
if command -v apk >/dev/null 2>&1; then
  echo "== apk 系列(25.12+/6.x 内核) =="
  curl -sSL -o p.apk $B/luci-theme-nwrt_1.0.0-r178_all.apk
  apk add --allow-untrusted --upgrade p.apk   # 已装则升级
  rm -f /etc/apk/world 2>/dev/null || true    # 不钉文件，保证后续 apk upgrade 生效
else
  echo "== opkg 系列(24.10-/5.4 内核) =="
  curl -sSL -o p.ipk $B/luci-theme-nwrt_1.0.0-r178_all.ipk
  opkg install --force-reinstall p.ipk
fi
uci set luci.themes.nwrt=/luci-static/nwrt/cascade
uci set luci.main.mediaurlbase=/luci-static/nwrt
uci commit luci
echo "完成：浏览器 Ctrl+F5 强刷"
