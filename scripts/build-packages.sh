#!/usr/bin/env bash
# 从本 feed 的 package/*/files 直接组装可安装包（无需完整 OpenWrt SDK）
#   ./scripts/build-packages.sh ipk    # 24.10 / opkg 分支
#   ./scripts/build-packages.sh apk    # 25.12 / apk 分支
#   ./scripts/build-packages.sh all
# 环境变量: ALPINE_APK (apk mkpkg 可执行文件)、DIST_DIR
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
DIST="${DIST_DIR:-$ROOT/dist}"
VER="$(cat "$ROOT/VERSION" | tr -d '[:space:]')"
WORK="$ROOT/.build"
mkdir -p "$DIST"

log() { printf '\033[1;32m[feed]\033[0m %s\n' "$*"; }
die() { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

find_apk() {
  local cand libdir ld
  for cand in "${ALPINE_APK:-}" "/tmp/alpine/sbin/apk" "$(command -v apk 2>/dev/null || true)"; do
    [ -n "$cand" ] && [ -x "$cand" ] || continue
    libdir="$(dirname "$(dirname "$cand")")"
    ld="$libdir/lib/ld-musl-x86_64.so.1"
    if [ -x "$ld" ]; then
      echo "$ld --library-path $libdir/lib:$libdir/usr/lib $cand"
    else
      echo "$cand"
    fi
    return 0
  done
  return 1
}

# 把 package/<名字>/files 摊平成根文件系统布局
stage() {
  local pkgdir="$1" work="$2"
  rm -rf "$work"; mkdir -p "$work/data" "$work/control" "$work/pkg"
  cp -R "$pkgdir/files"/. "$work/data/"
  # OpenWrt 惯例用 files/root/ 承载根文件系统内容，直接组包时上移一级
  if [ -d "$work/data/root" ]; then
    cp -R "$work/data/root"/. "$work/data/"
    rm -rf "$work/data/root"
  fi
  while IFS= read -r -d '' f; do
    sed "s/__THEME_VERSION__/${VER}/g" "$f" > "${f}.__tmp__"
    mv "${f}.__tmp__" "$f"
  done < <(find "$work/data" -type f -name '*.css' -print0)
}

# 从 Makefile 读取 TITLE / DEPENDS，避免两份元数据不一致
meta() {
  local key="$1" f="$2"
  sed -n "s/^[[:space:]]*${key}:=//p" "$f" | head -1 | sed 's/^[[:space:]]*//'
}

pack_ipk() {
  local name="$1" pkgdir="$2" work="$3"
  local out="$DIST/${name}_${VER}-1_all.ipk"
  command -v ar >/dev/null 2>&1 || die "缺少 ar (binutils)"
  cat > "$work/control/control" <<EOF
Package: ${name}
Version: ${VER}-1
Section: luci
Category: Themes
Architecture: all
Maintainer: gggbin2026
Depends: $(meta DEPENDS "$pkgdir/Makefile" | sed 's/+//g' | tr ' ' ',')
Description:  $(meta TITLE "$pkgdir/Makefile")
EOF
  if [ -f "$pkgdir/postinst" ]; then
    cp "$pkgdir/postinst" "$work/control/postinst"
    chmod 755 "$work/control/postinst"
    ( cd "$work/control" && tar czf "$work/pkg/control.tar.gz" ./control ./postinst )
  else
    ( cd "$work/control" && tar czf "$work/pkg/control.tar.gz" ./control )
  fi
  ( cd "$work/data" && tar czf "$work/pkg/data.tar.gz" . )
  echo "2.0" > "$work/pkg/debian-binary"
  ( cd "$work/pkg" && ar r "$out" debian-binary control.tar.gz data.tar.gz >/dev/null 2>&1 )
  log "ipk -> ${out##*/}（$(du -h "$out" | cut -f1)）"
}

pack_apk() {
  local name="$1" pkgdir="$2" work="$3" apkcmd
  # apk-tools 版本格式是 <version>-r<release>
  local out="$DIST/${name}-${VER}-r1.apk"
  apkcmd="$(find_apk)" || die \
"找不到 apk-tools 3 的 mkpkg。本地可用：
  ALPINE_APK=/path/to/alpine/sbin/apk ./scripts/build-packages.sh apk
CI 里由 workflow 自动准备 Alpine minirootfs。"
  local args=(mkpkg
    --info "name:${name}"
    --info "version:${VER}-r1"
    --info "arch:noarch"
    --info "origin:${name}"
    --info "maintainer:gggbin2026"
    --info "description:$(meta TITLE "$pkgdir/Makefile")"
    --info "depends:$(meta DEPENDS "$pkgdir/Makefile" | sed 's/+//g' | tr ' ' ' ')"
    --files "$work/data"
    --output "$out")
  [ -f "$pkgdir/postinst" ] && args+=(--script "post-install:$pkgdir/postinst")
  # apk-tools v3 的 ADB 容器，不能手工拼 tar.gz
  $apkcmd "${args[@]}" >/dev/null
  log "apk -> ${out##*/}（$(du -h "$out" | cut -f1)）"
}

build_all() {
  local fmt="$1" pkgdir name work
  for pkgdir in "$ROOT"/package/*/; do
    [ -f "$pkgdir/Makefile" ] || continue
    name="$(basename "$pkgdir")"
    work="$WORK/$name"
    stage "$pkgdir" "$work"
    case "$fmt" in
      ipk) pack_ipk "$name" "$pkgdir" "$work" ;;
      apk) pack_apk "$name" "$pkgdir" "$work" ;;
    esac
  done
}

case "${1:-all}" in
  ipk) build_all ipk ;;
  apk) build_all apk ;;
  all)
    build_all ipk
    if find_apk >/dev/null 2>&1; then build_all apk
    else log "未找到 apk mkpkg，仅出 ipk"; fi ;;
  *) die "用法: $0 {ipk|apk|all}" ;;
esac
( cd "$DIST" && sha256sum *.ipk *.apk 2>/dev/null || true ) | tee "$DIST/sha256sums.txt"
log "产物在 $DIST/"
