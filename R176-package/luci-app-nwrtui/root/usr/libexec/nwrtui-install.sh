#!/bin/sh
# R176-UI-FULL 落地：把 css/js 挂到 LuCI 页头，并写模式标记
# 幂等：guard=R176-UI-FULL，已装则跳过
set -e
GUARD="R176-UI-FULL"
STATIC=/www/luci-static/ubnt
CSS="$STATIC/r176-ui.css"
JS="$STATIC/R176-ui.js"
LUCIFOO=/usr/lib/lua/luci/view/nwrtui_head.htm
[ -d "$STATIC" ] || mkdir -p "$STATIC"

# 1) 资源就位（opkg 安装时已在 $(PKG_INSTALL_DIR)，这里保证运行期存在）
[ -f "$CSS" ] || cp /usr/share/nwrtui/r176-ui.css "$CSS" 2>/dev/null || true
[ -f "$JS" ]  || cp /usr/share/nwrtui/R176-ui.js  "$JS"  2>/dev/null || true

# 2) 页头注入（只加一次）
if [ -f "$LUCIFOO" ] && ! grep -q "$GUARD" "$LUCIFOO"; then
  printf '<style>@import url("/luci-static/ubnt/r176-ui.css");</style><!--%s-->\n' "$GUARD" >> "$LUCIFOO"
  printf '<script src="/luci-static/ubnt/R176-ui.js"></script><!--%s-->\n' "$GUARD" >> "$LUCIFOO"
fi

# 3) 自研页 index-wds.html / index-ap.html 也挂（若存在）
for p in /www/index-wds.html /www/index-ap.html /www/luci-static/ubnt/index-wds.html; do
  [ -f "$p" ] || continue
  grep -q "$GUARD" "$p" && continue
  sed -i "s#</head>#<link rel=\"stylesheet\" href=\"/luci-static/ubnt/r176-ui.css\"><script src=\"/luci-static/ubnt/R176-ui.js\"></script><!--$GUARD--></head>#" "$p"
done

# 4) 备份原文件（patch-opp 复核用）
BK=/etc/nwrtui-backup
mkdir -p "$BK"
for f in /www/index-wds.html /www/index-ap.html /etc/config/wireless; do
  [ -f "$f" ] && [ ! -f "$BK/$(basename "$f").orig" ] && cp "$f" "$BK/$(basename "$f").orig"
done
logger -t nwrtui "R176-UI-FULL installed"
exit 0
