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
[ "$A" -eq 3 ] && [ "$W" -eq 2 ] && [ "$C" -eq 0 ] \
  && echo "OK  后台三按钮 / WDS 主客 / AP 无切换" \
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
[ $fail -eq 0 ] && echo "== 自检通过 ==" || echo "== 有失败项 =="
exit $fail
