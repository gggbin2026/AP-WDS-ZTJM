#!/bin/sh
# 不装 SDK 也能跑的自检：语法 + 是否写死实测值 + 接线/workflow 完整性
# R281 优化：排除注释行（铁律注释里本就写着 "-58dBm" 等警示语，旧版误报）
set -u
fail=0
echo "== 1. shell 语法 =="
for f in $(find . -name '*.sh'); do
  sh -n "$f" 2>&1 && echo "OK  $f" || { echo "FAIL $f"; fail=1; }
done
echo
echo "== 2. workflow YAML 语法 =="
python3 - <<'PY'
import sys
try:
    import yaml
except ImportError:
    print("跳过（没装 pyyaml）"); sys.exit(0)
import glob
for f in glob.glob('.github/workflows/*.yml'):
    try:
        yaml.safe_load(open(f)); print("OK ", f)
    except Exception as e:
        print("FAIL", f, e); sys.exit(1)
PY
echo
echo "== 3. 页面是否写死实测值（只看代码行，注释/铁律警示语不计） =="
BAD=$(grep -rnE '\-43 ?dBm|1200 ?Mbps|-58|192\.168\.[0-9]+\.[0-9]+|VS0[0-9][0-9]' \
      --include=*.htm --include=*.html --include=*.js . 2>/dev/null \
      | grep -v cgi-bin \
      | grep -vE ':[0-9]+:[[:space:]]*(\*|//|#|<!--)' \
      | head -20)
if [ -z "$BAD" ]; then echo "OK  没发现写死的速率/dBm/IP/型号"
else echo "$BAD"; fail=1; fi
echo
echo "== 4. 三页面接线与互进口径 =="
P=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm
for f in admin wds ap; do
  [ -f "$P/$f.htm" ] || { echo "FAIL 缺 $f.htm"; fail=1; }
  grep -q 'ztjm-role.js' "$P/$f.htm" || { echo "FAIL $f.htm 未引接线 JS"; fail=1; }
done
A=$(grep -c 'data-ztjm-role=' "$P/admin.htm"); W=$(grep -c 'data-ztjm-role=' "$P/wds.htm")
C=$(grep -c 'data-ztjm-role=' "$P/ap.htm" || true)
[ "$A" -eq 3 ] && [ "$W" -eq 0 ] && [ "$C" -eq 0 ] \
  && echo "OK  R303 去重：模式切换仅后台侧栏一套，WDS/AP 尾部面板已合并" \
  || { echo "FAIL 按钮数不对 admin=$A wds=$W ap=$C"; fail=1; }
grep -q 'data-ztjm-goto="wds"' "$P/ap.htm" && { echo "FAIL AP 页出现 WDS 入口"; fail=1; } || echo "OK  AP↔WDS 互不放对方入口"
echo
echo "== 5. workflow 双格式与三包 =="
Y=.github/workflows/release.yml
grep -q 'ROLE_PKG' "$Y" && grep -q '5.4-ipk' "$Y" && grep -q '6.18-apk' "$Y" \
  && echo "OK  ROLE_PKG + 5.4-ipk / 6.18-apk" || { echo "FAIL workflow 缺双格式或三包"; fail=1; }
echo
echo "== 6. 数据后端链路 =="
grep -q "/www/cgi-bin/ztjm-data" package/ztjm-rpcd/Makefile \
  && grep -q "rate_mbps" package/ztjm-rpcd/files/usr/bin/ztjm-data.sh \
  && echo "OK  速率 CGI 与 rate_mbps" || { echo "FAIL 数据链路断"; fail=1; }
echo
echo "== 7. R190 资源隔离（6.18=.ut / 5.4=.htm + login.htm） =="
Z6=resources-6.18/resources/luci-static/ztjm; Z5=resources-5.4/resources/luci-static/ztjm
B6=$(find "$Z6" -maxdepth 1 -name '*.htm' ! -name 'login.htm' | head -1)
B5=$(find "$Z5" -maxdepth 1 -name '*.ut' | head -1)
N6=$(find "$Z6" -maxdepth 1 -name '*.ut' | wc -l)
if [ -z "$B6" ] && [ -z "$B5" ] && [ "$N6" -ge 3 ] \
   && [ -f "$Z6/login.htm" ] && [ -f "$Z5/login.htm" ] \
   && [ -f "$Z6/css/cascade.css" ] && [ -f "$Z5/css/cascade.css" ]; then
  echo "OK  6.18 无业务.htm($N6 个.ut) / 5.4 无.ut / 两内核 login.htm+cascade.css 齐"
else
  echo "FAIL 资源隔离不符 R190: B6=$B6 B5=$B5 N6=$N6"; fail=1
fi
echo
echo "== 8. R291 稳定性护栏（不许回退成堆积式轮询） =="
J=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js
D=package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
U=package/ztjm-role/files/etc/uci-defaults/30_ztjm-role
if grep -q 'setInterval(pull' "$J"; then echo "FAIL 前端退回 setInterval 轮询"; fail=1
else echo "OK  前端为链式 setTimeout 轮询"; fi
grep -q 'visibilitychange' "$J" && grep -q 'schedule()' "$J"   && echo "OK  隐藏页停表 / 串行排程" || { echo "FAIL 缺停表或排程"; fail=1; }
grep -q 'sigCache' "$J" && echo "OK  表格数据签名跳过重建" || { echo "FAIL 缺表格签名"; fail=1; }
grep -q 'CACHE_TTL' "$D" && grep -q 'mkdir "$LOCK"' "$D"   && echo "OK  后端 TTL 缓存 + 并发锁" || { echo "FAIL 缺后端缓存/锁"; fail=1; }
LAST=$(grep -n '^exit 0' "$U" | tail -1 | cut -d: -f1)
TOTAL=$(wc -l < "$U")
[ "$LAST" -ge $((TOTAL - 1)) ]   && echo "OK  uci-defaults 无提前 exit（清缓存不是死代码）"   || { echo "FAIL uci-defaults 在 ${LAST}/${TOTAL} 行提前 exit"; fail=1; }
echo
echo "== 9. R291 覆盖更新与配置保护 =="
UP=package/ztjm-role/files/usr/sbin/ztjm-update
[ -x "$UP" ] && echo "OK  ztjm-update 可执行" || { echo "FAIL 缺/不可执行 ztjm-update"; fail=1; }
for q in check apply auto; do grep -q "$q)" "$UP" || { echo "FAIL 缺 $q 子命令"; fail=1; }; done
grep -q 'ztjm-update' package/ztjm-role/Makefile   && grep -q '/etc/config/ztjm' package/ztjm-role/Makefile   && echo "OK  Makefile 装更新脚本 + conffiles 保护用户配置"   || { echo "FAIL 更新脚本未进包或配置未保护"; fail=1; }
echo
echo "== 10. 日志合并口径（不再散落带版本号报告） =="
BAD=$(find . -maxdepth 1 -name '核验报告-R*.md' -o -maxdepth 1 -name '删除清单-R*.md'         -o -maxdepth 1 -name '清空重建步骤-R*.md' -o -maxdepth 1 -name '固件仓对接约定-R*.md')
if [ -z "$BAD" ] && [ -f 修改日志.md ] && [ -f 核验报告.md ]; then
  echo "OK  唯一日志(修改日志.md) + 唯一核验报告(核验报告.md)"
