#!/bin/sh
# 交付自检：11 段，全过退出码 0。CI 与提交前必跑。
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
S=0; F=0
ok(){ echo "  [ok] $1"; S=$((S+1)); }
ng(){ echo "  [x]  $1"; F=$((F+1)); }
has(){ grep -q "$2" "$1" 2>/dev/null && ok "$3" || ng "$3"; }
nofile(){ [ ! -f "$1" ] && ok "$3" || ng "$3"; }

echo "== 1 冻结点：几何与圆角 =="
has "$ROOT/src/htdocs/ztjm/css/ztjm-fusion.css" "240px"  "侧栏 240px"
has "$ROOT/src/htdocs/ztjm/css/ztjm-fusion.css" "56px"   "顶栏 56px"
has "$ROOT/src/htdocs/ztjm/css/ztjm-fusion.css" "13px"   "字号 13px"
has "$ROOT/src/htdocs/ztjm/css/ztjm-fusion.css" "26px"   "行高 26px"

echo "== 2 信号条唯一组件 =="
has "$ROOT/src/htdocs/ztjm/css/ztjm-fusion.css" ".ztjm-sig"        "CSS .ztjm-sig"
has "$ROOT/src/htdocs/ztjm/js/ztjm-api.js"      "renderSig"        "JS renderSig"
has "$ROOT/src/htdocs/ztjm/js/ztjm-api.js"      "信号值"            "含「信号值」前缀"
has "$ROOT/src/htdocs/ztjm/js/ztjm-api.js"      "n >= -55"         "三档阈值 -55"
has "$ROOT/src/htdocs/ztjm/js/ztjm-api.js"      "n >= -65"         "三档阈值 -65"

echo "== 3 条数与滚动 =="
grep -hE "^\s*max-height:\s*calc\(10 \* var\(--ztjm-lh\)" "$ROOT/src/htdocs/ztjm/css/ztjm-fusion.css" >/dev/null 2>&1 && ok "滚动区 10 行" || ng "滚动区 10 行"
has "$ROOT/src/htdocs/ztjm/css/ztjm-fusion.css" "overscroll-behavior" "滚动不串页"

echo "== 4 不溢出 =="
has "$ROOT/src/htdocs/ztjm/css/ztjm-fusion.css" "text-overflow: ellipsis" "省略号裁剪"
has "$ROOT/src/htdocs/ztjm/css/ztjm-fusion.css" "table-layout: fixed"     "表格定宽"

echo "== 5 取不到显示破折号，无示例数据回落 =="
has "$ROOT/src/htdocs/ztjm/js/ztjm-api.js" "var NA = '—'"         "NA 常量"
grep -q "5745\|演示数据\|demo\|fakeData\|mockData" "$ROOT/src/htdocs/ztjm/js/ztjm-api.js" \
  && ng "取数层无示例数硬编码" || ok "取数层无示例数硬编码"

echo "== 6 浅色只映射颜色 =="
has "$ROOT/src/htdocs/ztjm/css/ztjm-fusion.css" 'data-ztjm-theme="light"' "浅色选择器"
nofile "$ROOT/src/htdocs/ztjm/css/ztjm-light-layout.css" "无独立浅色布局文件"

echo "== 7 性能：无滤镜无框架 =="
grep -hE "^\s*(backdrop-filter|box-shadow: *0 0 [0-9]{2,}px)" "$ROOT/src/htdocs/ztjm/css/ztjm-fusion.css" >/dev/null 2>&1 \
  && ng "无重特效" || ok "无 backdrop-filter / 大模糊"
has "$ROOT/src/htdocs/ztjm/css/ztjm-fusion.css" "ztjm-lowfx"       "低配降级开关"

echo "== 8 双格式打包 =="
[ -f "$ROOT/apk/APKBUILD" ] && ok "APKBUILD(25.x)" || ng "APKBUILD"
[ -f "$ROOT/opkg/control/base/control" ] && ok "opkg control(5.4/6.18)" || ng "opkg control"
has "$ROOT/scripts/install.sh" "apk add"   "安装器支持 apk"
has "$ROOT/scripts/install.sh" "opkg install" "安装器支持 opkg"

echo "== 9 三界面入口 =="
has "$ROOT/src/usr/lib/lua/luci/controller/ztjm.lua" '"ap"'      "AP 入口"
has "$ROOT/src/usr/lib/lua/luci/controller/ztjm.lua" '"wds"'     "WDS 入口"
has "$ROOT/src/usr/lib/lua/luci/controller/ztjm.lua" '"backend"' "后台入口"

echo "== 10 根路径自动跳转 =="
has "$ROOT/src/htdocs/ztjm/index.html" "location.replace" "落地页自动跳转"
has "$ROOT/src/htdocs/ztjm/index.html" "nojump"           "可关闭跳转"

echo "== 11 文案修订项 =="
for w in '链路距离' '桥接模式' '已连接用户' '在线时长'; do
  grep -rq "$w" "$ROOT/docs" 2>/dev/null && ok "术语：$w" || ng "术语：$w"
done

echo
echo "通过 $S 项，失败 $F 项"
[ "$F" -eq 0 ] && exit 0 || exit 1
