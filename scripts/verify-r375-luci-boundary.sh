#!/bin/sh
# R375 · 5.4 仓 R253 建议收口护栏（纯文档/口径级，不碰包体逻辑）
set -u
cd "$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)" || exit 1
fail=0
chk(){ if [ "$1" = 0 ]; then echo "OK  $2"; else echo "FAIL $2"; fail=1; fi; }
G=scripts/gen-release-notes.sh
RM=README.md
LG=修改日志.md
S=package/ztjm-suite/files/usr/lib/lua/luci/view/themes/ztjm
TH=package/luci-theme-ap-wds-ztjm/files/etc/uci-defaults/30_luci-theme-ap-wds-ztjm
grep -q '红灯观察窗口（R375）' "$G" && grep -q 'Press the \[f\] key' "$G" && grep -q 'mesh=255 / pwr=0' "$G" && grep -q '不要凭上电瞬间红灯去改 DTS' "$G"; chk $? "发版说明含红灯 failsafe 观察窗口与判定口径"
grep -q 'LuCI 后台与 ZTJM 界面边界（R375）' "$G" && grep -q 'luci-theme-bootstrap=y' "$G" && grep -q 'themes/ztjm/{header,footer}.htm' "$G"; chk $? "发版说明含两仓主题边界与 R374 兜底模板声明"
grep -q '不写 `mediaurlbase`' "$G" && grep -q '单写者仍归固件侧' "$G"; chk $? "R190/R292 单写者契约未被改写"
[ "$(grep -c 'uci get luci.main.mediaurlbase; ls /usr/lib/lua/luci/view/themes/' "$G")" = 2 ]; chk $? "两组验收串都补 mediaurlbase / themes 定性命令"
[ "$(grep -c 'cat $l/trigger' "$G")" -ge 2 ]; chk $? "两组验收串（含 R381 全链路验收串）都补逐 LED brightness + trigger（下限口径）"
grep -q 'LuCI 后台边界（R375）' "$RM" && grep -q 'luci-theme-bootstrap=y' "$RM"; chk $? "README 同款边界段在位"
grep -q '属固件仓侧分叉' "$RM" && grep -q '不参与运行期决策' "$RM"; chk $? "历史裁剪表如实标注固件仓侧分叉（不改快照真值）"
grep -q '## R375 ·' "$LG" && grep -q '| R375 | 现行 |' "$LG" && grep -q '## R381 · 唯一日志（现行）' "$LG"; chk $? "唯一日志 R375 段保留 / 现行节按轮次推进到 R381"
[ -s "$S/header.htm" ] && [ -s "$S/footer.htm" ] && ! grep -qE '<%|%>' "$S/header.htm"; chk $? "R374 模板仍在位且仍为零 Lua 纯 HTML（互补不回退）"
! grep -q 'uci set luci.main.mediaurlbase' "$TH"; chk $? "30 脚本仍不写 mediaurlbase"
grep -q '^off luci-theme-bootstrap' package/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf; chk $? "插件策略仍对齐 R188 红线快照（只读声明口径不破）"
grep -q 'verify-r375-luci-boundary.sh' scripts/local-check.sh; chk $? "第 83 项护栏已挂 local-check"
[ "$fail" = 0 ] && echo "R375 护栏全过" || echo "R375 护栏有 FAIL"
exit "$fail"
