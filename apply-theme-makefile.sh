#!/bin/sh
# ============================================================
#  把“按内核自动选资源”的主题 Makefile 覆盖进 AP-WDS-ZTJM 主题仓
#  用法:
#     sh apply-theme-makefile.sh            # 预览（dry-run）
#     sh apply-theme-makefile.sh --apply    # 真覆盖
#  参数:
#     --theme-repo <路径>   主题仓根目录（默认 ./AP-WDS-ZTJM 或上一级探测）
# ============================================================
set -eu

APPLY=0
THEME_REPO=""
while [ $# -gt 0 ]; do
	case "$1" in
		--apply) APPLY=1 ;;
		--theme-repo) THEME_REPO="${2:-}"; shift ;;
		-h|--help) sed -n '2,12p' "$0"; exit 0 ;;
		*) echo "未知参数: $1"; exit 1 ;;
	esac
	shift
done

SRC_DIR="$(cd "$(dirname "$0")" && pwd)"

# 探测主题仓根
if [ -z "$THEME_REPO" ]; then
	for c in "$SRC_DIR/AP-WDS-ZTJM" "$SRC_DIR/../AP-WDS-ZTJM" "$PWD/AP-WDS-ZTJM" "$PWD"; do
		if [ -d "$c/package" ] && [ -d "$c/主题包源码-6.18" ]; then
			THEME_REPO="$c"; break
		fi
	done
fi
if [ -z "$THEME_REPO" ] || [ ! -d "$THEME_REPO/package" ]; then
	echo "❌ 找不到主题仓根（需含 package/ 与 主题包源码-6.18/）。用 --theme-repo 指定。"
	exit 1
fi
THEME_REPO="$(cd "$THEME_REPO" && pwd)"
DST_PKG="$THEME_REPO/package/luci-theme-ap-wds-ztjm"

echo "==> 主题仓: $THEME_REPO"
echo "==> 目标包: $DST_PKG"
echo "==> 模式  : $([ "$APPLY" = 1 ] && echo '覆盖(APPLY)' || echo '预览(DRY-RUN)')"
echo

do_copy() {
	src="$1"; dst="$2"
	if [ "$APPLY" = 1 ]; then
		mkdir -p "$(dirname "$dst")"
		cp -a "$src" "$dst"
		[ -x "$dst" ] || chmod +x "$dst" 2>/dev/null || true
		echo "  ✅ 覆盖  $dst"
	else
		if [ -f "$dst" ]; then echo "  · 将覆盖  $dst"; else echo "  · 将新建  $dst"; fi
	fi
}

# 1) Makefile（核心：按内核选资源）
do_copy "$SRC_DIR/package/luci-theme-ap-wds-ztjm/Makefile" "$DST_PKG/Makefile"
# 2) uci-defaults（首次开机切主题）
do_copy "$SRC_DIR/package/luci-theme-ap-wds-ztjm/files/root/etc/uci-defaults/30_luci-theme-ap-wds-ztjm" \
        "$DST_PKG/files/root/etc/uci-defaults/30_luci-theme-ap-wds-ztjm"

# 3) 资源目录自检（不覆盖，只提示）
echo
echo "==> 资源目录自检（主题仓根下应有这两套，Makefile 按内核自动选）:"
for d in "主题包源码-5.4/resources" "主题包源码-6.18/resources" "resources"; do
	if [ -d "$THEME_REPO/$d" ]; then
		n=$(find "$THEME_REPO/$d" -type f | wc -l | tr -d ' ')
		echo "  ✅ $d  ($n 个文件)"
	else
		echo "  ⚠️  缺失 $d  （编译该内核时会尝试回退到 resources/）"
	fi
done

echo
if [ "$APPLY" = 1 ]; then
	echo "✅ 完成。接下来在固件编译仓跑你的 ZTJM feed 补丁即可，Makefile 会自动按内核选资源。"
	echo "   校验：grep ZTJM_RES_DIR $DST_PKG/Makefile"
else
	echo "（预览）确认无误后加 --apply 真覆盖：  sh apply-theme-makefile.sh --apply --theme-repo <主题仓路径>"
fi
