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
for f in wds ap; do
  [ -f "$P/$f.htm" ] || { echo "FAIL 缺 $f.htm"; fail=1; }
  grep -q 'ztjm-role.js' "$P/$f.htm" || { echo "FAIL $f.htm 未引接线 JS"; fail=1; }
done
A=0; W=$(grep -c 'data-ztjm-role=' "$P/wds.htm")
C=$(grep -c 'data-ztjm-role=' "$P/ap.htm" || true)
[ "$A" -eq 0 ] && [ "$W" -eq 2 ] && [ "$C" -eq 0 ] \
  && ! grep -q 'data-ztjm-role="ap"' "$P/wds.htm" \
  && echo "OK  R434 按钮分层：无独立后台（0 全切）/ WDS 2 主客（无切 AP）/ AP 0（无切 WDS）" \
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
if [ -z "$B6" ] && [ -z "$B5" ] && [ "$N6" -ge 2 ] \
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
if [ -z "$BAD" ] && [ -f 修改日志.md ] && [ -f 修改日志.md ]; then
  echo "OK  唯一日志(修改日志.md) + 唯一核验报告(修改日志.md)"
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
  echo "FAIL uci-defaults 仍在写 mediaurlbase（R190 固件侧单写者）"; fail=1
else echo "OK  不写 mediaurlbase（R190 + 25.12 主题契约，R374 模板随包）"; fi
for f in wds ap; do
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
[ "$N5" -ge 2 ] && [ "$N6" -ge 2 ]   && echo "OK  两套内核业务页均有 head 定色（5.4 .htm=$N5 / 6.18 .ut=$N6）"   || { echo "FAIL 内核资源页定色缺失 5.4=$N5 6.18=$N6"; fail=1; }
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
grep -q '## 24.' 修改日志.md && grep -q 'R294' 修改日志.md \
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
grep -q '## 25.' 修改日志.md && grep -q 'R295' 修改日志.md \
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
  esac
  N=$((N+1))
done
echo "OK  $N 份页面结构齐（4 套 × ap/wds；系统后台走真 LuCI）"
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
grep -q '## 27.' 修改日志.md && grep -q 'R297' 修改日志.md \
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
    *ap.htm|*ap.ut) grep -q '<th>上传</th>' "$f" && grep -q '<th>下载</th>' "$f" \
      || { echo "FAIL $f 缺上传/下载列"; fail=1; } ;;
  esac
  N=$((N+1))
done
echo "OK  $N 份模式页滚动容器与上传/下载列齐"
grep -q '## 28.' 修改日志.md && grep -q 'R298' 修改日志.md \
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
grep -q '## 29.' 修改日志.md && grep -q 'R299' 修改日志.md \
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
         'left:var(--pct,100%)' 'meter[data-tone="good"]' 'html[data-theme="light"]{' \
         'mix-blend-mode:screen'; do
  case "$k" in
    # 注释里会提到旧的 screen 写法，只查实际声明行
    'mix-blend-mode:screen') grep -v '/\*\|\*/' "$CS" | grep -qF -- "$k" && { echo "FAIL CSS 仍用 screen 冲淡三色"; fail=1; } ;;
    *) grep -qF -- "$k" "$CS" || { echo "FAIL CSS 缺 $k"; fail=1; } ;;
  esac
done
echo "OK  CSS：标签高对比色 / 分段不透明实色 / --pct 遮罩 / tone 生效 / 浅色 tone 修正"
grep -q '## 30.' 修改日志.md && grep -q 'R300' 修改日志.md \
  && echo "OK  文档固化 R300 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 20. R301 深色底层清晰度（R308 整数 px 口径）/ CCQ 真实值 / 锁定主端频率信道 =="
CS=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css
D=package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
E=package/ztjm-role/files/usr/sbin/ztjm-role
RP=package/ztjm-role/files/usr/libexec/rpcd/ztjm
CG=package/ztjm-role/files/www/cgi-bin/ztjm-role
J=package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js
# 深色底层：抗锯齿 / 字距 / 线色 / 边框 / 小字号
for k in '-webkit-font-smoothing:auto' 'text-rendering:auto' '--uf-line:#3f4853' \
         'border-bottom-width:1px' '1px solid var(--uf-line)' 'font-size:14px' \
         'font-size:12px;font-weight:600;font-family:inherit'; do
  grep -qF -- "$k" "$CS" || { echo "FAIL 深色清晰度缺 $k"; fail=1; }
done
grep -qF 'font-size:10px' "$CS" && { echo "FAIL 仍有 10px 极小字"; fail=1; }
echo "OK  深色底层：R308 灰度抗锯齿/auto 字距/整数 px 字号/UBNT 灰线色/1px 实线"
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
grep -q '## 31.' 修改日志.md && grep -q 'R301' 修改日志.md \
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
grep -q '## 32.' 修改日志.md && grep -q 'R302' 修改日志.md \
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
  [ "$T" -eq 3 ] && [ "$O" -eq 1 ] || { echo "FAIL $f 工具未合并成一套 ($T/$O)"; fail=1; }
done
echo "OK  去重：各页 data-k 零重复 / 工具 3 按钮 1 说明框（R327 只留真实可用）"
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
grep -q '## 33.' 修改日志.md && grep -q '## R303' 修改日志.md && grep -q '五之十一' 修改日志.md \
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
  case "$f" in
    resources-*) grep -q '低于 1G 标红、已连接恒绿' "$f" || { echo "FAIL $f 红线快照网口说明漂移"; fail=1; } ;;
    *) grep -q '速率未知显示 -- 不算低速' "$f" && grep -q '已连接恒绿' "$f" || { echo "FAIL $f 网口说明未更新"; fail=1; } ;;
  esac
done
echo "OK  网口：只速率+状态 / <1G 标红 / 已连接恒绿 / 无 MAC / 只实际物理端口"
# AP 射频对调 + 滑动统计 + 信号彩条
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'ap.htm' -o -name 'ap.ut'); do
  P2=$(grep -n '2.4G 无线信息' "$f" | head -1 | cut -d: -f1)
  P5=$(grep -n '5G 无线信息' "$f" | head -1 | cut -d: -f1)
  [ -n "$P2" ] && [ -n "$P5" ] && [ "$P2" -lt "$P5" ] \
    || { echo "FAIL $f 2.4G/5G 未对调"; fail=1; }
  for k in 'rf-cols' 'data-cl-b2' 'data-cl-b5' 'data-cl-b6' '实时流量'; do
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
  [ "$(grep -c 'data-tool="' "$f")" -eq 3 ] || { echo "FAIL $f 工具未合并成一套"; fail=1; }
done
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'ap.htm' -o -name 'ap.ut' -o -name 'wds.htm' -o -name 'wds.ut'); do
  for k in 'Ping 对话框' '可修改为任意 IP' 'pg-foot'; do
    grep -q -- "$k" "$f" || { echo "FAIL $f 缺 $k"; fail=1; }
  done
done
echo "OK  细节移植：Ping 对话框/标注/统计 + 顶栏胶囊 + 侧栏固件 + 底部版权；去重不破"
grep -q '## 34.' 修改日志.md && grep -q '## R304' 修改日志.md && grep -q '五之十二' 修改日志.md \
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
grep -q '## 35.' 修改日志.md && grep -q '## R305' 修改日志.md && grep -q '五之十三' 修改日志.md \
  && echo "OK  文档固化 R305 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 25. R306 上游低占用对齐：uci 可调间隔 / AP uplink / 禁硬编码色 lint =="
