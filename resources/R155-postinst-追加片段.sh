# ===== R155-SMOOTH-PERF 追加（插在 postinst 里 R153/R154 段之后、guard 标记之前）=====
R155_MARK='R155-SMOOTH-PERF'
if [ -d /www/luci-static/ubnt ] && ! grep -q "$R155_MARK" /www/luci-static/ubnt/cascade.css 2>/dev/null; then
  [ -f /www/luci-static/ubnt/r155-smooth.css ] && cat /www/luci-static/ubnt/r155-smooth.css >> /www/luci-static/ubnt/cascade.css
fi
if [ -d /www/luci-static/vs010-ubnt/css ] && ! grep -q "$R155_MARK" /www/luci-static/vs010-ubnt/css/cascade.css 2>/dev/null; then
  [ -f /www/luci-static/vs010-ubnt/css/r155-smooth.css ] && cat /www/luci-static/vs010-ubnt/css/r155-smooth.css >> /www/luci-static/vs010-ubnt/css/cascade.css
fi
# guard 标记同步推进到 R155（原来若停在 R152/R153，已追加过的 cascade.css 会跳过新段）
sed -i 's/R15[234]-FULLSCREEN-FLUID\|R15[23]-NO-WHITE-BLIND/R155-SMOOTH-PERF/g' /dev/null 2>/dev/null || true
# ==== /R155 ====