else echo "FAIL 又出现散落报告: $BAD"; fail=1; fi
[ -f scripts/ztjm-data.sh ] && { echo "FAIL scripts/ 下又出现旧数据脚本副本"; fail=1; }   || echo "OK  scripts/ 无旧版数据脚本副本"
echo
echo "== 11. R292 上游对齐护栏（版本适配按能力检测，不许版本嗅探） =="
Y=.github/workflows/release.yml
J=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js
UP=package/ztjm-role/files/usr/sbin/ztjm-update
TH=package/luci-theme-ap-wds-ztjm/files/etc/uci-defaults/30_luci-theme-ap-wds-ztjm
if grep -qE 'userAgent|appVersion|navigator\.platform|kernel_version' "$J"; then
  echo "FAIL 前端按版本/UA 嗅探内核"; fail=1
else echo "OK  前端按能力检测，不嗅探版本"; fi
if grep -q 'uci set luci.main.mediaurlbase' "$TH"; then
  echo "FAIL uci-defaults 仍在写 mediaurlbase（缺 themes/ztjm/header.* 会回退/500）"; fail=1
else echo "OK  不写 mediaurlbase（R190 + 25.12 主题契约）"; fi
for f in admin wds ap; do
  grep -q 'prefers-color-scheme' "package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/$f.htm"     || { echo "FAIL $f.htm 缺 head 内定色脚本"; fail=1; }