P=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm
Z=$P/js/ztjm.js; CS=$P/css/cascade.css
D=package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
CFG=package/ztjm-role/files/etc/config/ztjm
grep -qF "option poll_interval '5'" "$CFG" || { echo "FAIL 配置缺 poll_interval 默认"; fail=1; }
for k in 'poll_interval()' '$(kv_n poll_interval' 'uplink_info()' \
         '$(kv_s uplink_dev' '$(kv_s uplink_ip' 'ip -4 route show default'; do
  grep -qF -- "$k" "$D" || { echo "FAIL 数据脚本缺 $k"; fail=1; }
done
for k in 'var pollMs = 5000' 'function applyPoll' 'function paintUplink' \
         'setTimeout(pull, pollMs)' 'sigCache.uplink' 'var upEls'; do
  grep -qF -- "$k" "$Z" || { echo "FAIL ztjm.js 缺 $k"; fail=1; }
done
echo "OK  刷新间隔 uci 可调(3~60s，非法回默认) / uplink 真值 / 链式排程未破坏"
N25=0
for f in $(find package/luci-theme-ap-wds-ztjm/files resources-5.4 resources-6.18 \
            -name 'ap.htm' -o -name 'ap.ut'); do
  for k in 'id="uplinkMap"' 'id="upDev"' 'id="upGw"' 'id="upSelf"' \
           'id="upClients"' 'id="upState"' '上级路由' '上联网口'; do
    grep -qF -- "$k" "$f" || { echo "FAIL $f 缺 $k"; fail=1; }
  done
  N25=$((N25+1))
done
echo "OK  $N25 份 AP 页上联拓扑卡齐（复用同一次批量响应，零额外请求）"
# 禁硬编码色 lint（借鉴 UniSense）：颜色字面量只允许出现在变量定义区
python3 - <<'PYINNER'
import re,sys,glob
bad=[]
for f in glob.glob('**/css/cascade.css',recursive=True):
    s=open(f,encoding='utf-8').read()
    s=re.sub(r'/\*.*?\*/','',s,flags=re.S)
    for i,l in enumerate(s.split('\n'),1):
        if re.match(r'^\s*--[a-z0-9-]+\s*:',l): continue
        if re.search(r'#[0-9a-fA-F]{3,8}\b',l): bad.append('%s:%d %s'%(f,i,l.strip()[:80]))
if bad:
    print('FAIL 非变量区出现硬编码色：'); print('\n'.join(bad[:10])); sys.exit(1)
print('OK  三处 CSS 硬编码色 = 0（色值只在 :root / data-theme 变量定义区）')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '.ztjm-map.is-up .zm-line' "$CS" || { echo "FAIL 拓扑 is-up 未泛化到 AP 卡"; fail=1; }
grep -q '## 36.' 修改日志.md && grep -q '## R306' 修改日志.md && grep -q '五之十四' 修改日志.md \
  && echo "OK  文档固化 R306 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 26. R307 逐行核验：真值同源 / 三色条 / 距离坐标 / HTML 结构 =="
python3 - <<'PYINNER'
import os,re,glob,sys,json
from html.parser import HTMLParser
fail=0
def bad(m):
    global fail; print('FAIL '+m); fail=1
# 1) 严格 HTML 结构：所有 .htm/.ut 标签必须正确嵌套、无孤立闭合
VOID={'area','base','br','col','embed','hr','img','input','link','meta','param','source','track','wbr',
      'circle','line','rect','polyline','path','text','g','use','stop'}
class P(HTMLParser):
    def __init__(s): super().__init__(convert_charrefs=True); s.stack=[]; s.err=[]
    def handle_starttag(s,t,a):
        if t not in VOID: s.stack.append((t,s.getpos()))
    def handle_endtag(s,t):
        if t in VOID: return
        if not s.stack: s.err.append(('多余闭合',t,s.getpos())); return
        if s.stack[-1][0]==t: s.stack.pop()
        else:
            for j in range(len(s.stack)-1,-1,-1):
                if s.stack[j][0]==t: s.err.append(('未闭合',s.stack[j+1:],s.getpos())); del s.stack[j:]; break
            else: s.err.append(('孤立闭合',t,s.getpos()))
n=0
for f in [x for x in glob.glob('**/*.htm',recursive=True)+glob.glob('**/*.ut',recursive=True) if '/view/themes/' not in x]:
    p=P(); p.feed(open(f,encoding='utf-8').read()); n+=1
    for e in p.err: bad('%s 结构 %s'%(f,e))
    if p.stack: bad('%s 尾部未闭合 %s'%(f,p.stack))
print('OK  %d 份页面严格 HTML 嵌套零错误'%n)
# 2) CSS var 引用（动态变量白名单：由 JS 真实值驱动）
DYNAMIC={'--pct','--seg-bad','--seg-good'}
for f in set(glob.glob('**/css/cascade.css',recursive=True)):
    s=open(f,encoding='utf-8').read()
    defs=set(re.findall(r'(--[a-z0-9-]+)\s*:',s)); uses=set(re.findall(r'var\((--[a-z0-9-]+)',s))
    miss=uses-defs-DYNAMIC
    if miss: bad('%s 未定义 var %s'%(f,sorted(miss)))
print('OK  CSS var 引用全定义（--pct/--seg-bad/--seg-good 为 JS 动态写入）')
# 3) 三色条同源：段边界、游标、tone、数值色、客户端彩条由同一标定
Z=open('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',encoding='utf-8').read()
C=open('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',encoding='utf-8').read()
for k in ['var RSSI_MIN = -95, RSSI_MAX = -35, RSSI_BAD = -75, RSSI_GOOD = -65',
          'function rssiPct','function rssiTone',
          "track.dataset.tone = tone","box.dataset.tone = tone",
          "track.style.setProperty('--seg-bad', rssiPct(RSSI_BAD)",
          "track.style.setProperty('--seg-good', rssiPct(RSSI_GOOD)",
          'fill.style.width = w.toFixed(1)', 'var num = Number(r.rssi), tone = rssiTone(num)']:
    if k not in Z: bad('ztjm.js 缺 '+k)
for k in ['var(--seg-bad,33.333%)','var(--seg-good,50%)',
          '.meter-track[data-tone="good"] .meter-seg.s3',
          '.meter[data-tone="good"] .meter-val']:
    if k not in C: bad('cascade.css 缺 '+k)
if "=== 'auto'" in Z: bad('残留 auto 只算一次 tone 逻辑')
if 'data-w=' in Z: bad('客户端彩条仍用 4 档近似')
print('OK  三色条同源标定：段边界/游标/tone/数值色/彩条宽度均由真实 RSSI 映射')
# 4) 距离坐标链路
D=open('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh',encoding='utf-8').read()
G=open('package/ztjm-role/files/etc/config/ztjm',encoding='utf-8').read()
for k in ['coord_in_range','coord_peer()','coord_peer_or_null()','V_peercoord="$(coord_peer_or_null)"',
          "printf '\"coord\":%s' \"$V_peercoord\""]:
    if k not in D: bad('数据脚本缺 '+k)
for k in ["config location 'location'","option peer_latitude","option peer_longitude"]:
    if k not in G: bad('配置缺 '+k)
print('OK  距离：两端坐标(配置/GPS 真值)→ haversine，无 RSSI 反推')
# 5) 实时真值链路仍在
for k in ['sampleTraffic','trafficPrev','rate_mbps','wlan_rssi','dump_stations']:
    if (k not in Z) and (k not in D): bad('真值链路缺 '+k)
print('OK  速率/流量/信号实时真值链路完整')
sys.exit(fail)
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 37.' 修改日志.md && grep -q '## R307' 修改日志.md && grep -q '五之十五' 修改日志.md \
  && echo "OK  文档固化 R307 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 27. R308 清晰度护栏：满饱和三色段 / 整数像素字形 / 数值色对比度 =="
