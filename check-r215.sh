#!/bin/sh
# R215 自检：条款一致性。退出码 0 才允许提交。
D=$(cd "$(dirname "$0")" && pwd); F=$D/docs/R215-修改清单.md; L=$D/docs/R215-修改日志.md; T=$D/docs/R215-文案修订表.md; C=$D/htdocs/ztjm/css/ztjm-fusion-r215.css
ok=0; ng=0
t(){ printf '%-22s %s\n' "$1" "$2"; [ "$2" = OK ] && ok=$((ok+1)) || ng=$((ng+1)); }
t "清单存在"      "$([ -f "$F" ] && echo OK || echo NG)"
t "日志存在"      "$([ -f "$L" ] && echo OK || echo NG)"
t "文案表存在"    "$([ -f "$T" ] && echo OK || echo NG)"
t "CSS契约存在"   "$([ -f "$C" ] && echo OK || echo NG)"
t "链路距离条款"  "$(grep -q "链路距离" "$T" && echo OK || echo NG)"
t "禁止两端距离网桥" "$(grep -q "两端距离 网桥" "$T" && ! grep -q '^| WDS KPI 第4卡 标签 | 两端距离 网桥 | 两端距离 网桥' "$T" && echo OK || echo NG)"
t "10条条款"      "$(grep -q "Ping 10 条可视" "$F" && echo OK || echo NG)"
t "信号条唯一组件" "$(grep -q 'ztjm-sig' "$C" && echo OK || echo NG)"
t "浅色仅变量"    "$(grep -q 'data-ztjm-theme="light"' "$C" && echo OK || echo NG)"
t "网段172.10.10" "$(grep -q "172.10.10.x" "$T" && echo OK || echo NG)"
t "禁止192.168"   "$(grep -q "禁止 192.168" "$T" && echo OK || echo NG)"
t "冻结点1920x1080" "$(grep -q "1920×1080" "$F" && echo OK || echo NG)"
t "四步流程"      "$(grep -q "强制四步流程" "$F" && echo OK || echo NG)"
t "内核5.4/6.18"  "$(grep -q "5.4 / 6.18" "$F" && echo OK || echo NG)"
echo "== R215 自检：通过 $ok / 失败 $ng =="
[ "$ng" = 0 ] && exit 0 || exit 1