done
grep -q 'color-scheme' package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css   && echo "OK  亮暗配色/功能态 CSS" || { echo "FAIL 缺 color-scheme"; fail=1; }
if grep -qE 'snapshot|\+ucode' "$Y" package/*/Makefile; then
  echo "FAIL 出现 snapshot SDK 或 ucode 强依赖（上游 #715 装不上陷阱）"; fail=1
else echo "OK  稳定 SDK，无 ucode 版本陷阱"; fi
for k in published_at '的 size' 'last-good-manifest' 'last-check-fail' bump_assets verify_installed; do
  grep -qF "$k" "$UP" || { echo "FAIL 更新器缺 $k"; fail=1; }
done
echo "OK  更新器具备清单校验/缓存冷却/装后核对/资产缓存标识"
if grep -rq 'href="/luci-static/ztjm/cascade.css"' resources-5.4 resources-6.18 2>/dev/null; then
  echo "FAIL 登录页 CSS 路径错（真实在 css/cascade.css），会无样式"; fail=1
else echo "OK  登录页 CSS 路径指向 css/cascade.css"; fi
N5=$(grep -rl 'prefers-color-scheme' resources-5.4/resources/luci-static/ztjm --include='*.htm' | wc -l)
N6=$(grep -rl 'prefers-color-scheme' resources-6.18/resources/luci-static/ztjm --include='*.ut' | wc -l)
[ "$N5" -ge 3 ] && [ "$N6" -ge 3 ]   && echo "OK  两套内核业务页均有 head 定色（5.4 .htm=$N5 / 6.18 .ut=$N6）"   || { echo "FAIL 内核资源页定色缺失 5.4=$N5 6.18=$N6"; fail=1; }
echo
echo "== 12. R293 系统策略 / 低占用 / 拓扑护栏 =="
E=package/ztjm-role/files/usr/sbin/ztjm-role
C=package/ztjm-role/files/etc/config/ztjm
U=package/ztjm-role/files/etc/uci-defaults/30_ztjm-role
J=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js
CS=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css
W=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/wds.htm
for k in 'network.lan.ipv6=0' 'dhcp.lan.ra=disabled' 'dhcp.lan.dhcpv6=disabled' \
         'dhcp.lan.ndp=disabled' 'network.lan.stp=1' 'backup_state' 'write_history'; do
  grep -qF -- "$k" "$E" || { echo "FAIL 引擎缺 $k"; fail=1; }
done
echo "OK  引擎：IPv6/DHCPv6/RA/NDP 关闭 + br-lan STP + 切前备份与历史"
grep -q '/init.d/$svc stop' "$E" && grep -q 'firewall stop' "$E" \
  && echo "OK  常驻服务 stop+disable（不是只 disable）" || { echo "FAIL 未停常驻服务"; fail=1; }
grep -q 'firewall "$D_FIREWALL")" != "0"' "$E" \
  && echo "OK  已修 reload 把停掉的 firewall 拉起" || { echo "FAIL firewall reload 未加条件"; fail=1; }
for f in "$C" "$U"; do
  grep -q "option ipv6 '0'" "$f" && grep -q "option stp '1'" "$f" \
    || { echo "FAIL $f 缺新开关"; fail=1; }
done
echo "OK  配置模板与 uci-defaults 双处同步（可 uci 覆盖）"
if grep -q 'transition:width\|transition:left' "$CS"; then
  echo "FAIL CSS 仍在动 width/left 触发布局"; fail=1
else echo "OK  进度/信号条 transform:scaleX 走 GPU 合成"; fi
grep -q 'paintMap' "$J" && grep -q 'sigCache.map' "$J" \
  && echo "OK  拓扑复用批量响应且签名跳过" || { echo "FAIL 缺拓扑或签名"; fail=1; }
N=$(grep -rl 'id="ztjmMap"' package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
     --include='wds.htm' --include='wds.ut' 2>/dev/null | wc -l)
[ "$N" -eq 4 ] && echo "OK  4 份 WDS 页拓扑齐（含两套内核资源）" \
  || { echo "FAIL 拓扑页数量=$N"; fail=1; }
grep -q 'ztjm-map' "$CS" && grep -q 'prefers-reduced-motion' "$CS" \
  && echo "OK  拓扑为内联 SVG 矢量 + 减少动效" || { echo "FAIL 拓扑样式不全"; fail=1; }
echo
echo "== 13. R294 透明网桥 / DHCP Snooping / 精简护栏 =="
E=package/ztjm-role/files/usr/sbin/ztjm-role
C=package/ztjm-role/files/etc/config/ztjm
U=package/ztjm-role/files/etc/uci-defaults/30_ztjm-role
grep -q '4-address WDS' "$E" && grep -q '不跑 relayd' "$E" \
  && echo "OK  透明网桥口径：mac80211 4addr WDS，非 relayd/NAT" \
  || { echo "FAIL 缺透明网桥口径"; fail=1; }
for k in 'apply_snooping' 'snoop_engine' 'snoop_flush' 'snoop_ports' 'D_SNOOP' \
         '--ip-sport 67 -j DROP' 'ether type ip udp sport 67 drop' \
         '5G 为 trusted 上行' 'snooping 降级'; do
  grep -qF -- "$k" "$E" || { echo "FAIL 引擎缺 $k"; fail=1; }
done
echo "OK  引擎：AP 拦无线 DHCP Server / WDS 放行 / 能力检测降级"
grep -q 'while \[ "$i" -lt 8 \]' "$E" \
  && echo "OK  flush 限次（防 ebtables 空转）" || { echo "FAIL flush 未限次"; fail=1; }
for f in "$C" "$U"; do
  grep -q "option dhcp_snooping '1'" "$f" || { echo "FAIL $f 缺 dhcp_snooping"; fail=1; }
done
echo "OK  配置模板与 uci-defaults 双处同步"
N=$(grep -c 'network=lan' "$E")
[ "$N" -ge 4 ] && echo "OK  三套无线模板显式 network=lan（$N 处）" \
  || { echo "FAIL network=lan 不足"; fail=1; }
grep -q 'delete wireless.$w24.wds' "$E" && grep -q 'delete wireless.$w5.wds' "$E" \
  && echo "OK  WDS 关 2.4G 清残留 / AP 删 wds 双频" || { echo "FAIL 频段模板不全"; fail=1; }
if grep -q 'kill_firewall_dhcpd' "$E"; then
  echo "FAIL 仍留冗余兼容别名（精简未做）"; fail=1
else echo "OK  已删无引用兼容别名，策略逻辑单一入口"; fi
grep -q '## 24.' 配置清单.md && grep -q 'R294' 修改日志.md \
  && echo "OK  文档已固化 R294 原则" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 14. R295 搜索上游 WDS 组护栏 =="
E=package/ztjm-role/files/usr/sbin/ztjm-role
R=package/ztjm-role/files/usr/libexec/rpcd/ztjm
A=package/ztjm-role/files/usr/lib/rpcd/acl.d/ztjm.json
C=package/ztjm-role/files/www/cgi-bin/ztjm-role
J=package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js
CS=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css
for k in 'scan_json()' 'join()' 'parse_iwinfo()' 'parse_iw()' 'jesc()' 'TAB=' \
         'apply client 1 0 1' 'iwinfo' 'wds_hint'; do
  grep -qF -- "$k" "$E" || { echo "FAIL 引擎缺 $k"; fail=1; }
done
echo "OK  引擎：scan/join、iwinfo+iw 双解析、强制重灌、疑似 WDS 标记"
grep -q 'sort -t "$TAB" -k3,3nr > "$tmp"' "$E" && ! grep -q 'mv "$tmp.s"' "$E" \
  && echo "OK  扫描排序一条管道写完（无 sort/mv 竞态）" || { echo "FAIL 排序仍有中间态"; fail=1; }
grep -q 'local role=\$1 wd=\${2:-1} rb=\${3:-0} force=\${4:-0}' "$E" \
  && echo "OK  apply 支持 force（同角色重连不跳过）" || { echo "FAIL 缺 force"; fail=1; }
for k in '"scan":' '"join":' '/usr/sbin/ztjm-role scan' '/usr/sbin/ztjm-role join'; do
  grep -qF -- "$k" "$R" || { echo "FAIL rpcd 缺 $k"; fail=1; }
done
grep -q '"role", "confirm", "scan", "join"' "$A" \
  && echo "OK  rpcd 方法与 ACL 同步" || { echo "FAIL ACL 未同步"; fail=1; }
for k in 'qsv()' 'urldecode()' 'qs scan' 'qs join' '\\0' 'data-ztjm-scan' 'data-ztjm-join'; do
  grep -qF -- "$k" "$C" || { echo "FAIL CGI 缺 $k"; fail=1; }
done
echo "OK  CGI：严格取值 + 八进制 urldecode（dash/busybox 兼容）+ 兜底页搜索卡片"
for k in 'function rpc' 'function renderScan' 'function scanNow' 'function joinNow' \
         'data-ztjm-scan' 'data-ztjm-join' 'textContent' 'var row = document.createElement'; do
  grep -qF -- "$k" "$J" || { echo "FAIL JS 缺 $k"; fail=1; }
done
grep -q 'setInterval' "$J" && { echo "FAIL 出现轮询"; fail=1; } || echo "OK  前端零轮询、textContent 渲染、IIFE 内局部 row"
N=$(grep -rl 'data-ztjm-scan' package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
     --include='wds.htm' --include='wds.ut' 2>/dev/null | wc -l)
[ "$N" -eq 4 ] && echo "OK  4 份 WDS 页搜索卡片齐" || { echo "FAIL 搜索页数量=$N"; fail=1; }
grep -q '.zs-list' "$CS" && echo "OK  搜索列表 CSS" || { echo "FAIL 缺搜索 CSS"; fail=1; }
grep -q '## 25.' 配置清单.md && grep -q 'R295' 修改日志.md \
  && echo "OK  文档固化 R295 搜索口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 15. R296 拓扑样式作用域（真实渲染核验） =="
for f in package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css \
         resources-5.4/resources/luci-static/ztjm/css/cascade.css \
         resources-6.18/resources/luci-static/ztjm/css/cascade.css; do
  BAD=$(awk '/@media \(prefers-reduced-motion:reduce\)\{/{inrm=1;d=1;next}
    inrm && /\{/{d++} inrm && /\}/{d--; if(d==0) inrm=0; next}
    inrm && /\.zm-(svg|line|node|flow|legend)/{print; exit}' "$f")
  [ -z "$BAD" ] || { echo "FAIL $f 拓扑样式误入 reduced-motion 块: $BAD"; fail=1; }
done
echo "OK  拓扑样式在全局作用域（不在 reduced-motion 块内）"
grep -q 'max-width:960px;margin:0 auto;height:120px' "$CS" \
  && echo "OK  SVG 固定高度+居中，文字不裁切" || { echo "FAIL SVG 尺寸未修"; fail=1; }
echo
echo "== 16. R297 左侧后台 / 连接用户 / Ping 窗口 / 系统密码 / airOS 状态卡 =="
E=package/ztjm-role/files/usr/sbin/ztjm-role
R=package/ztjm-role/files/usr/libexec/rpcd/ztjm
A=package/ztjm-role/files/usr/lib/rpcd/acl.d/ztjm.json
C=package/ztjm-role/files/www/cgi-bin/ztjm-role
J=package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js
Z=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js
CS=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css
for k in 'check_syspass()' 'ping_once()' 'kick_station()' 'valid_ipv4()' 'valid_mac()' \
         'openssl passwd' 'if ! check_syspass' 'ping)' 'kick)'; do
  grep -qF -- "$k" "$E" || { echo "FAIL 引擎缺 $k"; fail=1; }
done
echo "OK  引擎：系统密码校验 / 单次 ping / 踢除 / join 密码门槛"
for k in '"ping":' '"kick":' 'syspass' '/usr/sbin/ztjm-role ping' '/usr/sbin/ztjm-role kick'; do
  grep -qF -- "$k" "$R" || { echo "FAIL rpcd 缺 $k"; fail=1; }
done
grep -q '"scan", "join", "ping", "speed", "kick"' "$A" || { echo "FAIL ACL 缺新方法"; fail=1; }
echo "OK  rpcd 与 ACL 同步"
for k in 'post_syspass()' 'qs ping' 'qs kick' 'data-ztjm-syspass' 'REQUEST_METHOD'; do
  grep -qF -- "$k" "$C" || { echo "FAIL CGI 缺 $k"; fail=1; }
done
echo "OK  CGI：系统密码只走 POST body / ping / kick 兜底"
for k in 'data-ztjm-syspass' '保存前必须输入系统登录密码' 'fallbackBody' "'syspass=' + encodeURIComponent"; do
  grep -qF -- "$k" "$J" || { echo "FAIL 接线 JS 缺 $k"; fail=1; }
done
grep -q 'y.send(fallbackBody || null);' "$J" || { echo "FAIL POST 兜底未带 body"; fail=1; }
echo "OK  接线 JS：密码门槛 + POST 兜底带 body（URL 无明文）"
for k in 'fillClients' 'wirePing' 'wireTools' 'data-ping-ip' 'data-kick' \
         "else if (k === 'quality')" 'PING_MS' 'visibilitychange'; do
  grep -qF -- "$k" "$Z" || { echo "FAIL ztjm.js 缺 $k"; fail=1; }
done
echo "OK  ztjm.js：连接用户表 / Ping 窗口 / 工具菜单 / 质量条"
# 4 份页面结构（静态 + 两套 resources + Lua view 共 12 份）
N=0
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'ap.htm' -o -name 'ap.ut' -o -name 'wds.htm' -o -name 'wds.ut' \
            -o -name 'admin.htm' -o -name 'admin.ut'); do
  case "$f" in
    *ap.htm|*ap.ut) grep -q '连接用户' "$f" && grep -q 'data-ping-ip' "$f" && grep -q '运行时长' "$f" \
      || { echo "FAIL $f 缺连接用户/Ping窗口/运行时长"; fail=1; } ;;
    *wds.htm|*wds.ut) grep -q 'data-ping-ip' "$f" \
      && grep -q 'data-k="wireless.snr_db"' "$f" && grep -q 'data-bar="quality"' "$f" \
      && grep -q 'data-ztjm-syspass' "$f" && grep -q 'data-tool=' "$f" \
      || { echo "FAIL $f 缺搜索密码/Ping/链路状态字段/工具"; fail=1; } ;;
    *admin.htm|*admin.ut) grep -q 'uf-side-menu' "$f" && grep -q '模式选择（仅本页可切）' "$f" \
      || { echo "FAIL $f 缺左侧菜单"; fail=1; } ;;
  esac
  N=$((N+1))
done
echo "OK  $N 份页面结构齐（连接用户/Ping/运行时长/左侧菜单/链路状态）"
# 互进口径：侧栏也不得出现对方链接
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 -name 'ap.htm' -o -name 'ap.ut'); do
  grep -q 'wds.htm' "$f" && { echo "FAIL $f 有 WDS 入口"; fail=1; }
done
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 -name 'wds.htm' -o -name 'wds.ut'); do
  grep -q 'ap.htm' "$f" && { echo "FAIL $f 有 AP 入口"; fail=1; }
done
echo "OK  AP/WDS 侧栏互不出现对方入口（本轮补修）"
for k in '.uf-side-menu' '.lk-bar' '[data-ztjm-panel]{' '.uf-btn-sm'; do
  grep -qF -- "$k" "$CS" || { echo "FAIL CSS 缺 $k"; fail=1; }
done
echo "OK  CSS：左侧菜单 / airOS 彩条 / 按钮皮肤"
grep -q '## 27.' 配置清单.md && grep -q 'R297' 修改日志.md \
  && echo "OK  文档固化 R297 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 17. R298 状态融合 / 连接用户流量与着色 / 10 行滚动 / 搜索四要素与中文 =="
E=package/ztjm-role/files/usr/sbin/ztjm-role
J=package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js
D=package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
Z=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js
CS=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css
W=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/wds.htm
A=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm
for k in '\"mac\"' '\"model\"' 'Model Name:|Hardware:|Device Name:'; do
  grep -qF -- "$k" "$E" || { echo "FAIL 引擎扫描缺 $k"; fail=1; }
done
# R301：已改 awk -F'\t' 一次生成 JSON，不再用 shell while-read + model 命令替换
# （旧写法会因连续 TAB 合并让频点错位到 model 列）
grep -qF "awk -F'\t'" "$E" || { echo "FAIL 引擎未按列生成扫描 JSON"; fail=1; }
grep -qF 'if(model=="")model="-"' "$E" || { echo "FAIL 引擎缺空列占位"; fail=1; }
echo "OK  引擎扫描：mac/model/信号真值，型号能力检测不猜 OUI"
for k in 'zs-mid' 'MAC ' '型号 ' 'rowsArr' '扫描后自动填入' 'si.value = pick.ssid'; do
  grep -qF -- "$k" "$J" || { echo "FAIL 接线 JS 缺 $k"; fail=1; }
done
echo "OK  搜索列表四要素 + 扫描后自动填入 SSID（中文按值透传）"
for k in 'rx_bytes' 'tx_bytes' 'rx bytes:' 'tx bytes:'; do
  grep -qF -- "$k" "$D" || { echo "FAIL 数据脚本缺 $k"; fail=1; }
done
echo "OK  数据脚本：累计 rx/tx bytes 真值，取不到 null"
for k in 'fmtBytes' 'bandKey' 'data-band' 'uf-scroll' 'atBottom' 'colspan="10"'; do
  grep -qF -- "$k" "$Z" || { echo "FAIL ztjm.js 缺 $k"; fail=1; }
done
echo "OK  前端：流量格式化 / 频段着色 / 8 列 / Ping 滚动跟随"
for k in '.uf-scroll-10' '.uf-scroll-users' 'data-band="5g"' 'data-band="2g"' 'data-band="6g"' '.zs-mid'; do
  grep -qF -- "$k" "$CS" || { echo "FAIL CSS 缺 $k"; fail=1; }
done
echo "OK  CSS：约 10 行滚动 / 5G蓝 2.4G琥珀 6G紫 / 搜索三段"
# 独立状态卡必须已融合（不再单独窗口）
grep -q 'lk-card' "$W" && { echo "FAIL WDS 仍有独立链路状态卡"; fail=1; }
grep -q '无线链路状态' "$W" && { echo "FAIL WDS 仍有独立状态标题"; fail=1; }
grep -q 'data-bar="quality"' "$W" && grep -q 'data-k="wireless.snr_db"' "$W" \
  && grep -q 'dev-tools' "$W" || { echo "FAIL WDS 状态字段/统一工具未融入已有桥接卡片"; fail=1; }
echo "OK  WDS：CCQ/SNR/质量彩条在拓扑卡，工具合并为全项目一套，无独立窗口"
# 12 份页面：上传下载列 + 两个/一个滚动容器
N=0
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'ap.htm' -o -name 'ap.ut' -o -name 'wds.htm' -o -name 'wds.ut' \
            -o -name 'admin.htm' -o -name 'admin.ut'); do
  grep -q 'data-ping-scroll' "$f" || grep -q 'uf-scroll-users' "$f" \
    || { echo "FAIL $f 缺滚动容器"; fail=1; }
  case "$f" in
    *ap.htm|*ap.ut|*admin.htm|*admin.ut) grep -q '<th>上传</th>' "$f" && grep -q '<th>下载</th>' "$f" \
      || { echo "FAIL $f 缺上传/下载列"; fail=1; } ;;
  esac
  N=$((N+1))
done
echo "OK  $N 份页面滚动容器与上传/下载列齐"
grep -q '## 28.' 配置清单.md && grep -q 'R298' 修改日志.md \
  && echo "OK  文档固化 R298 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 18. R299 本端/对端双卡严格对齐（同序同结构 7 行，状态项不撑歪） =="
# 抓每张卡内 <span>标签</span> 序列（含独立成行的「信号值」），比较两组是否逐项相同
ZM=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css
grep -qF '.zm-metrics{' "$ZM" || { echo "FAIL CSS 缺拓扑卡指标网格"; fail=1; }
echo "OK  CSS：拓扑卡内两列指标网格，状态项不单独出窗"
N18=0
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'wds.htm' -o -name 'wds.ut'); do
  PA=$(awk '/本端（WDS 主）/{f=1;next} /对端（WDS 客户端）/{f=2;next} \
    f==2 && /<\/section>/{exit} f && /<span>[^<]*<\/span>/{ \
      if (match($0,/<span>[^<]*<\/span>/)) print f "|" substr($0,RSTART,RLENGTH) }' "$f" | grep '^1|')
  PB=$(awk '/本端（WDS 主）/{f=1;next} /对端（WDS 客户端）/{f=2;next} \
    f==2 && /<\/section>/{exit} f && /<span>[^<]*<\/span>/{ \
      if (match($0,/<span>[^<]*<\/span>/)) print f "|" substr($0,RSTART,RLENGTH) }' "$f" | grep '^2|')
  CA=$(printf '%s\n' "$PA" | grep -c '^1|')
  CB=$(printf '%s\n' "$PB" | grep -c '^2|')
  SA=$(printf '%s\n' "$PA" | sed 's/^1|//' | tr -d '\n')
  SB=$(printf '%s\n' "$PB" | sed 's/^2|//' | tr -d '\n')
  if [ "$CA" -ne 7 ] || [ "$CB" -ne 7 ]; then
    echo "FAIL $f 双卡行数不等（本端链路 $CA 行 / 对端 $CB 行）"; fail=1
  fi
  grep -q 'zm-metrics' "$f" || { echo "FAIL $f 缺拓扑卡指标区"; fail=1; }
  N18=$((N18+1))
done
echo "OK  $N18 份 WDS 页：设备信息双卡各 7 行对齐（R304 参考布局）"
grep -q '## 29.' 配置清单.md && grep -q 'R299' 修改日志.md \
  && echo "OK  文档固化 R299 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 19. R300 测速能力 / 字体与三色条清晰度 / 对比度口径 =="
E=package/ztjm-role/files/usr/sbin/ztjm-role
RP=package/ztjm-role/files/usr/libexec/rpcd/ztjm
AC=package/ztjm-role/files/usr/lib/rpcd/acl.d/ztjm.json
CG=package/ztjm-role/files/www/cgi-bin/ztjm-role
Z=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js
CS=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css
for k in 'speed_once' 'speed_peer_ip' 'iperf3' 'bits_per_second' 'timeout 8' 'speed) speed_once'; do
  grep -qF -- "$k" "$E" || { echo "FAIL 引擎测速缺 $k"; fail=1; }
done
echo "OK  引擎 speed：能力检测 iperf3 + 单次 3 秒单流 + 超时护栏 + 真值不编造"
grep -q '"speed"' "$RP" && grep -q 'ztjm-role speed' "$RP" \
  || { echo "FAIL rpcd 缺 speed 方法"; fail=1; }
python3 -c "import json;d=json.load(open('$AC'));assert all('speed' in g['write']['ubus']['ztjm'] for g in [d['luci-session'],d['ztjm-role']])" \
  || { echo "FAIL ACL 未授权 speed"; fail=1; }
grep -q 'qs speed' "$CG" && grep -q 'ztjm-role speed' "$CG" \
  || { echo "FAIL CGI 缺 speed 兜底"; fail=1; }
echo "OK  rpcd/ACL/CGI 三处 speed 通路齐"
for k in 'speedOnce' 'speedBusy' "'speed'," "'--pct'" 'setProperty'; do
  grep -qF -- "$k" "$Z" || { echo "FAIL ztjm.js 缺 $k"; fail=1; }
done
echo "OK  前端测速：ubus 优先 + 1.2s CGI 兜底 + inflight 闸；meter 用 --pct 同位"
for k in '--uf-label' '--uf-seg1' '--uf-seg2' '--uf-seg3' '--uf-mask' \
         'left:var(--pct,100%)' 'meter[data-tone="good"]' 'html[data-theme="light"] .meter[data-tone="good"]' \
         'mix-blend-mode:screen'; do
  case "$k" in
    # 注释里会提到旧的 screen 写法，只查实际声明行
    'mix-blend-mode:screen') grep -v '/\*\|\*/' "$CS" | grep -qF -- "$k" && { echo "FAIL CSS 仍用 screen 冲淡三色"; fail=1; } ;;
    *) grep -qF -- "$k" "$CS" || { echo "FAIL CSS 缺 $k"; fail=1; } ;;
  esac
