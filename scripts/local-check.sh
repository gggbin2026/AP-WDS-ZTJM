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
[ $fail -eq 0 ] && echo "== 自检通过 ==" || echo "== 有失败项 =="
exit $fail
