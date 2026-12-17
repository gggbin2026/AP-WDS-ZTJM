#!/bin/sh
# check-ap-copy.sh — AP 页口径断言
# 用途: 保证 AP 页 title 为 "AP 控制台", 且正文/标记不含 "WDS/AP"、"WDS-Z"
# 退出码: 0=通过  1=发现违规(阻断编译/PR)  2=用法错
# 调用: sh scripts/check-ap-copy.sh [资源目录]   缺省自动找 resources-5.4 / resources-6.18
set -u

fail=0
root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"

# 允许出现的 "WDS" 仅限: 产品包名 AP-WDS-ZTJM (登录页品牌/样式注释)、WDS 页自身
scan_ap() {
    f="$1"
    [ -f "$f" ] || return 0
    # 只扫正文: 剔除 Lua/ucode/HTML 注释行, 避免"不许出现X"这类说明文字自伤
    body="$(grep -v '^[[:space:]]*<%#' "$f" \
          | grep -v '^[[:space:]]*{#' \
          | grep -v '^[[:space:]]*#')"

    # 1) title 必须是 "AP 控制台"
    t="$(printf '%s\n' "$body" | grep -o 'data-ztjm-title="[^"]*"' | head -1 | sed 's/.*="//;s/"//')"
    if [ -n "$t" ] && [ "$t" != "AP 控制台" ]; then
        echo "[FAIL] $f : title 为 '$t', 应为 'AP 控制台'"; fail=1
    fi
    if ! grep -q 'data-ztjm-title="AP 控制台"' "$f"; then
        echo "[FAIL] $f : 缺 data-ztjm-title=\"AP 控制台\" 标记"; fail=1
    fi

    # 2) 不许出现 "WDS/AP" 与 "WDS-Z" 两种脏口径
    if printf '%s\n' "$body" | grep -q 'WDS/AP'; then
        echo "[FAIL] $f : 出现 'WDS/AP'(应为纯 AP 口径)"; fail=1
    fi
    if printf '%s\n' "$body" | grep -q 'WDS-Z'; then
        echo "[FAIL] $f : 出现 'WDS-Z'(应为纯 AP 口径)"; fail=1
    fi

    # 3) 模式标记必须是 ap
    if ! printf '%s\n' "$body" | grep -q 'data-ztjm-mode="ap"'; then
        echo "[FAIL] $f : 缺 data-ztjm-mode=\"ap\""; fail=1
    fi
}

for d in "$root/resources-5.4" "$root/resources-6.18" \
         "$root/package/luci-theme-ap-wds-ztjm/htdocs/luci-static/ztjm"; do
    [ -d "$d" ] || continue
    scan_ap "$d/ap.htm"
    scan_ap "$d/ap.ut"
done

# 4) WDS 页须自标 WDS 口径, 不得与 AP 页标题撞车
for f in "$root/resources-5.4/wds.htm" "$root/resources-6.18/wds.ut"; do
    [ -f "$f" ] || continue
    wb="$(grep -v '^[[:space:]]*<%#' "$f" | grep -v '^[[:space:]]*{#' | grep -v '^[[:space:]]*#')"
    wt="$(printf '%s\n' "$wb" | grep -o 'data-ztjm-title="[^"]*"' | head -1 | sed 's/.*="//;s/"//')"
    case "$wt" in
        *WDS*) ;;  # 含 WDS 口径即正确
        "") echo "[WARN] $f : 未设 data-ztjm-title, 建议补 WDS 口径标题" ;;
        *) echo "[FAIL] $f : WDS 页 title='$wt' 应为 WDS 口径"; fail=1 ;;
    esac
done

if [ "$fail" -eq 0 ]; then
    echo "[OK] AP 页口径干净: title=AP 控制台, 无 WDS/AP、无 WDS-Z"
else
    echo "[!] AP 页口径存在问题, 见上方 FAIL 行"
fi
exit "$fail"