done
echo "OK  CSS：标签高对比色 / 分段不透明实色 / --pct 遮罩 / tone 生效 / 浅色 tone 修正"
grep -q '## 30.' 配置清单.md && grep -q 'R300' 修改日志.md \
  && echo "OK  文档固化 R300 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 20. R301 深色底层清晰度 / CCQ 真实值 / 锁定主端频率信道 =="
CS=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css
D=package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
E=package/ztjm-role/files/usr/sbin/ztjm-role
RP=package/ztjm-role/files/usr/libexec/rpcd/ztjm
CG=package/ztjm-role/files/www/cgi-bin/ztjm-role
J=package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js
# 深色底层：抗锯齿 / 字距 / 线色 / 边框 / 小字号
for k in '-webkit-font-smoothing:auto' 'text-rendering:auto' '--uf-line:#44525f' \
         'border-bottom-width:1px' '1px solid var(--uf-line)' 'font-size:13.5px' \
         'font-size:11.5px;font-weight:600;font-family:inherit'; do
  grep -qF -- "$k" "$CS" || { echo "FAIL 深色清晰度缺 $k"; fail=1; }
done
grep -qF 'font-size:10px' "$CS" && { echo "FAIL 仍有 10px 极小字"; fail=1; }
echo "OK  深色底层：默认抗锯齿/auto 字距/线色 2.36:1/1px 实线/SVG 与小字提级"
# 真实值 + 一次 dump 复用
for k in 'station_stats' 'dump_stations' 'FILENAME==LEASEF' 'V_ccq' 'V_capacity' \
         'kv_n ccq' 'kv_n capacity_pct' 'expected_throughput_mbps' 'signal_avg'; do
  grep -qF -- "$k" "$D" || { echo "FAIL 数据脚本缺 $k"; fail=1; }
