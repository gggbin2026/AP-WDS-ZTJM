#!/bin/sh
# ============================================================
# R337 · 普通下载安装收敛（opkg install / apk add 当场跑一次）
# ------------------------------------------------------------
# 缺口：装到"已经开机的系统"时，/etc/uci-defaults/* 不会被 /etc/init.d/boot
#   自动执行（那是首次开机才跑并清掉的链），旧 postinst 只做 enable+boot，
#   于是：媒体缓存没清、31 脚本没停服务（防火墙/IPv6 关不掉）、33 资源自愈
#   没跑、snooping 规则没下发 → "装上了但不好用/不正常用"。
# 本脚本由包内 postinst 调用；同时随包落到 /usr/lib/ztjm/，个别 apk 环境
#   未挂 .post-install 时可手动补跑一次（下载页给出这一条）。
# 铁律：全部幂等；不写 mediaurlbase（R392 起归 34 唯一写者）、不碰口令、
#   不覆盖用户 uci 值、不删 uci-defaults（开机再跑一次也安全）、不启常驻、
#   不改 .config / 不卸载包；任何一步失败都 exit 0，绝不阻断安装。
# ============================================================
[ -n "${IPKG_INSTROOT}" ] && exit 0

# ---- 1) 按编号跑随包 uci-defaults（普通装到已运行系统的唯一当场入口）----
# 30_luci-theme-ap-wds-ztjm 清 LuCI 缓存 / 30_ztjm-rpcd 补 CGI 可执行
# 30_ztjm-role 写首次配置(只在缺失时)+软链+enable+rpcd/uhttpd reload
# 31_ztjm-plugin-policy 按内核清单停服务 / 32 能力探测 / 33 资源自愈
# 34_ztjm-entry-guard 根入口唯一写者（含 uhttpd reload，故本脚本不再重复 reload）
for s in 30_luci-theme-ap-wds-ztjm 30_ztjm-rpcd 30_ztjm-role \
         31_ztjm-plugin-policy 32_ztjm-version-adapt 33_ztjm-ui-entry \
         34_ztjm-entry-guard; do
	[ -x /etc/uci-defaults/$s ] && sh /etc/uci-defaults/$s >/dev/null 2>&1
done

# ---- 1b) R338/R339 根入口页自愈（只管静态页，配置写权在 34 脚本）----
# 只补缺或覆盖"还不是本仓入口页"的同名文件；含 ztjm-entry 标识的一律不动。
# 编译进固件时由 33 脚本与 34 脚本做同款兜底；三处口径一致、互不冲突。
SRC=/usr/lib/ztjm/ztjm-entry-index.html
if [ -s "$SRC" ]; then
	for p in /www/index.html /www/ztjm.html; do
		if [ ! -e "$p" ] || ! grep -q 'ztjm-entry' "$p" 2>/dev/null; then
			mkdir -p "$(dirname "$p")" 2>/dev/null
			cp -f "$SRC" "$p" 2>/dev/null
		fi
	done
fi
[ -f /www/cgi-bin/ztjm-entry ] && chmod +x /www/cgi-bin/ztjm-entry 2>/dev/null

# ---- 2) 开机收敛链 + 当次 boot（双分支：用户改过的值不 force、不回滚）----
[ -x /etc/init.d/ztjm-role ] && /etc/init.d/ztjm-role enable >/dev/null 2>&1
[ -x /usr/sbin/ztjm-role ] && /usr/sbin/ztjm-role boot >/dev/null 2>&1

# ---- 3) 运行态防护重下发（snooping 规则重启即失；含只读审计与 LAN 回退）----
[ -x /usr/sbin/ztjm-role ] && /usr/sbin/ztjm-role refresh >/dev/null 2>&1

# ---- 4) 清缓存 + 服务 reload（静态页 / CGI / rpcd ACL 立即生效，不重启整机）----
rm -f /tmp/luci-indexcache /tmp/luci-indexcache.* /tmp/luci-modulecache/* 2>/dev/null
[ -x /etc/init.d/rpcd ] && /etc/init.d/rpcd reload >/dev/null 2>&1
# R339 去重：uhttpd reload 已由 34_ztjm-entry-guard 在"值真的变了"时做一次，
# 这里不再重复 reload（少一次服务抖动，装完更丝滑）。

# ---- 4b) R366 装后能力体检（只读、不写 uci、不启服务、不联网）----
# 目标：装到任意 OpenWrt（含第三方精简版）都能一眼看到哪些能力缺、走了哪条降级，
# 不因缺可选组件静默"装上了但不好用"。合包 DEPENDS 只有 uci，下面全是探测。
echo "[ztjm] 装后能力体检："
command -v uci >/dev/null 2>&1 && echo "[ztjm]   uci: 有（配置引擎可用）" || echo "[ztjm]   uci: 缺（配置引擎不可用，请装 uci）"
command -v rpcd >/dev/null 2>&1 && echo "[ztjm]   rpcd: 有（ubus 通道）" || echo "[ztjm]   rpcd: 缺 → 取数/切换自动走 CGI 双路径"
command -v uhttpd >/dev/null 2>&1 && echo "[ztjm]   uhttpd: 有（界面可托管）" || echo "[ztjm]   uhttpd: 缺 → 界面需 LuCI/uhttpd，CLI 引擎仍可用"
command -v jsonfilter >/dev/null 2>&1 && echo "[ztjm]   jsonfilter: 有" || echo "[ztjm]   jsonfilter: 缺 → 型号/IP/MAC 走 sed/awk 文本回退"
command -v iwinfo >/dev/null 2>&1 && echo "[ztjm]   iwinfo: 有" || echo "[ztjm]   iwinfo: 缺 → 无线协商字段显示 --"
if command -v iperf3 >/dev/null 2>&1 || command -v iperf >/dev/null 2>&1; then
  echo "[ztjm]   iperf3: 有"
else
  echo "[ztjm]   iperf3: 缺 → 测速给明确原因，不编造 Mbps"
fi
[ -s /www/cgi-bin/ztjm-entry ] && echo "[ztjm]   根入口 CGI: 在" || echo "[ztjm]   根入口 CGI: 缺（包不完整）"

# R396：全量收敛完成落标记，装后契约自检此后只读一个文件即返回（幂等、零常驻）
_ok=1
for _p in /www/index.html /www/ztjm.html; do
	[ -f "$_p" ] && grep -q 'ztjm-entry' "$_p" 2>/dev/null || _ok=0
done
[ "$(uci -q get uhttpd.main.index_page 2>/dev/null)" = "index.html" ] || _ok=0
[ "$_ok" = 1 ] && { mkdir -p /etc/ztjm 2>/dev/null; : > /etc/ztjm/install-settled 2>/dev/null; }

exit 0
