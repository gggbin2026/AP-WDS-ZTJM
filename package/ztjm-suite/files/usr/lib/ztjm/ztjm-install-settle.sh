#!/bin/sh
# ============================================================
# R396 · 装后契约自检（普通系统"直接安装"最后一道自愈闸）
# ------------------------------------------------------------
# 场景：LuCI 软件包管理器上传安装 .ipk / .apk，或任意第三方 OpenWrt 装咱的包。
#   opkg 的 postinst 会跑收敛；个别 apk 环境未挂 .post-install、也不走一键
#   安装器时，包体（R393 起不含 /www/index.html，避免与 luci-base clash）的
#   入口页与 uhttpd index_page 就没人铺 → 装上了却看不到主题界面/配置。
# 解法：复用**既有零常驻触发点**（根入口 CGI 与 hotplug 接口事件）调本脚本；
#   只在"安装契约不合规"时补跑一次 ztjm-postinst.sh（幂等、exit 0），
#   成功后落标记，之后每次触发只读一个文件即返回。
# 铁律：零常驻、零定时器、零新增请求、不联网、不碰口令、不改角色、
#   不覆盖用户值；任何一步失败都 exit 0，绝不把页面/接口事件判成失败。
# ============================================================
SETTLED=/etc/ztjm/install-settled
POST=/usr/lib/ztjm/ztjm-postinst.sh
[ -f "$SETTLED" ] && exit 0
[ -x "$POST" ] || exit 0

_bad=0
for _p in /www/index.html /www/ztjm.html; do
	[ -f "$_p" ] && grep -q 'ztjm-entry' "$_p" 2>/dev/null || _bad=1
done
[ "$(uci -q get uhttpd.main.index_page 2>/dev/null)" = "index.html" ] || _bad=1
[ -x /www/cgi-bin/ztjm-entry ] || _bad=1

if [ "$_bad" = 1 ]; then
	sh "$POST" >/dev/null 2>&1
	# 复核真值，只有契约齐了才落标记；不齐留给下一次触发再补（不刷屏、不报错）
	_ok=1
	for _p in /www/index.html /www/ztjm.html; do
		[ -f "$_p" ] && grep -q 'ztjm-entry' "$_p" 2>/dev/null || _ok=0
	done
	[ "$(uci -q get uhttpd.main.index_page 2>/dev/null)" = "index.html" ] || _ok=0
	[ "$_ok" = 1 ] && { mkdir -p /etc/ztjm 2>/dev/null; : > "$SETTLED" 2>/dev/null; }
else
	mkdir -p /etc/ztjm 2>/dev/null
	: > "$SETTLED" 2>/dev/null
fi
exit 0