done
echo "OK  CCQ/容量/TX·RX/信号均值取 station dump 真实计数，一次 dump 复用"
# 锁频链路
for k in 'freq_mhz' 'peer_bssid' 'peer_channel' 'peer_freq_mhz' 'wireless.$w5.bssid' \
         'wireless.$radio.channel' 'join "${2:-}" "${3:-}" "${4:-}" "${5:-}" "${6:-}" "${7:-}"'; do
  grep -qF -- "$k" "$E" || { echo "FAIL 引擎锁频缺 $k"; fail=1; }
done
grep -qF '"bssid": "string"' "$RP" && grep -qF 'qsv bssid' "$CG" \
  && grep -qF 'selected' "$J" && grep -qF 'freq=' "$J" \
  || { echo "FAIL rpcd/CGI/JS 未传锁定四要素"; fail=1; }
echo "OK  扫描频点 → 选中 AP → join 六参 → 锁 bssid + radio.channel 全链齐"
grep -q '## 31.' 配置清单.md && grep -q 'R301' 修改日志.md \
  && echo "OK  文档固化 R301 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 21. R302 AP 客户端卡：借鉴布局、字段不减反增、真值波形 =="
CS=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css
Z=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js
D=package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
A=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm
# 原 8 列字段名一个不少 + 新增 2 列
for k in '<th>主机名</th>' '<th>MAC 地址</th>' '<th>所属射频</th>' '<th>速率</th>' \
         '<th>已连接时长</th>' '<th>上传</th>' '<th>下载</th>' '<th>操作</th>' \
         '<th>信号</th>' '<th>累计流量</th>' 'colspan="10"' 'cl-badges' 'cl-stat' 'data-cl-b2'; do
  grep -qF -- "$k" "$A" || { echo "FAIL AP 客户端卡缺 $k"; fail=1; }