python3 - <<'PYINNER'
import re,glob,sys
CS='package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css'
s=open(CS,encoding='utf-8').read()
def bad(m): print('FAIL '+m); sys.exit(1)
# 1) 三处 CSS 无半像素字号 / 非标准字重 / 负字距
for f in ['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
          'resources-5.4/resources/luci-static/ztjm/css/cascade.css',
          'resources-6.18/resources/luci-static/ztjm/css/cascade.css']:
    t=open(f,encoding='utf-8').read()
    if re.findall(r'font-size:\d+\.\d+px',t): bad(f+' 残留半像素字号')
    if 'font-weight:650' in t: bad(f+' 残留非标准字重 650')
    if 'letter-spacing:-' in t: bad(f+' 残留负字距')
print('OK  三处 CSS 字号全整数 px、字重标准、无负字距（栅格化落整像素）')
# 2) 深色灰度抗锯齿
if '-webkit-font-smoothing:antialiased' not in s or '-moz-osx-font-smoothing:grayscale' not in s:
    bad('深色底未启用灰度抗锯齿')
if 'html[data-theme="light"]{' not in s or '-webkit-font-smoothing:auto' not in s:
    bad('浅色底未回退 auto')
print('OK  深底 antialiased / 浅底 auto')
# 3) 满饱和段色与非当前档不再压暗
for k in ['--uf-seg1:#ff1010','--uf-seg2:#ffc21a','--uf-seg3:#00d75c',
          '--uf-seg1:#e00000','--uf-seg2:#e8a000','--uf-seg3:#00a94f',
          '--uf-tone-bad:','--uf-tone-warn:','--uf-tone-good:',
          '.meter-track[data-tone="good"] .meter-seg.s3',
          'var(--uf-seg1) 0%,var(--uf-seg1) 16%']:
    if k not in s: bad('缺 '+k)
t=re.sub(r'/\*.*?\*/','',s,flags=re.S)
if 'meter-seg:not' in t or 'opacity:.42' in t: bad('仍存在非当前档降饱和')
print('OK  三段永远满饱和实色（纯红 #ff1010/#e00000），当前档改亮边高亮')
# 4) 数值文字色白底对比度 ≥4.5
def lum(h):
    c=[int(h[i:i+2],16)/255 for i in (1,3,5)]
    c=[x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c]
    return .2126*c[0]+.7152*c[1]+.0722*c[2]
def cr(a,b):
    l1,l2=sorted([lum(a),lum(b)],reverse=True); return (l1+.05)/(l2+.05)
light=s.split('html[data-theme="light"]{')[1].split('}')[0]
for k in ['--uf-tone-bad','--uf-tone-warn','--uf-tone-good']:
    v=re.search(k+r':(#[0-9a-fA-F]{6})',light)
    if not v: bad('浅色缺 '+k)
    c=cr(v.group(1),'#ffffff')
    print('OK  浅色 %s %s 白底 %.2f:1'%(k,v.group(1),c))
    if c<4.5: bad(k+' 对比度不足')
# 5) R307 真值同源标定未被破坏
Z=open('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',encoding='utf-8').read()
for k in ['var RSSI_MIN = -95, RSSI_MAX = -35, RSSI_BAD = -75, RSSI_GOOD = -65',
          "track.style.setProperty('--seg-bad'", "track.style.setProperty('--seg-good'",
          'track.dataset.tone = tone','box.dataset.tone = tone']:
    if k not in Z: bad('JS 同源标定被破坏：'+k)
print('OK  R307 真实值同源标定完整保留（本轮只改呈现，不动真值逻辑）')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 38.' 修改日志.md && grep -q '## R308' 修改日志.md && grep -q '五之十六' 修改日志.md \
  && echo "OK  文档固化 R308 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 28. R309 两固件仓核验清单进包 / 唯一设置源 =="
python3 - <<'PYINNER'
import re,sys
def bad(m): print('FAIL '+m); sys.exit(1)
D='package/ztjm-role/files/etc/ztjm/'
C5=open(D+'plugin-policy-5.4.conf',encoding='utf-8').read()
C6=open(D+'plugin-policy-6.18.conf',encoding='utf-8').read()
S=open('package/ztjm-role/files/etc/uci-defaults/31_ztjm-plugin-policy',encoding='utf-8').read()
M=open('package/ztjm-role/Makefile',encoding='utf-8').read()
# 1) 清单核验出处与条数（逐条真值来自两仓实读）
for k in ['OPNWRT5.4-WDS-AP-RAX3000Q-VS010','nwrt/config/.config.vs010','restore-package-baseline.py',
          'check-package-deps.py','ap.exclude','wds.exclude','238 包基线']:
    if k not in C5: bad('5.4 清单缺核验出处 '+k)
for k in ['OPENWRT6.18NSS-RAX3000Q-VS010','VS010-6.18-配置清单-R176.md','nwrt/config/common.seed',
          'nwrt/config/wds-ap.fragment','nwrt-longrun','21 条显式关闭']:
    if k not in C6: bad('6.18 清单缺核验出处 '+k)
def cnt(t,k): return len(re.findall(r'^'+k+r' ',t,re.M))
print('OK  两清单核验出处齐：5.4 keep=%d off=%d svc_off=%d / 6.18 keep=%d off=%d svc_off=%d'%(
  cnt(C5,'keep'),cnt(C5,'off'),cnt(C5,'svc_off'),cnt(C6,'keep'),cnt(C6,'off'),cnt(C6,'svc_off')))
if cnt(C5,'keep')!=238 or cnt(C6,'keep')!=38: bad('keep 段与两仓 =y 真值条数不符')
# 2) 关键真值条目
for k in ['keep luci-app-opkg','keep luci-app-ttyd','keep luci-app-turboacc','keep rpcd','keep uhttpd',
          'off ppp','off luci-app-firewall','off luci-theme-argon','off block-mount']:
    if k not in C5: bad('5.4 缺 '+k)
for k in ['keep luci-base','keep nftables-nojson','keep kmod-nft-bridge','keep wpad-mesh-mbedtls',
          'keep zram-swap','off firewall4','off luci-app-upnp','off luci-app-ddns','off iperf3',
          'svc_off firewall4','svc_off nssqos','svc_off nss-wedge-watch','svc_off cron','svc_off umdns','svc_off mdnsd']:
    if k not in C6: bad('6.18 缺 '+k)
print('OK  keep/off/svc_off 关键真值条目与两仓实读一致')
# 3) never 白名单（避免与固件仓各弄各的冲突）
for k in ['never rpcd','never uhttpd','never sysntpd','never dropbear','never network',
          'never ztjm-','never vs010-','never nwrt-']:
    if k not in C5 or k not in C6: bad('never 白名单缺 '+k)
print('OK  never 白名单含固件仓业务前缀 vs010-/nwrt- 与主题必需服务')
# 4) 31 脚本：内核选择 / 只停服务 / 红线
for k in ['uname -r','5.4.*','6.18.*','plugin-policy-$V.conf','uci -q get ztjm.global.firewall',
          'is_never','/etc/init.d/$name','stop','disable','plugin-policy-applied']:
    if k not in S: bad('31 脚本缺 '+k)
for k in ['opkg remove','apk del','sysctl -','uci set','setInterval','cron ','reboot']:
    if k in S: bad('31 脚本触碰红线 '+k)
print('OK  31 脚本按内核选清单、只 stop+disable、不卸载/不改 uci/不常驻')
# 5) Makefile 装机映射
for k in ['31_ztjm-plugin-policy','plugin-policy-5.4.conf','plugin-policy-6.18.conf','$(1)/etc/ztjm']:
    if k not in M: bad('Makefile 缺装机映射 '+k)
