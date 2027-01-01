#!/bin/sh
# R381 · 独立安装到普通 OpenWrt 端到端实桩（装上 → 配置/主题/界面真值）
set -u
cd "$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)" || exit 1
fail=0
python3 scripts/verify-any-openwrt-e2e.py || fail=1
# 静态不变量（包体形态，不随桩环境变化）
grep -q 'DEPENDS:=+uci' package/ztjm-suite/Makefile || { echo "FAIL 合包唯一硬依赖 uci"; fail=1; }
grep -q 'R378 AP 双频全开' package/ztjm-role/files/usr/sbin/ztjm-role || { echo "FAIL AP 双频全开"; fail=1; }
grep -q 'R378 WDS 仅 5G' package/ztjm-role/files/usr/sbin/ztjm-role || { echo "FAIL WDS 仅 5G"; fail=1; }
grep -q 'verify-r381-e2e-install.sh' scripts/local-check.sh || { echo "FAIL 第89项未挂 local-check"; fail=1; }
grep -q '## R381 ·' 修改日志.md || { echo "FAIL 唯一日志 R381 段缺"; fail=1; }
grep -q '全链路核验' scripts/gen-release-notes.sh || { echo "FAIL 发版说明缺全链路核验段"; fail=1; }
[ "$fail" = 0 ] && echo "R381 端到端核验护栏全过" || echo "R381 端到端核验护栏有 FAIL"
exit "$fail"