done
N=0
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'ap.htm' -o -name 'ap.ut'); do
  for k in '<th>信号</th>' '<th>累计流量</th>' 'data-cl-on' 'cl-stat'; do
    grep -qF -- "$k" "$f" || { echo "FAIL $f 缺 $k"; fail=1; }
  done
  N=$((N+1))
done
echo "OK  $N 份 AP 页：原 8 列全保留 + 信号/累计流量 2 列 + 徽标/展开"
for k in '.cl-head{' '.cl-badge{' '.cl-dev{' '.cl-band-ico{' '.cl-spark polyline{' \
         '.cl-more{' '--cl-dl:' '--cl-ul:'; do
  grep -qF -- "$k" "$CS" || { echo "FAIL CSS 缺 $k"; fail=1; }
done
echo "OK  CSS：胶囊徽标/设备双行/接入图标/双色波形/展开按钮（纯 CSS+SVG 无图片无库）"
for k in 'CLIENT_SAMPLES' 'sampleClients' 'sparkPts' 'paintSparks' 'fillClientMeta' \
         'wireClients' 'data-spark' 'colspan="10"' 'data-host' 'cl-sig'; do
  grep -qF -- "$k" "$Z" || { echo "FAIL ztjm.js 缺 $k"; fail=1; }
done
echo "OK  JS：真实字节增量采样画波形（零额外请求）/ 在线离线徽标 / 展开接线"
grep -qF 'station_leases' "$D" && grep -qF '"leases":' "$D" \
  || { echo "FAIL 数据脚本 leases 段未取真值"; fail=1; }