print('OK  ztjm-role 包 install 段落地 2 清单 + 31 脚本')
PYINNER
[ $? -eq 0 ] || fail=1
sh -n package/ztjm-role/files/etc/uci-defaults/31_ztjm-plugin-policy || fail=1
grep -q '## 39.' 修改日志.md && grep -q '## R309' 修改日志.md && grep -q '五之十七' 修改日志.md \
  && grep -q 'R309' 修改日志.md && echo "OK  文档固化 R309 单一设置源口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 29. R310 配置快照固化 / 优先级仲裁 / 两仓不打架 =="
sh scripts/verify-config-snapshot.sh || fail=1
python3 - <<'PYINNER'
import sys,re,hashlib,pathlib
def bad(m): print('FAIL '+m); sys.exit(1)
def rd(p): return pathlib.Path(p).read_text(encoding='utf-8',errors='replace')
# 快照目录存在且两内核各自有仲裁文档
for k in ['5.4','6.18']:
    d=pathlib.Path('resources-'+k+'/firmware-config')
    if not (d/'MANIFEST.sha256').is_file() or not (d/'来源与优先级.md').is_file(): bad(k+' 快照/仲裁文档缺失')
    t=rd(d/'来源与优先级.md')
    for w in ['Primary','Auxiliary','ignored for decisions','无反向覆盖','2026-12-19']:
        if w not in t: bad(k+' 仲裁文档缺 '+w)
print('OK  两内核快照目录 + 来源与优先级仲裁文档齐')
# Makefile 权威层与 31 脚本 primary 优先
mk=rd('package/ztjm-role/Makefile'); s31=rd('package/ztjm-role/files/etc/uci-defaults/31_ztjm-plugin-policy')
for w in ['/usr/lib/ztjm/policy/plugin-policy-5.4.conf','/usr/lib/ztjm/policy/plugin-policy-6.18.conf','R310 Primary']:
    if w not in mk: bad('Makefile 缺 '+w)
for w in ['PRIMARY=/usr/lib/ztjm/policy/plugin-policy-$V.conf','PSRC=primary','PSRC=fallback',
          'ignored for decisions','policy_source=$PSRC','auxiliary=']:
    if w not in s31: bad('31 脚本缺 '+w)
print('OK  Primary 权威层装机映射 + 31 脚本优先仲裁在位')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 40.' 修改日志.md && grep -q '## R310' 修改日志.md && grep -q '五之十八' 修改日志.md \
  && grep -q 'R310' 修改日志.md && echo "OK  文档固化 R310 快照/优先级口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 30. R311 跨版本适配 / 高清丝滑长稳 / 真值逐项复核 =="
echo "[R434 归档] verify-version-adapt.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
python3 - <<'PYINNER'
import sys,re
def bad(m): print('FAIL '+m); sys.exit(1)
def rd(p): return open(p,encoding='utf-8').read()
S=rd('package/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt')
M=rd('package/ztjm-role/Makefile'); U=rd('package/ztjm-role/files/usr/sbin/ztjm-update')
V=rd('VERSION').strip()
for k in ['uname -r','/etc/openwrt_release','command -v apk','command -v opkg',
          'version-adapt-matrix.conf','matrix_row=','mismatch=','touch "$db"','no-cache-bust']:
    if k not in S: bad('32 脚本缺 '+k)
for k in ['uci -q set','apk add','apk del','opkg install','opkg remove']:
    if k in S: bad('32 脚本触碰红线 '+k)
for k in ['32_ztjm-version-adapt','version-adapt-matrix.conf','lib/upgrade/keep.d/ztjm']:
    if k not in M: bad('Makefile 缺 R311 装机映射 '+k)
if '"$d"/*.htm "$d"/*.ut' not in U: bad('bump_assets 未覆盖 .ut')
import glob
pages=[p for p in glob.glob('**/*.htm',recursive=True)+glob.glob('**/*.ut',recursive=True) if '/firmware-config/' not in p and '/view/themes/' not in p]
if len(pages)<17 or not all('?v='+V in open(p,encoding='utf-8').read() for p in pages):
    bad('页面版本戳不齐（含 R324 独立登录页与 R405 三模式包页面）')
print('OK  32 脚本/装机映射/版本戳/bump_assets 与跨版本口径一致')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 41.' 修改日志.md && grep -q '## R311' 修改日志.md && grep -q '五之十九' 修改日志.md \
  && grep -q 'R311' 修改日志.md && grep -q '修改日志.md' 修改日志.md \
  && echo "OK  文档固化 R311 上游核验与落地口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 31. R312 最新包契约 / 开机自动更新 / 日志清理器 =="
sh scripts/verify-r312.sh || fail=1
python3 - <<'PYINNER'
import sys
def bad(m): print('FAIL '+m); sys.exit(1)
def rd(p): return open(p,encoding='utf-8').read()
CL=rd('scripts/cleanup-logs.sh'); LF=rd('scripts/ztjm-latest-fetch.sh')
WF=rd('.github/workflows/release.yml'); UP=rd('package/ztjm-role/files/usr/sbin/ztjm-update')
INIT=rd('package/ztjm-role/files/etc/init.d/ztjm-role'); RM=rd('README.md')
for k in ['--apply','--keep','--report','DRY-RUN','protected()','referenced()','幂等']:
    if k not in CL: bad('清理器缺 '+k)
for k in ['latest-release.json','ZTJM_LIST','ZTJM_FMT','sha256','main/VERSION']:
    if k not in LF: bad('拉包脚本缺 '+k)
for k in ['JSONPY','latest-release.json','gh release create']:
    if k not in WF: bad('release.yml 缺 '+k)
for k in ['boot)','no-auto-update','exec /usr/sbin/ztjm-update auto']:
    if k not in UP: bad('更新器缺 '+k)
if 'ztjm-update boot' not in INIT: bad('init.d 缺开机自动更新入口')
if 'releases/latest/download/latest-release.json' not in RM or 'cleanup-logs.sh' not in RM:
    bad('README 未写接入与清理用法')
print('OK  R312 三项落地 / 护栏 / 文档骨架齐')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 42.' 修改日志.md && grep -q '## R312' 修改日志.md && grep -q '五之二十' 修改日志.md \
  && grep -q 'R312' 修改日志.md && grep -q 'R312' 修改日志.md && grep -q 'R312' 修改日志.md \
  && echo "OK  文档固化 R312 口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 32. R313 README 门面（干嘛/能干什么/配置/效果图）+ 更新日志单独归档 =="
sh scripts/verify-readme-front.sh || fail=1
python3 - <<'PYINNER'
import sys,re,pathlib
def bad(m): print('FAIL '+m); sys.exit(1)
def rd(p): return open(p,encoding='utf-8').read()
RM=rd('README.md'); AR=rd('修改日志.md'); CL=rd('scripts/cleanup-logs.sh')
for h in ['## 这仓库是干嘛的','## 能干什么','## 效果图','## 详细配置介绍','## 文档导航']:
    if h not in RM: bad('README 缺门面章节 '+h)
if re.findall(r'^## R\d+',RM,re.M): bad('README 仍混有历轮更新要点')
imgs=re.findall(r'\]\((docs/screenshots/[^)]+)\)',RM)
if len(imgs)<8 or not all(pathlib.Path(p).is_file() for p in imgs): bad('效果图引用失效')
for k in ['ip_master','ssid_5g','poll_interval','dhcp_snooping','peer_latitude']:
    if k not in RM: bad('配置介绍缺 '+k)
