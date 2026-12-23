#!/bin/sh
# AP-WDS-ZTJM R363 候选补丁覆盖：sh 覆盖.sh <主题仓根目录>
# 🔴 本脚本与包内元数据文件【不要】传进主题仓根。
set -eu
SRC=$(cd "$(dirname "$0")" && pwd); D=${1:-.}; cd "$D"
[ -d package/ztjm-suite ] || { echo "❌ $D 不是主题仓根目录"; exit 2; }
cat > "$SRC/.r363_changed" <<'EOF'
package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/ap.htm
package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm
package/ztjm-role/files/usr/sbin/ztjm-role
package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
package/ztjm-suite/files/www/cgi-bin/ztjm-entry
resources-5.4/resources/luci-static/ztjm/ap.htm
resources-6.18/resources/luci-static/ztjm/ap.ut
scripts/verify-display-chain.sh
scripts/verify-ui-entry-routing.sh
EOF
while IFS= read -r f; do [ -n "$f" ] && { mkdir -p "$(dirname "$f")"; cp -f "$SRC/$f" "$f"; }; done < "$SRC/.r363_changed"
rm -f "$SRC/.r363_changed"
echo "[覆盖] R363 已覆盖（9 文件）：登录闸 / apply_lan_pending / AP 去 WDS 按钮 / 型号回退"
bash scripts/verify-offline-boot-ip.sh | tail -2
bash scripts/verify-display-chain.sh | tail -2
bash scripts/verify-ui-entry-routing.sh 2>/dev/null | tail -2 || true
sh -n package/ztjm-role/files/usr/sbin/ztjm-role && echo "引擎 sh -n OK"
sh -n package/ztjm-suite/files/www/cgi-bin/ztjm-entry && echo "入口 CGI sh -n OK"
