#!/bin/sh
# R160 · 一键编译主题包（不编固件、不跑 workflow）
# 用法：sh build.sh /path/to/openwrt-sdk-or-buildroot
set -eu
SDK=${1:-}
[ -n "$SDK" ] || { echo "用法: sh build.sh <OpenWrt SDK 或已配置好的构建树>"; exit 1; }
SRC=$(cd "$(dirname "$0")" && pwd)
DST="$SDK/package/luci-theme-vs010-ubnt"
rm -rf "$DST"; mkdir -p "$(dirname "$DST")"; cp -a "$SRC" "$DST"
cd "$SDK"
make defconfig >/dev/null
make package/luci-theme-vs010-ubnt/compile V=s
echo "[R160] 产物："
find bin -name 'luci-theme-vs010-ubnt*' \( -name '*.ipk' -o -name '*.apk' \) -print