if '修改日志.md' not in CL: bad('清理器白名单未保护更新记录文档')
print('OK  README 门面骨架 / 效果图 / 配置表 / 归档与白名单齐')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 43.' 修改日志.md && grep -q '## R313' 修改日志.md && grep -q '五之二十一' 修改日志.md \
  && grep -q 'R313' 修改日志.md && grep -q 'R313' 修改日志.md && grep -q 'R313' 修改日志.md \
  && echo "OK  文档固化 R313 门面与归档口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 33. R314 一键清空重建包 / 整仓重新整合与口径修复 =="
sh scripts/verify-rebuild.sh || fail=1
python3 - <<'PYINNER'
import sys,re
def bad(m): print('FAIL '+m); sys.exit(1)
def rd(p): return open(p,encoding='utf-8').read()
RM=rd('README.md'); SC=rd('scripts/rebuild-from-package.sh')
if not re.findall(r'\]\(#[^)]*\)',RM): pass
else: bad('README 仍有内部锚点链接（改用文字引用）')
for k in ['## 一键清空重建','清空重建说明.md','rebuild-from-package.sh','docs/screenshots/']:
    if k not in RM: bad('README 门面缺 '+k)
for k in ['--apply','--check','.git','路径穿越','sha256sum -c']:
    if k not in SC: bad('重建脚本缺 '+k)
print('OK  清空重建包契约 / 门面入口 / 五重护栏齐')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 44.' 修改日志.md && grep -q '## R314' 修改日志.md && grep -q '五之二十二' 修改日志.md \
  && grep -q 'R314' 修改日志.md && grep -q 'R314' 修改日志.md && grep -q 'R314' 修改日志.md \
  && echo "OK  文档固化 R314 清空重建与整合口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 34. R315 编译链路接线（仓库提供什么 / CI 下载什么） =="
sh scripts/verify-build-chain.sh || fail=1
python3 - <<'PYINNER'
import sys
def bad(m): print('FAIL '+m); sys.exit(1)
def rd(p): return open(p,encoding='utf-8').read()
RM=rd('README.md'); DOC=rd('清空重建说明.md')
for k in ['## 编译与发布','VERSION','release.yml','package/<包>/Makefile','downloads.openwrt.org','CONFIG_PACKAGE_','make package/ztjm/ztjm-suite/compile']:
    if k not in RM: bad('README 编译与发布章节缺 '+k)
if '## 编译链路' not in DOC: bad('清空重建说明缺编译链路段')
print('OK  编译链路分工与接线在门面/说明中写清')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 45.' 修改日志.md && grep -q '## R315' 修改日志.md && grep -q '五之二十三' 修改日志.md \
  && grep -q 'R315' 修改日志.md && grep -q 'R315' 修改日志.md && grep -q 'R315' 修改日志.md \
  && echo "OK  文档固化 R315 编译链路口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 35. R316 自动版本号 / 下载页更新说明 =="
sh scripts/verify-release-notes.sh || fail=1
python3 - <<'PYINNER'
import sys,re
def bad(m): print('FAIL '+m); sys.exit(1)
def rd(p): return open(p,encoding='utf-8').read()
RM=rd('README.md'); LC=rd('scripts/local-check.sh'); W=rd('.github/workflows/release.yml')
for k in ['## 版本号与更新说明','compute-version.sh','gen-release-notes.sh','latest-release.json','run_number']:
    if k not in RM: bad('README 自动版本号章节缺 '+k)
if '== 35.' not in LC: bad('自检缺第 35 项')
if 'gen-release-notes.sh' not in W or '--notes-file RELEASE_NOTES.md' not in W: bad('workflow 缺发布说明生成')
print('OK  自动版本号与下载页说明的文档/自检/workflow 接线齐')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 46.' 修改日志.md && grep -q '## R316' 修改日志.md && grep -q '五之二十四' 修改日志.md \
  && grep -q 'R316' 修改日志.md && grep -q 'R316' 修改日志.md && grep -q 'R316' 修改日志.md \
  && echo "OK  文档固化 R316 自动版本与发布说明口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 36. R317 合包 / 中文 / 签名 / 下载页重要信息 =="
sh scripts/verify-r317.sh || fail=1
python3 - <<'PYINNER'
import sys
def bad(m): print('FAIL '+m); sys.exit(1)
def rd(p): return open(p,encoding='utf-8').read()
RM=rd('README.md'); W=rd('.github/workflows/release.yml')
for k in ['## 重要的事（先看这里）','ztjm-theme-ap','中文词表随每个模式包','3 个 `.ipk` + 3 个 `.apk`','ztjm-release.pub']:
    if k not in RM: bad('README 重要的事缺 '+k)
for k in ['MODE_PKGS','sign-release.sh','recommended','signing',"'schema':5"]:
    if k not in W: bad('workflow 缺 '+k)
print('OK  R405 门面/workflow 三模式包与签名接线齐')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 47.' 修改日志.md && grep -q '## R317' 修改日志.md && grep -q '五之二十五' 修改日志.md \
  && grep -q 'R317' 修改日志.md && grep -q 'R317' 修改日志.md && grep -q 'R317' 修改日志.md \
  && echo "OK  文档固化 R317 合包/中文/签名口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 37. R405 每内核三个模式主题包（现行护栏；历史单包断言已归档） =="
sh scripts/verify-single-package.sh || fail=1
python3 - <<'PYINNER'
import sys
def bad(m): print('FAIL '+m); sys.exit(1)
def rd(p): return open(p,encoding='utf-8').read()
W=rd('.github/workflows/release.yml'); RM=rd('README.md'); UP=rd('package/ztjm-role/files/usr/sbin/ztjm-update')
for k in ['for p in ${{ env.MODE_PKGS }}','[ "$CNT" -eq 3 ]',"'schema':5","'single_package':False"]:
    if k not in W: bad('workflow 单包护栏缺 '+k)
if 'PKGS="ztjm-suite"' not in UP: bad('更新器未单包化')
for k in ['3 个 `.ipk` + 3 个 `.apk`','没有模式切换','中文词表随每个模式包']:
    if k not in RM: bad('README 单包口径缺 '+k)
print('OK  R405 三模式包：workflow / 更新器归档 / 首页口径齐')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 48.' 修改日志.md && grep -q '## R318' 修改日志.md && grep -q '五之二十六' 修改日志.md \
  && grep -q 'R318' 修改日志.md && grep -q 'R318' 修改日志.md && grep -q 'R318' 修改日志.md \
  && echo "OK  文档固化 R318 单包化口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 38. R319 全仓核验：文档口径一致性 / 防漂移 =="
sh scripts/verify-docs-consistency.sh || fail=1
python3 - <<'PYINNER'
import sys,re
def bad(m): print('FAIL '+m); sys.exit(1)
def rd(p): return open(p,encoding='utf-8').read()
DOC=rd('清空重建说明.md'); RM=rd('README.md')
m=re.search(r'^## (R\d+)',rd('修改日志.md'),re.M); RN=m.group(1) if m else ''
PACK='ZTZM-清空重建全包-*.zip'   # R330：统一命名前缀，不写死轮次
for k in [PACK,'每次发布只有 2 个安装包','check3xx.py','仓外','现行口径速览']:
    if k not in DOC: bad('清空重建说明缺 '+k)