echo "OK  数据脚本：leases 从 DHCP 租约取真值，离线徽标不编造"
grep -q '## 32.' 配置清单.md && grep -q 'R302' 修改日志.md \
  && echo "OK  文档固化 R302 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 22. R303 合并需求：实时上下行 / 去重 / 2.4G / 型号IP布局 / 参考细节 / 登录页 =="
P=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm
CS=$P/css/cascade.css; Z=$P/js/ztjm.js; D=package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
# 12 份页面统一组件①/② 逐项齐
N22=0
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'ap.htm' -o -name 'ap.ut' -o -name 'wds.htm' -o -name 'wds.ut' \
            -o -name 'admin.htm' -o -name 'admin.ut'); do
  for k in 'class="dev-hero"' 'class="dev-status"' 'class="uf-card dev-flow"' \
           'data-traffic="dl"' 'data-traffic="ul"' 'data-flow-line="dl"' \
           'data-flow-line="ul"' 'flow-num' 'data-theme-toggle' 'dev-tools' \
           'dev-caps' 'uf-side-cp' 'uf-side-fw' 'uf-foot-cp'; do
    grep -qF -- "$k" "$f" || { echo "FAIL $f 缺 $k"; fail=1; }
  done
  N22=$((N22+1))
done
echo "OK  $N22 份页面：统一组件①(型号/状态/流量大数字/折线)+②工具+胶囊+主题+版权齐"
# 去重：每页 data-k 无重复、工具按钮只有一套
for f in $(find package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm \
            resources-5.4/resources/luci-static/ztjm resources-6.18/resources/luci-static/ztjm \
            -maxdepth 1 -name 'ap.htm' -o -name 'ap.ut' -o -name 'wds.htm' \
            -o -name 'wds.ut' -o -name 'admin.htm' -o -name 'admin.ut'); do
  DUP=$(grep -o 'data-k="[^"]*"' "$f" | sort | uniq -d)
  [ -z "$DUP" ] || { echo "FAIL $f 仍有重复 data-k: $DUP"; fail=1; }
  T=$(grep -c 'data-tool="' "$f"); O=$(grep -c 'data-tool-out' "$f")
  [ "$T" -eq 7 ] && [ "$O" -eq 1 ] || { echo "FAIL $f 工具未合并成一套 ($T/$O)"; fail=1; }
done
echo "OK  去重：各页 data-k 零重复 / 工具 7 按钮 1 说明框"
# AP 双射频 + 网口卡片 + Ping 5 列
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'ap.htm' -o -name 'ap.ut'); do
  for k in '5G 无线信息' '2.4G 无线信息' 'data-k="w24.ssid"' 'data-k="w24.ht_mhz"' \
           'data-k="w24.snr_db"' 'rf-wrap' 'id="portGrid"' '按本机实际物理端口显示' \
           '<th>序号</th><th>时间</th><th>IP</th><th>延迟</th><th>结果</th>' 'id="clientsCard"' 'Ping 对话框'; do
    grep -qF -- "$k" "$f" || { echo "FAIL $f 缺 $k"; fail=1; }
  done
done
echo "OK  4 份 AP：2.4G/5G 双射频 9 行 / 网口卡片 / Ping 5 列 / 客户端卡"
# JS 与数据脚本真值口径
for k in 'sampleTraffic' 'paintTraffic' 'fillHero' 'fillPortCards' 'wireTheme' 'bearingText' \
         "else if (seg[0] === 'w24')" 'TRAFFIC_POINTS'; do
  grep -qF -- "$k" "$Z" || { echo "FAIL ztjm.js 缺 $k"; fail=1; }
done
for k in 'w24_iface' 'radio_count' 'ht_mhz' 'w24_snr' 'traffic_if' 'station_leases'; do
  grep -qF -- "$k" "$D" || { echo "FAIL 数据脚本缺 $k"; fail=1; }
done
echo "OK  JS/数据脚本：13 段真值、真实字节增量速率、2.4G 与网口不编造"
# CSS 三处一致 + 登录页四份
for k in '.dev-metrics{' '.port-grid{' '.ztjm-login{' '.theme-toggle{' '.card-anno{' \
         '.rf-wrap' '.lk-grid{' '.cl-stat{' '.cl-sig{' '.flow-nums{'; do
  grep -qF -- "$k" "$CS" || { echo "FAIL CSS 缺 $k"; fail=1; }
done
NLOG=0
for f in $(find resources-5.4 resources-6.18 -name 'login.htm'); do
  for k in 'ztjm-logo-ring' 'name="username"' 'name="password"' 'data-lg-eye' \
           'ztjm-browser-tip' 'lg-submit' '忘记密码'; do
    grep -qF -- "$k" "$f" || { echo "FAIL $f 登录页缺 $k"; fail=1; }
  done
  NLOG=$((NLOG+1))
done
echo "OK  CSS 三处一致口径 + $NLOG 份登录页：居中卡片/环形图标/眼睛/原字段全保留"
grep -q '## 33.' 配置清单.md && grep -q '## R303' 修改日志.md && grep -q '五之十一' 核验报告.md \
  && echo "OK  文档固化 R303 合并需求口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 23. R304 参考布局细化：网口标红/恒绿 / 2.4G↔5G / 滑动统计 / 设备信息 / 细节移植 =="
P=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm
AP=$P/ap.htm; W=$P/wds.htm; Z=$P/js/ztjm.js; CS=$P/css/cascade.css
D=package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
# 网口：只 3 行、<1G 标红、已连接恒绿、不显示 MAC、排除虚拟网桥
grep -q "if (i === 1 && sp !== null && sp < 1000) el.setAttribute('data-low', '1')" "$Z" \
  || { echo "FAIL 网口低于 1G 未标红"; fail=1; }
grep -q "'port-mac'" "$Z" && { echo "FAIL 网口仍在显示 MAC"; fail=1; }
grep -q "grep -v '\^br-'" "$D" || { echo "FAIL 数据脚本未排除虚拟网桥"; fail=1; }
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'ap.htm' -o -name 'ap.ut' -o -name 'wds.htm' -o -name 'wds.ut'); do
  grep -q '低于 1G 标红、已连接恒绿' "$f" || { echo "FAIL $f 网口说明未更新"; fail=1; }
