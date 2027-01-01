#!/bin/sh
# ============================================================
# R343 · 自仓构建物料缓存「上传器」
# ------------------------------------------------------------
# 目的：把编译常用、但官方源经常 403/空响应/串版的大文件（首要是两份
#   OpenWrt SDK tarball）放到**自己仓库**的固定 Release tag `build-cache`，
#   编译时由 scripts/fetch-build-asset.sh 优先从自仓拉，省得每次赌官方 CDN。
#   R345：宿主改为用户实际上传 SDK 的 `v1.0.33` Release（并保留 build-cache 兼容）；
#         除 MANIFEST.sha256 外同时上传 <name>.sha256 伴随资产，两种真值来源都齐。
#
# 为什么放 Release 资产而不是 git 仓库文件：
#   GitHub 单文件 >100MB 会被拒（SDK 常见 100~200MB）；git clone 每次拖大文件
#   又慢又占 LFS 配额。Release 资产支持大文件，且 CI 用 GITHUB_TOKEN 从同仓
#   下载稳定；`gh release download` 走 API，不走 downloads.openwrt.org。
#   宿主 tag 已被发布流水线清理逻辑排除（R345），不会被自动删除。
#
# 用法（在有 gh + GITHUB_TOKEN 的本地或 CI 里跑一次即可）：
#   sh scripts/cache-build-assets.sh --file ./openwrt-sdk-24.10.8-....tar.zst \
#       --file ./openwrt-sdk-25.12.6-....tar.zst --apply
#   # 默认 dry-run 只打印；--apply 真上传并刷新 MANIFEST.sha256 与 <name>.sha256
#   # 常用小文件也能放：--file ./latest-release.json 等（按名字去重、增量合并 manifest）
#
# 契约：MANIFEST.sha256 为 sha256sum 兼容格式 `<sha256>  <name>` 每行一条，
#   拉取侧逐字节校验；缓存内容坏了/清单对不上就判红回退官方，绝不静默用坏包。
# 铁律：不编译、不解压、不安装、不写 uci、不改 .config、不删已有缓存条目；
#   --apply 只做「确保 build-cache Release 存在 → 上传文件 → 合并刷新 manifest」。
# ============================================================
set -u
REPO="${ZTJM_REPO:-gggbin2026/AP-WDS-ZTJM}"
TAG="${ZTJM_CACHE_TAG:-v1.0.33}"
APPLY=0
FILES=""
while [ $# -gt 0 ]; do
	case "$1" in
		--file) FILES="$FILES ${2:-}"; shift 2 ;;
		--repo) REPO="${2:-}"; shift 2 ;;
		--tag) TAG="${2:-}"; shift 2 ;;
		--apply) APPLY=1; shift 1 ;;
		*) echo "[build-cache] 忽略未知参数: $1" >&2; shift 1 ;;
	esac
done
[ -n "$FILES" ] || { echo "[build-cache] 用法: --file <路径> [--file ...] [--apply]"; exit 2; }
for f in $FILES; do
	[ -f "$f" ] || { echo "::error::[build-cache] 文件不存在: $f"; exit 1; }
done
command -v gh >/dev/null 2>&1 || { echo "::error::[build-cache] 需要 gh CLI"; exit 1; }
[ -n "${GH_TOKEN:-}${GITHUB_TOKEN:-}" ] || echo "::warning::[build-cache] 未设 GH_TOKEN/GITHUB_TOKEN，gh 可能用已登录凭据"

echo "[build-cache] 仓库=$REPO / tag=$TAG / 模式=$([ "$APPLY" -eq 1 ] && echo apply || echo dry-run)"
echo "[build-cache] R345：宿主为已存在的 v1.0.33（SDK 已上传）；本脚本只补校验真值，不重建 Release、不删已有资产"
echo "--- 本次文件（sha256 / 字节）---"
for f in $FILES; do
	sha256sum "$f" | sed "s|  .*/|  |"
	stat -c '  size=%s  name=%n' "$f" | sed 's|.*/||'
done

# manifest 增量合并：先读已有条目，再把本次文件覆盖进去
TMP="$(mktemp -d /tmp/ztjm-cache-XXXXXX)"
trap 'rm -rf "$TMP"' EXIT
MAN="$TMP/MANIFEST.sha256"
: > "$MAN"
if [ "$APPLY" -eq 1 ]; then
	gh release download "$TAG" -p MANIFEST.sha256 -O "$MAN" --repo "$REPO" >/dev/null 2>&1 \
		|| echo "[build-cache] 尚无 MANIFEST.sha256，将新建"
fi
SIDE=""
for f in $FILES; do
	n="$(basename "$f")"
	grep -vF "  $n" "$MAN" > "$MAN.new" 2>/dev/null || : > "$MAN.new"
	mv "$MAN.new" "$MAN"
	( cd "$(dirname "$f")" && sha256sum "$(basename "$f")" ) >> "$MAN"
	# R345：同名伴随 .sha256 资产（拉取器无 MANIFEST 时的真值来源）
	( cd "$(dirname "$f")" && sha256sum "$(basename "$f")" ) > "$TMP/$n.sha256"
	SIDE="$SIDE $TMP/$n.sha256"
done
echo "--- 合并后的 MANIFEST.sha256 ---"
sort -k2 "$MAN" | sed 's/^/  /'
sort -o "$MAN" -k2 "$MAN"

if [ "$APPLY" -ne 1 ]; then
	echo "[build-cache] dry-run：未上传。加 --apply 生效。"
	exit 0
fi

# 确保固定 tag 的 Release 存在（不打 v* 标签、不触发发布流水线）
if ! gh release view "$TAG" --repo "$REPO" >/dev/null 2>&1; then
	SHA="$(gh api "repos/$REPO" --jq '.default_branch' 2>/dev/null \
		| xargs -I{} gh api "repos/$REPO/git/ref/heads/{}" --jq '.object.sha' 2>/dev/null || true)"
	[ -n "$SHA" ] || SHA="$(gh api "repos/$REPO/commits" --jq '.[0].sha' 2>/dev/null | head -1)"
	gh release create "$TAG" --repo "$REPO" --target "$SHA" \
		--title "build-cache（编译物料缓存）" \
		--notes "固定编译物料缓存：OpenWrt SDK 等常用大文件。由 scripts/cache-build-assets.sh 维护，MANIFEST.sha256 逐项校验；发布流水线 fetch-build-asset.sh 优先从这里拉，失败才回退官方。" \
		|| { echo "::error::[build-cache] 创建 $TAG Release 失败"; exit 1; }
fi
# 上传文件（同名覆盖）+ 刷新后的 manifest
UP=""
for f in $FILES; do UP="$UP $f"; done
gh release upload "$TAG" $UP $SIDE "$MAN" --clobber --repo "$REPO" \
	|| { echo "::error::[build-cache] 上传失败"; exit 1; }
echo "[build-cache] ✅ 已上传 $(echo $FILES | wc -w | tr -d ' ') 个文件 + 同名 .sha256 + MANIFEST.sha256"
echo "[build-cache] 拉取入口: https://github.com/$REPO/releases/download/$TAG/<name>"
echo "[build-cache] 提醒：发布流水线清理旧 Release 已排除 v1.0.33 与 build-cache，缓存不会被删。"