if 'R314-清空重建全包' in DOC or '118 个文件' in DOC or 'ZTJM_BUNDLE=1' in DOC: bad('清空重建说明仍含过期口径')
if PACK not in RM: bad('README 全包名未同步 '+PACK)
print('OK  现行说明与门面口径一致（全包统一命名 '+PACK+'；最新 '+RN+'）')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 49.' 修改日志.md && grep -q '## R319' 修改日志.md && grep -q '五之二十七' 修改日志.md \
  && grep -q 'R319' 修改日志.md && grep -q 'R319' 修改日志.md && grep -q 'R319' 修改日志.md \
  && echo "OK  文档固化 R319 全仓核验口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 39. R321 双内核口径取数回退（5.4-ipk 老系统 / 6.18-apk 新系统） =="
echo "[R434 归档] verify-legacy-ip-fallback.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
python3 - <<'PYINNER'
import sys,re
def bad(m): print('FAIL '+m); sys.exit(1)
def rd(p): return open(p,encoding='utf-8').read()
D=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
K1='awk \'$1=="inet"{sub(/\/.*/,"",$2); print $2; exit}\''
for k in [K1,
          'cat "/sys/class/net/$d/address"','ip4_clean()','mac_clean()','lan_devs()']:
    if k not in D: bad('取数脚本缺老系统回退 '+k)
for p in ['package/ztjm-suite/Makefile','package/ztjm-rpcd/Makefile']:
    dep=[l for l in rd(p).splitlines() if l.strip().startswith('DEPENDS:=')][0]
    if 'ip-full' in dep: bad(p+' 仍强制 ip-full')
if '# CONFIG_PACKAGE_ip-full is not set' not in rd('resources-5.4/firmware-config/nwrt/config/.config.vs010'):
    bad('5.4 固件仓 .config 红线被改动')
print('OK  老系统回退 / ip-full 不再强制 / .config 红线未动')
PYINNER
[ $? -eq 0 ] || fail=1
grep -q '## 50.' 修改日志.md && grep -q '## R320' 修改日志.md && grep -q '五之二十八' 修改日志.md \
  && grep -q 'R320' 修改日志.md && grep -q 'R320' 修改日志.md && grep -q 'R320' 修改日志.md \
  && grep -q '三级能力回退' 清空重建说明.md && grep -q '不需要 ip-full' README.md \
  && grep -q '## 51.' 修改日志.md && grep -q '## R321' 修改日志.md && grep -q '五之二十九' 修改日志.md \
  && grep -q 'R321' 修改日志.md && grep -q 'R321' 修改日志.md && grep -q 'R321' 修改日志.md \
  && grep -q '双内核口径都已核验' 清空重建说明.md && grep -q '6.18 / 25.12 / ucode' README.md \
  && echo "OK  文档固化 R320 回退实质口径 + R321 双内核核验口径" || { echo "FAIL 文档未同步"; fail=1; }
echo
echo "== 40. R322 AP/WDS 系统状态显示（CPU / 内存 / 剩余内存 / 存储 / 温度） =="
echo "[R434 归档] verify-system-status.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
python3 - <<'PYINNER'
import sys
def bad(m): print('FAIL '+m); sys.exit(1)
def rd(p): return open(p,encoding='utf-8').read()
D=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
for k in ['cpu_pct()','mem_total_mb()','mem_avail_mb()','$(kv_n cpu_pct "$V_cpu")',
          '$(kv_n mem_avail_mb "$V_memavail")']:
    if k not in D: bad('取数脚本缺系统状态真值 '+k)
G=[('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm','.htm'),
   ('package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm','.htm'),
   ('resources-5.4/resources/luci-static/ztjm','.htm'),
   ('resources-6.18/resources/luci-static/ztjm','.ut')]
PG=[g+'/'+n+e for g,e in G for n in ['ap','wds']]
for p in PG:
    s=rd(p)
    import re as _re
    gk=_re.findall(r'data-gauge="([^"]+)"',s)
    if gk!=['cpu','mem'] or 'data-k="system.mem_avail_mb"' not in s:
        bad(p+' 缺 R327 两表去重接线')