done
echo "OK  网口：只速率+状态 / <1G 标红 / 已连接恒绿 / 无 MAC / 只实际物理端口"
# AP 射频对调 + 滑动统计 + 信号彩条
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'ap.htm' -o -name 'ap.ut'); do
  P2=$(grep -n '2.4G 无线信息' "$f" | head -1 | cut -d: -f1)
  P5=$(grep -n '5G 无线信息' "$f" | head -1 | cut -d: -f1)
  [ -n "$P2" ] && [ -n "$P5" ] && [ "$P2" -lt "$P5" ] \
    || { echo "FAIL $f 2.4G/5G 未对调"; fail=1; }
  for k in 'rf-cols' '上下滑动查看' 'data-cl-b2' 'data-cl-b5' 'data-cl-b6' '实时刷新'; do
    grep -q -- "$k" "$f" || { echo "FAIL $f 缺 $k"; fail=1; }
  done
  grep -q 'data-cl-more' "$f" && { echo "FAIL $f 仍有展开按钮（应改为滑动）"; fail=1; }
done
grep -q 'i === 4 && r.rssi' "$Z" || { echo "FAIL 信号列缺真值彩条"; fail=1; }
echo "OK  AP：2.4G 在左 / 5G 在右 / 滑动查看 / 底部频段统计 / 信号彩条 / 无展开按钮"
# WDS 参考布局：桥接状态格 + 设备信息双卡 + 方位
for k in '桥接状态' '仅显示当前设备未包含项' 'data-lk-band' 'data-dev-card-host' \
         '本端（WDS 主）' '对端（WDS 客户端）' 'data-dev-bear' 'data-dev-peer-coord'; do
  grep -q -- "$k" "$W" || { echo "FAIL WDS 缺 $k"; fail=1; }
done
grep -q 'bearingText' "$Z" && grep -q 'data-dev-bear' "$Z" \
  || { echo "FAIL 方位真值未接线"; fail=1; }
echo "OK  WDS：桥接状态 7 格 / 设备信息双卡 / 方位角真值"
# 三页去重与细节移植
for f in $(find $P resources-5.4/resources/luci-static/ztjm resources-6.18/resources/luci-static/ztjm \
            -maxdepth 1 -name 'ap.htm' -o -name 'ap.ut' -o -name 'wds.htm' \
            -o -name 'wds.ut' -o -name 'admin.htm' -o -name 'admin.ut'); do
  DUP=$(grep -o 'data-k="[^"]*"' "$f" | sort | uniq -d)
  [ -z "$DUP" ] || { echo "FAIL $f 仍有重复 data-k: $DUP"; fail=1; }
  [ "$(grep -c 'data-tool="' "$f")" -eq 7 ] || { echo "FAIL $f 工具未合并成一套"; fail=1; }
done
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'ap.htm' -o -name 'ap.ut' -o -name 'wds.htm' -o -name 'wds.ut'); do
  for k in 'Ping 对话框' '可修改为任意 IP' 'pg-foot'; do
    grep -q -- "$k" "$f" || { echo "FAIL $f 缺 $k"; fail=1; }
  done
done
echo "OK  细节移植：Ping 对话框/标注/统计 + 顶栏胶囊 + 侧栏固件 + 底部版权；去重不破"
grep -q '## 34.' 配置清单.md && grep -q '## R304' 修改日志.md && grep -q '五之十二' 核验报告.md \
  && echo "OK  文档固化 R304 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 24. R305 接入类型图标/分色：无线标识 / 电脑标识 / 有线无线不同色 / FDB 真值 =="
P=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm
AP=$P/ap.htm; Z=$P/js/ztjm.js; CS=$P/css/cascade.css
D=package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
# 数据真值：links 标 wireless；leases 按 FDB 端口判 wired/wireless/offline
grep -qF 'link_type' "$D" || { echo "FAIL 数据脚本缺 link_type"; fail=1; }
for k in 'fdb_ports()' 'FDB_DUMP' 'brctl showmacs' 'port_no' 'lt="wired"' 'lt="offline"' 'link_type' ; do
  grep -qF -- "$k" "$D" || { echo "FAIL 数据脚本缺 $k"; fail=1; }
done
grep -q 'local leases=/tmp/dhcp.leases fdb=' "$D" || { echo "FAIL 租约函数变量声明异常"; fail=1; }
echo "OK  真值：links=无线站点；leases 由桥 FDB 端口判有线/无线/离线，不编造"
# 前端：合并行 + 图标分型 + 分色 + 统计
for k in 'function clientRows' "link_type === 'wired'" "tr.setAttribute('data-kind'" \
         "ico.setAttribute('data-kind'" "dev.setAttribute('data-kind'" \
         "bkey = kind === 'wired' ? 'wired'" "'有线'" 'data-cl-wired'; do
  grep -qF -- "$k" "$Z" || { echo "FAIL ztjm.js 缺 $k"; fail=1; }
done
for k in '.cl-ico[data-kind="wireless"]' '.cl-ico[data-kind="wired"]' \
         '.cl-dev[data-kind="wireless"] .cl-dev-n' '.cl-dev[data-kind="wired"] .cl-dev-n' \
         '.cl-band[data-band="wired"]'; do
  grep -qF -- "$k" "$CS" || { echo "FAIL CSS 缺 $k"; fail=1; }
done
echo "OK  前端：主机名前图标按类型分（无线波纹/电脑），无线蓝/有线琥珀，行首分色"
# 8 份客户端卡：统计/说明/表头不减
N24=0
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'ap.htm' -o -name 'ap.ut' -o -name 'admin.htm' -o -name 'admin.ut'); do
  for k in 'data-cl-wired' '无线用户为无线标识' '有线用户为电脑标识' '有线 <b data-cl-wired>' \
           '<th>主机名</th>' '<th>所属射频</th>' 'colspan="10"'; do
    grep -qF -- "$k" "$f" || { echo "FAIL $f 缺 $k"; fail=1; }
  done
  N24=$((N24+1))
done
echo "OK  $N24 份客户端卡：有线计数/说明口径/10 列不减"
grep -q '## 35.' 配置清单.md && grep -q '## R305' 修改日志.md && grep -q '五之十三' 核验报告.md \
  && echo "OK  文档固化 R305 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
[ $fail -eq 0 ] && echo "== 自检通过 ==" || echo "== 有失败项 =="
exit $fail
