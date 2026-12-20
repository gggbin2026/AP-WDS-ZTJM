#!/bin/sh
# R322 · 固件仓核验期望值对照契约（主题仓单方守护，零固件仓改动）
# 只做静态断言，不联网、不写文件、不改配置、非常驻。
set -u
cd "$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)" || exit 1
fail=0
ck(){ if eval "$1" >/dev/null 2>&1; then echo "OK  $2"; else echo "FAIL $2"; fail=1; fi; }
rd(){ cat "$1" 2>/dev/null; }

echo "== R322 固件仓核验期望值对照（主题仓单一解决面） =="
ck "[ -f 固件仓核验期望值对照表.md ]" "契约文件在位"
C=$(rd 固件仓核验期望值对照表.md)
for k in '矩阵版本系标注 24.10' '24.10 口径' 'version-adapt-matrix.conf' 'keep.d/ztjm'          'plugin-policy-5.4.conf' '32_ztjm-version-adapt' '31_ztjm-plugin-policy'          'mediaurlbase' 'luci-fix' '首次写死' '固件仓零改动'; do
  case "$C" in *"$k"*) echo "OK  契约覆盖: $k" ;; *) echo "FAIL 契约缺: $k"; fail=1 ;; esac
done

# ---- mediaurlbase：主题仓绝不写，只有只读探测 ----
for f in package/luci-theme-ap-wds-ztjm/files/etc/uci-defaults/30_luci-theme-ap-wds-ztjm          package/ztjm-role/files/etc/uci-defaults/30_ztjm-role          package/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt          package/ztjm-i18n-zh-cn/files/etc/uci-defaults/32_ztjm-i18n-zh-cn; do
  ck "! grep -q 'uci -q set luci.main.mediaurlbase' '$f'" "不写 mediaurlbase: $f"
done
ck "grep -q 'uci -q get luci.main.mediaurlbase' package/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt"    "32_ztjm-version-adapt 只读探测在"

# ---- 10 项 ❌ 对应实体文件全在 ----
for f in resources-5.4/KERNEL          package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf          package/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf          package/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf          package/ztjm-role/files/etc/uci-defaults/31_ztjm-plugin-policy          package/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt          package/ztjm-role/files/lib/upgrade/keep.d/ztjm          resources-6.18/firmware-config/主题仓对接约定-R190.md; do
  ck "[ -s '$f' ]" "❌ 项实体在位: $f"
done
ck "grep -q 'usr/lib/ztjm/policy/plugin-policy-5.4.conf' package/ztjm-suite/Makefile" "合包装机 Primary 权威层"
ck "grep -q '/etc/ztjm/' package/ztjm-role/files/lib/upgrade/keep.d/ztjm" "keep.d 保留 /etc/ztjm/"

# ---- NTP 三处同值 .254（消除固件仓双写分叉） ----
ck "grep -qE 'option ntp .172[.]10[.]10[.]254.' package/ztjm-role/files/etc/config/ztjm" "conffile ntp=.254"
ck "grep -qE 'option ntp_client .172[.]10[.]10[.]254.' package/ztjm-role/files/etc/config/ztjm" "conffile ntp_client=.254"
ck "grep -qE 'option ntp .172[.]10[.]10[.]254.' package/ztjm-role/files/etc/uci-defaults/30_ztjm-role" "首次收敛 ntp=.254"
ck "grep -q 'D_NTP=172.10.10.254' package/ztjm-role/files/usr/sbin/ztjm-role" "引擎 D_NTP=.254"

# ---- LED 运行期唯一写入点：不点灯、不回退 br-lan、幂等、keep.d 覆盖 ----
U=$(rd package/ztjm-role/files/etc/uci-defaults/30_ztjm-role)
for k in 'R322 · LED 运行期唯一写入点' 'LEDREP' 'link' 'device_name' 'interval' 'tx' 'rx' 'wlan0' 'br-lan=never'; do
  case "$U" in *"$k"*) echo "OK  LED 段: $k" ;; *) echo "FAIL LED 段缺: $k"; fail=1 ;; esac
done
case "$U" in *'DEV=br-lan'*) echo "FAIL LED 段回退 br-lan"; fail=1 ;; *) echo "OK  LED 段绝不回退 br-lan" ;; esac
case "$U" in *'echo 1     > "$L/brightness"'*) echo "FAIL LED 段点灯"; fail=1 ;; *) echo "OK  LED 段不写 brightness" ;; esac
ck "grep -q 'R322' package/ztjm-role/files/lib/upgrade/keep.d/ztjm" "keep.d 注明 led-netdev 报告"

# ---- 首次写死 / 运行期可改边界 ----
ck "grep -qF '[ -f \"\$CFG\" ]' package/ztjm-role/files/etc/uci-defaults/30_ztjm-role" "默认配置只在缺失时写"
ck "grep -q 'ztjm.global.firewall' package/ztjm-role/files/etc/uci-defaults/31_ztjm-plugin-policy" "插件策略尊重用户 uci"
ck "! grep -q 'wifi reload' package/ztjm-role/files/etc/uci-defaults/30_ztjm-role" "零 wifi reload"
ck "! grep -q 'while :' package/ztjm-role/files/etc/uci-defaults/30_ztjm-role" "零常驻循环"

# ---- 文档同步 / 自检接线 ----
ck "grep -q '## 52.' 配置清单.md" "配置清单 §52 现行口径"
ck "grep -q '## R322' 修改日志.md" "修改日志 R322"
ck "grep -q 'R322' 核验报告.md" "核验报告 R322"
ck "grep -q 'R322' 修改原则.md" "修改原则 R322"
ck "grep -q 'R322' 交付标准说明.md" "交付标准说明 R322"
ck "grep -q 'R322' 界面更新记录.md" "界面更新记录 R322"
ck "grep -q '== 40.' scripts/local-check.sh" "自检第 40 项接线"

sh -n package/ztjm-role/files/etc/uci-defaults/30_ztjm-role >/dev/null 2>&1 \
  && echo "OK  30_ztjm-role sh -n" || { echo "FAIL 30_ztjm-role sh -n"; fail=1; }
sh -n scripts/verify-firmware-contract.sh >/dev/null 2>&1 \
  && echo "OK  本脚本 sh -n" || { echo "FAIL 本脚本 sh -n"; fail=1; }
[ $fail -eq 0 ] && echo "OK  R322 契约复核全过" || echo "FAIL R322 契约复核有失败项"
exit $fail