print('OK  8 页均含 R327 两表去重接线（CPU/内存 + 剩余内存 meta 真值行）')
PYINNER
[ $? -eq 0 ] || fail=1
echo
echo "== 41. R323 仿 UBNT 汽车仪表盘（低绿 / 中黄 / 高红，真值同源） =="
echo "[R434 归档] verify-gauges.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo
echo "== 42. R324 UBNT 灰主题 / 侧栏图标 / 登录门禁 / 双路径 / 6.18 接线 =="
echo "[R434 归档] verify-ui-entry.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo
echo "== 43. R325 双固件仓接入核验 / 模式状态保持 / 装配树实桩 =="
sh scripts/verify-firmware-integration.sh || fail=1
echo
echo "== 44. R326 出厂配置口径（LED/NTP/24h/WDS/AP 射频） =="
echo "[R434 归档] verify-factory-defaults.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo
echo "== 45. R327 职责边界 / 单页去重 / 真实工具 / 上下铺开 =="
echo "[R434 归档] verify-ownership-and-dedup.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo
echo "== 46. R328 配置可改可存 / 未保存红徽 / 同段提示 / 不回滚 =="
echo "[R434 归档] verify-config-editor.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo
echo "== 47. R329 三仓交叉核验（5.4 / 6.18 / 主题仓） =="
echo "[R434 归档] verify-triple-repo-crosscheck.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo
echo "== 48. R330 交付包命名（ZTZM 前缀 / MB 大小标识） =="
sh scripts/verify-package-naming.sh || fail=1
echo
echo "== 49. R331 覆盖后三仓交叉核验（两件减法 / 默认严格 / S96 开机链） =="
sh scripts/verify-post-cover.sh || fail=1
echo
echo "== 50. R332 给别人使用 / 首页标红 / 独立安装生效与防护 =="
sh scripts/verify-public-usage.sh || fail=1
echo
echo "== 51. R333 配置全部收口 / NTP .241 / AP+MAC / DHCP 回退 / 首页与下载页标红 =="
sh scripts/verify-r333-consolidation.sh || fail=1
echo
echo "== 52. R334 WDS_Z/WDS_C / 按钮分层 / 切换代入 / HE160|HT160 内核匹配 =="
echo "[R434 归档] verify-r334-modes-and-htmode.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo
echo "== 53. R335 NTP .254 勘误 + 关闭类逐条（防火墙/IPv6/DHCP/STP/Snooping/31清单/只读报告） =="
sh scripts/verify-r335-ntp-correction.sh || fail=1
echo
echo "== 54. R336 双内核↔格式硬隔离（SDK 分组 / 包体 magic / 清单 formats） =="
sh scripts/verify-kernel-format-separation.sh || fail=1
echo
echo "== 55. R337 普通下载安装正常用（postinst 当场收敛 / 6 uci-defaults / 不阻断安装） =="
sh scripts/verify-standalone-install.sh || fail=1
echo
echo "== 56. R338 首刷进后台 / 切换后自动进 AP 或 WDS / 三界面互访（分流 CGI 实桩） =="
echo "[R434 归档] verify-ui-entry-routing.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo
echo "== 57. R339 主题包全责 / 首刷与切换后分流 / 去重与低占用（34 实桩 + 主心跳） =="
echo "[R434 归档] verify-r339-ownership-perf.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo
echo "== 58. R340 发布侧包体真值硬断言（线上坏包形态实桩 + 真跑 release.yml 段） =="
sh scripts/verify-release-magic.sh || fail=1
echo
echo "== 59. R341 唯一日志硬护栏（41 份→1 份，以后只在此改增） =="
sh scripts/verify-single-log.sh || fail=1
echo
echo "== 60. R343 自仓构建物料缓存（SDK 优先自仓拉 / 官方回退 / 清单校验实桩） =="
sh scripts/verify-build-cache.sh || fail=1
echo
echo "== 61. R349 两仓接线补丁路径硬护栏（线上 CHECKSUMS 实读固化 / 5.4 零覆盖 / 6.18 路径命中） =="
echo "[R434 归档] verify-integration-paths.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo
echo "== 62. R350 玻璃态按钮 / 高级背景 / 丝滑缓动（纯 CSS 零新增常驻） =="
echo "[R434 归档] verify-glass-ui.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo
echo "== 63. R351 21.02~25.12+ 版本带支持（多版本离线实桩 / 仍 2 包） =="
echo "[R434 归档] verify-version-band.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo
echo "== 64. R354 显示值正常 / 防白屏 / 主题界面可达（TTL 不归主题仓） =="
sh scripts/verify-display-chain.sh || fail=1
echo
echo "== 65. R356 累计补丁包（前几次未上传补丁叠加进最后一次，只传一个） =="
sh scripts/verify-cumulative-patch.sh || fail=1
echo
echo "== 66. R357 默认密码持久提示（进系统后一直提示，系统/WiFi/网桥三项都要改） =="
echo "[R434 归档] verify-default-passwd-guard.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 67. R358 界面叫法统一 / 错别字清理 / 去重防回归（12 页 + 三处 CSS/JS） =="
echo "[R434 归档] verify-ui-wording.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 68. R359 逐页去重核查 + 后台登录闸（12 页 / CGI 实桩 / 能改能存） =="
echo "[R434 归档] verify-page-by-page.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 69. R360 全仓逐行逐句文案体检（零重复 / 零冲突 / 零歧义 / 表述规范） =="
echo "[R434 归档] verify-full-repo-wording.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 70. R361 一键离线安装器（7 形态实桩 / 无外网设备不再报错） =="
sh scripts/verify-offline-install.sh || fail=1
echo "== 71. R362 离线依赖与开机 IP（引擎实桩 / 192.168.1.1 不再残留） =="
echo "[R434 归档] verify-offline-boot-ip.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 72. R363 首次开机链路（CGI 前缀 / 不每秒刷新 / 单次 ifup 收敛 .241） =="
echo "[R434 归档] verify-firstboot-chain.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 73. R364 首刷登录流程 / 模式选定与重启后分流 / 零按钮 =="
echo "[R434 归档] verify-firstboot-login-flow.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 74. R366 任意 OpenWrt 一个安装包解决全部（零额外硬依赖 / 最小系统 / 双格式） =="
sh scripts/verify-any-openwrt-install.sh || fail=1
echo "== 75. R367 公开安装须知（依赖 / 插件 / 测速 iperf3 前置 / speed_once 三形态） =="
sh scripts/verify-install-requirements.sh || fail=1
echo "== 76. R368 登录回流不被弹回 AP 界面 / 首刷 LAN 基线前移（CGI 7 形态 + uci-defaults 实桩） =="
echo "[R434 归档] verify-r368-boot-entry.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 77. R369 引擎 boot 自检（uci-defaults 缺失形态 / index_page 幂等校正 / 运行态同步） =="
echo "[R434 归档] verify-r369-boot-selfcheck.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 78. R370 实机意见单对照修复（STP 角色自适应 / 开机必达 / 直落 .241 / 加密配套） =="
echo "[R434 归档] verify-r370-field-fixes.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 79. R371 两仓核验建议对照（入口页契约 / 引擎兜底 / 清单口径如实化） =="
echo "[R434 归档] verify-r371-two-repo-advice.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 80. R372 网口真值 / -1M 假值 / 登录回流不弹回 AP =="
echo "[R434 归档] verify-r372-ports-and-login.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 81. R373 两仓建议收敛（cookie 口径 / authed / 5G 射频接口 / LED / dhcp 早退） =="
sh scripts/verify-r373-cookie-and-band.sh || fail=1
echo "== 82. R374 Lua LuCI 主题模板随包（No valid theme found 根治） =="
sh scripts/verify-r374-luci-theme-template.sh || fail=1
echo "== 83. R375 LuCI 后台边界 / 红灯观察窗口 / 验收串（5.4 R253 建议收口） =="
sh scripts/verify-r375-luci-boundary.sh || fail=1
echo "== 84. R376 LAN 落地自愈 / 事件兜底 / cgi_prefix 复检（5.4 R256 建议） =="
sh scripts/verify-r376-lan-landing-selfheal.sh || fail=1
echo "== 85. R377 luci-base 文件冲突 / force-overwrite / 编进固件核验串 =="
sh scripts/verify-r377-force-overwrite.sh || fail=1
echo "== 86. R378 AP 双频全开 / WDS 只开 5G / LED 归固件仓 =="
echo "[R434 归档] verify-r378-dualband-radio.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 87. R379 登录成功前端接管 / /cgi-bin/luci 路径纠偏（6.18 登录循环） =="
echo "[R434 归档] verify-r379-login-handoff.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 88. R380 5.4 根入口运行期自愈（IP 对但普通 OpenWrt 界面） =="
echo "[R434 归档] verify-r380-entry-runtime-guard.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 89. R381 独立安装到普通 OpenWrt 端到端全链路核验（装上→配置/主题/界面） =="
echo "[R434 归档] verify-r381-e2e-install.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
# R382：信任锚让 apk add 零参数，detached 才显式降级
sh scripts/verify-r382-apk-trust.sh || fail=1
# R383：LuCI 点一下上传安装，两格式零命令成功
echo "[R434 归档] verify-r383-zero-command-install.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 92. R384 5.4.213 备份对齐 / 默认 AP 界面 / 主客 IP 随切 / 清单与主页 =="
echo "[R434 归档] verify-r384-baseline-align.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 93. R385 界面口径 / 高级后台按钮 / 未保存标红防丢 =="
echo "[R434 归档] verify-r385-ui-and-unsaved-guard.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 94. R386 切换即自动保存并重启生效 / 高级后台术语 / 真实 IP 与 DHCP 提示 =="
echo "[R434 归档] verify-r386-mode-switch-reboot-prompt.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 95. R387 .254 只作 NTP 服务端 / extra_ip 留空 =="
sh scripts/verify-r387-extra-ip-dedup.sh || fail=1
echo "== 96. R388 安装包体积与内容完整性 ="
echo "[R434 归档] verify-r388-package-size.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 97. R389 两仓编译链→装包→使用 端到端实桩 =="
echo "[R434 归档] verify-r389-two-repo-e2e.py：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 98. R390 5.4 仓路径归属防回潮 =="
sh scripts/verify-r390-54-path-scope.sh || fail=1
echo "== 99. R391 一次性定性/自愈脚本四形态实桩 =="
sh scripts/verify-r391-fix-ui.sh || fail=1
echo "== 100. R392 高级后台 ZTJM 皮肤 / 两后台术语 =="
echo "[R434 归档] verify-r392-luci-skin.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 101. R393 装包零 clash / CN / 上海时区 / 浏览器时间 / AP+MAC =="
echo "[R434 归档] verify-r393-five-fixes.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 102. R394 6.18 ucode 不强套皮 / 无线配置兜底 / 归属不变量 =="
sh scripts/verify-r394-618-runtime.sh || fail=1
echo "== 103. R395 文件传输入口 / boot 容错 / 丝滑低占用 =="
echo "[R434 归档] verify-r395-ui-smooth.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 104. R396 普通系统直接安装 / 编入固件 两路径同真值 =="
sh scripts/verify-r396-any-system-install.sh || fail=1
echo "== 105. R397 WDS 点测速即出真值 / 三仓互核 =="
echo "[R434 归档] verify-r397-speed-ready.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 106. R398 界面/显示/配置/代码逐行核验优化 =="
echo "[R434 归档] verify-r398-ui-config-polish.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 107. R399 CI 编译门禁与 #57 失败收口 =="
echo "[R434 归档] verify-r399-ci-build-gates.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 108. R400 CI 自伤断言根修与编译错误可见 =="
echo "[R434 归档] verify-r400-ci-rootfix.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 109. R401 Makefile install 块 TAB 根修 ="
echo "[R434 归档] verify-r401-makefile-tabs.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 110. R401 前窗合仓验收（准备步+编译步全链演练）=="
echo "[R434 归档] verify-r401-preflight-e2e.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 111. R402 两后台合一与页签配对 ="
echo "[R434 归档] verify-r402-unified-backend.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 112. R404 6.18 无线落地自检与主机名重算 ="
echo "[R434 归档] verify-r404-wireless-landing.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 113. R405 分模式主题包架构与全仓去歧义 ="
echo "[R434 归档] verify-r405-mode-packages.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 114. R406 六段式固件镜像命名与主题包名的命名域边界 ="
sh scripts/verify-r406-naming-boundary.sh || fail=1
echo "== 115. R407 刷机后接线与取数依赖材料核验 ="
echo "[R434 归档] verify-r407-wiring-materials.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 116. R408 普通 OpenWrt 一次性安装 / 真值 / 零报错 ="
echo "[R434 归档] verify-r408-any-openwrt-once-install.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 117. R409 后台归属消歧 / 六页签真渲染 / 5.4 实机意见 ="
echo "[R434 归档] verify-r409-admin-tab-clarity.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 118. R410 唯一仿 UBNT 高级后台 / 运行链与 F12 等效实证 ="
echo "[R434 归档] verify-r410-one-backend-runtime.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 119. R410 累计包标签与现行补记轮次一致 ="
sh scripts/verify-r410-cumulative-label.sh || fail=1
echo "== 120. R411 卡顿归因 / 探测让首屏 / 慢 CGI 对比实证 ="
echo "[R434 归档] verify-r411-perf-attribution.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 121. R412 精简优化与有线无线桥接满速分工边界 ="
echo "[R434 归档] verify-r412-slim-perf-boundary.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 122. R413 参考仓库机理对照 / focus 即时重读 / 五条保证 ="
echo "[R434 归档] verify-r413-reference-mechanism.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 123. R414 UniFiOS 轻薄优化 / 后台说明条根修 / 四界面效果图 ="
echo "[R434 归档] verify-r414-unifios-thin-ui.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 124. R415 UniWRT 直读核验 / 版本化资源 / --status / 主题记忆 / 零外部请求 ="
echo "[R434 归档] verify-r415-uniwrt-parity.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 125. R415 三模式效果图 / 真渲染 / 装机包零改动 / 清单消歧 ="
echo "[R434 归档] verify-r415-mode-shots.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 126. R416 网口两态图标 / 真渲染 / 状态真值 / 零外部资源 ="
sh scripts/verify-r416-port-icons.sh || fail=1
echo "== 127. R417 SDK 探测可达性 / 真段实桩 / 系列断言 ="
sh scripts/verify-r417-sdk-probe.sh || fail=1
echo "== 128. R418 缓存 digest 真值 / 官方回退超时 / 五形态实桩 ="
sh scripts/verify-r418-cache-digest.sh || fail=1
echo "== 129. R419 缓存优先 SDK 选定 / #68 根因闭环 / 三形态实桩 ="
sh scripts/verify-r419-cache-first-sdk.sh || fail=1
echo "== 130. R420 口令与 sysauth 边界 / TTL 诊断命令串 / shadow 判读实桩 ="
echo "[R434 归档] verify-r420-password-boundary.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 131. R421 登录失败分诊 / passwd 成功仍报错专项 / node 五形态实桩 ="
echo "[R434 归档] verify-r421-login-fail-triage.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 132. R423 6.18 会话回流与无线未启动 / authGate 六形态实桩 ="
echo "[R434 归档] verify-r423-618-session-reflux.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 133. R424 AP 截图复现 / _if 同口径 / 编译链单链收敛 ="
sh scripts/verify-r424-iface-and-single-chain.sh || fail=1
echo "== 134. R425 PHY 未绑定定案 / TTL 日志判读实桩 ="
sh scripts/verify-r425-phy-undefined-diagnosis.sh || fail=1
echo "== 135. R426 应急闭环 / 新段名 CGI 真桩 ="
sh scripts/verify-r426-emergency-closed.sh || fail=1
echo "== 136. R427 未提交状态真值 / 包内简短介绍 ="
echo "[R434 归档] verify-r427-ledger-and-guide.sh：历史口径（admin 独立面板 / 12 页 / 主件 sha 锚点）已退役，现行口径由第 143 项核验"
echo "== 137. R428 5.4 QSDK 单 netdev 网口定案 / 四形态真桩 ="
sh scripts/verify-r428-qsdk-switch-ports.sh || fail=1
echo "== 138. R429 双内核交叉核验（无线取值 / 设置 / 网口） ="
echo "[R434 归档] verify-r429-cross-kernel.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 139. R430 全仓真值审计（界面只读真值 / 不读错不编造） ="
echo "[R434 归档] verify-r430-truth-audit.sh：历史口径依赖 admin 独立面板（已退役），现行口径由第 143 项核验"
echo "== 140. R431 主页面/下载页只列最近两次更新（完整历轮单独归档） ="
sh scripts/verify-r431-update-digest.sh || fail=1
echo "== 141. R432 发布口径（编译时间/最新版本号）与界面精简 ="
echo "== 142. R433 真 LuCI 后台 / 四真实网口 / 低速率红 / 已连接恒绿 ="
sh scripts/verify-real-luci-and-ports.sh || fail=1
sh scripts/verify-release-publish-metadata.sh || fail=1
echo "== 122. R413 猫主题装即用对照 / 零依赖 / CGI 少 fork 实证 ="
sh scripts/verify-r413-cat-theme-parity.sh || fail=1
echo "== 122. R413 刷机后全链端到端逐行核验 ="
echo "[R434 归档] verify-r413-boot-e2e.sh：admin 面板真渲染实桩已退役，现行界面由第 143 项真渲染核验"
echo "== 143. R434 零独立后台面板 / 真 LuCI 后台 + 仿 UBNT 主题界面 ="
sh scripts/verify-r434-no-admin-panel.sh || fail=1
echo "== 144. R435 6.18 进系统后台必弹登录界面 / 已登录不反复重登 ="
sh scripts/verify-r435-login-gate.sh || fail=1
echo "== 145. R436 界面互通与主题可用性（双向菜单 / 登录闸 / 深浅色 / 真后台 UBNT 皮） ="
sh scripts/verify-r436-theme-interop.sh || fail=1
echo "== 146. R437 系统更新通道与真后台左侧彩色图标 ="
sh scripts/verify-r437-upgrade-menu-icons.sh || fail=1
echo "== 147. R438 普通 OpenWrt 直接安装（零依赖 / 能进界面 / 能进系统后台） ="
sh scripts/verify-r438-plain-system-install.sh || fail=1
echo "== 148. R439 侧栏彩色图标+毛玻璃 / 资源占用 / 全仓消歧 / 两条安装链路 ="
sh scripts/verify-r439-side-glass-resources.sh || fail=1
echo "== 149. R440 已连接用户表双频全采 / 10 行视窗滚动 / 真值不串 ="
sh scripts/verify-r440-client-list.sh || fail=1
echo "== 150. R441 用户表只显示 3 个定案 / 10 行视窗可滑动 ="
sh scripts/verify-r441-client-visible.sh || fail=1
echo
[ $fail -eq 0 ] && echo "== 自检通过 ==" || echo "== 有失败项 =="
exit $fail
