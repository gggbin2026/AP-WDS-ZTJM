#!/bin/sh
# ZTJM 单包构建入口说明
# 真包必须在 OpenWrt SDK 里编，本脚本只做环境检查与提示，不在普通 Linux 上假造 ipk。
set -e
echo "[ztjm] 双安装包：luci-theme-ap-wds-ztjm（同一份源码，按内核出两个包）"
echo "[ztjm]   5.4 内核 → OpenWrt 21.x → .ipk (opkg)  例: ..._21.02-1_all.ipk"
echo "[ztjm]   6.18内核 → OpenWrt 25.x → .apk (apk)   例: ..._25.12-1_all.apk"
echo "[ztjm]   每个包都塞全 AP+WDS(主/客)+后台+取数脚本，装完即全功能，无需再装别的"
if [ -z "$TOPDIR" ] || [ ! -f "$TOPDIR/rules.mk" ]; then
  echo "[ztjm] 当前不在 OpenWrt SDK 环境，无法编译。"
  echo "[ztjm] 请在【对应内核】的 SDK 根目录各编一次："
  echo "         5.4 SDK(21.x):  make package/luci-theme-ap-wds-ztjm/compile  → .ipk"
  echo "         6.18 SDK(25.x): make package/luci-theme-ap-wds-ztjm/compile  → .apk"
  echo "[ztjm] 详见 docs/双安装包清单.md"
  exit 0
fi
make package/luci-theme-ap-wds-ztjm/compile
echo "[ztjm] 构建完成，产物见 bin/packages/（5.4→ipk / 6.18→apk）"
