#!/bin/sh
# 本地自检 + 出包引导。真包需 SDK；无 SDK 只做语法与口径自检。
set -u
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
say(){ printf '[ztjm] %s\n' "$*"; }
say "版本: $(cat "$ROOT/VERSION" 2>/dev/null)"
say "[1/3] 全量自检"
sh "$ROOT/scripts/local-check.sh" || { say "  [ERR] 自检未通过"; exit 1; }
say "[2/3] 写死实测值扫描"
if grep -rnE '(1200|2400|1000)[[:space:]]*Mbps|-[0-9]{2}[[:space:]]*dBm' "$ROOT/package" 2>/dev/null | grep -v 'data-k\|禁止\|不假设'; then
  say "  [ERR] 有写死值"; else say "  OK"; fi
say "[3/3] 出真包走 CI（或本地 SDK，三包一起编）:"
say "  5.4 / 24.10 SDK → ipk：make package/ztjm/<包>/compile（三包逐个）"
say "  6.18 / 25.12 SDK → apk：同口径"
say "  三包: luci-theme-ap-wds-ztjm  ztjm-rpcd  ztjm-role"
say "  设备覆盖更新: ztjm-update check|apply|auto"
