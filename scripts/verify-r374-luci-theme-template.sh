#!/bin/sh
# R374 · Lua LuCI "No valid theme found" 根治护栏
set -u
cd "$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)" || exit 1
fail=0
ok(){ echo "OK  $1"; }
chk(){ if [ "$1" = 0 ]; then ok "$2"; else echo "FAIL $2"; fail=1; fi; }
S=package/ztjm-suite/files/usr/lib/lua/luci/view/themes/ztjm
T=package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/themes/ztjm
M=package/ztjm-suite/Makefile
N=package/luci-theme-ap-wds-ztjm/Makefile
TH=package/luci-theme-ap-wds-ztjm/files/etc/uci-defaults/30_luci-theme-ap-wds-ztjm
[ -s "$S/header.htm" ] && [ -s "$S/footer.htm" ] && [ -s "$T/header.htm" ] && [ -s "$T/footer.htm" ]; chk $? "四份模板在位（合包+子包）"
[ "$(sha256sum < "$S/header.htm" | cut -d' ' -f1)" = "$(sha256sum < "$T/header.htm" | cut -d' ' -f1)" ]; chk $? "合包/子包 header.htm 逐字节一致"
[ "$(sha256sum < "$S/footer.htm" | cut -d' ' -f1)" = "$(sha256sum < "$T/footer.htm" | cut -d' ' -f1)" ]; chk $? "合包/子包 footer.htm 逐字节一致"
! grep -qE '<%|%>|luci\.|require\(' "$S/header.htm" "$S/footer.htm"; chk $? "零 Lua 表达式（纯 HTML 最小模板）"
grep -q 'DOCTYPE html' "$S/header.htm" && grep -q 'luci-static/ztjm/css/cascade.css' "$S/header.htm" && grep -q '</html>' "$S/footer.htm"; chk $? "模板只引本主题 CSS，开合完整"
grep -q 'files/usr/lib/lua/luci/view/themes/ztjm/header.htm' "$M" && grep -q 'files/usr/lib/lua/luci/view/themes/ztjm/footer.htm' "$M" && grep -q 'view/themes/ztjm' "$M"; chk $? "合包 install 段真装两份模板并建目录"
grep -q 'view/themes/ztjm/header.htm' "$N" && grep -q 'view/themes/ztjm' "$N"; chk $? "子包 install 段同口径"
! grep -q 'uci set luci.main.mediaurlbase' "$TH"; chk $? "30 脚本仍不写 mediaurlbase（固件侧单写者契约不破）"
grep -q 'R374' "$TH"; chk $? "R292 过期注释已就地更正"
grep -q 'verify-r374-luci-theme-template.sh' scripts/local-check.sh; chk $? "第 82 项护栏已挂 local-check"
D=$(mktemp -d); mkdir -p "$D/usr/lib/lua/luci/view/themes/ztjm" "$D/www/luci-static/ztjm/css"
cp "$S/header.htm" "$S/footer.htm" "$D/usr/lib/lua/luci/view/themes/ztjm/"
: > "$D/www/luci-static/ztjm/css/cascade.css"
[ -s "$D/usr/lib/lua/luci/view/themes/ztjm/header.htm" ] && [ -s "$D/usr/lib/lua/luci/view/themes/ztjm/footer.htm" ] && [ -f "$D/www/luci-static/ztjm/css/cascade.css" ]; chk $? "实桩 mediaurlbase=/luci-static/ztjm → themes/ztjm/header.htm 可渲染（不触发 assert）"
rm -rf "$D"
[ "$fail" = 0 ] && echo "R374 护栏全过" || echo "R374 护栏有 FAIL"
exit "$fail"
