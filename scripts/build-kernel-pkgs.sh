#!/usr/bin/env bash
# 把仓库里真实的两套主题源码，按目标分支的包格式各出一个安装包。
#   6.18 / 25.12+ (apk)  -> dist/nwrt-theme-ubnt-618-<版本>.apk
#   5.4  / 24.10- (opkg) -> dist/nwrt-theme-ubnt-54_<版本>_all.ipk
#
# 用法: ./scripts/build-kernel-pkgs.sh [版本号]   默认取根 VERSION
# 环境变量: ALPINE_APK (apk-tools 3 的 apk 可执行)、DIST_DIR
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
VER="${1:-$(cat "$ROOT/VERSION" | tr -d '[:space:]')}"
DIST="${DIST_DIR:-$ROOT/dist}"
WORK="$ROOT/.build-kernel"
mkdir -p "$DIST"

log() { printf '\033[1;32m[kernel]\033[0m %s\n' "$*"; }
die() { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

find_apk() {
  local cand libdir ld
  for cand in "${ALPINE_APK:-}" "/tmp/alpine/sbin/apk" "$(command -v apk 2>/dev/null || true)"; do
    [ -n "$cand" ] && [ -x "$cand" ] || continue
    libdir="$(dirname "$(dirname "$cand")")"
    ld="$libdir/lib/ld-musl-x86_64.so.1"
    [ -x "$ld" ] && echo "$ld --library-path $libdir/lib:$libdir/usr/lib $cand" || echo "$cand"
    return 0
  done
  return 1
}

# 6.18：apk-tools v3 的 ADB 容器，必须用 apk mkpkg；post-install 直接复用现有 postinst
pack_618_apk() {
  local S="$ROOT/主题包源码-6.18" work="$WORK/618" apkcmd
  apkcmd="$(find_apk)" || die \
"6.18 分支需要 apk-tools 3 的 apk mkpkg。CI 里由 workflow 准备 Alpine minirootfs；
本地可用 ALPINE_APK=/path/to/alpine/sbin/apk $0"
  rm -rf "$work"; mkdir -p "$work/data/usr/share/nwrt-theme"
  cp -R "$S/resources"/. "$work/data/usr/share/nwrt-theme/"
  printf '%s\n' "$VER" > "$work/data/usr/share/nwrt-theme/VERSION"
  ( cd "$work/data/usr/share/nwrt-theme" && \
    find . -type f ! -name MANIFEST.sha256 | sed 's|^\./||' | sort | while read -r f; do
      printf '%s  %s\n' "$(sha256sum "$f" | cut -d' ' -f1)" "$f"
    done ) > "$work/data/usr/share/nwrt-theme/MANIFEST.sha256"
  chmod 755 "$work/data/usr/share/nwrt-theme/revert.sh"
  # apk 版本格式必须是 <version>-r<release>
  local out="$DIST/nwrt-theme-ubnt-618-${VER}-r1.apk"
  $apkcmd mkpkg \
    --info "name:nwrt-theme-ubnt-618" \
    --info "version:${VER}-r1" \
    --info "arch:noarch" \
    --info "origin:nwrt-theme-ubnt-618" \
    --info "maintainer:gggbin2026" \
    --info "description:UBNT dark theme + AP/WDS run UI (6.18 static resources)" \
    --files "$work/data" \
    --script "post-install:$S/control/postinst" \
    --output "$out" >/dev/null
  log "6.18 / apk -> ${out##*/}（$(du -h "$out" | cut -f1)）"
}

# 5.4：opkg 的 ar 归档，沿用仓库自带 build-all.sh 的口径
pack_54_ipk() {
  local S="$ROOT/主题包源码-5.4" work="$WORK/54"
  rm -rf "$work"; mkdir -p "$work/ctrl" "$work/data/usr/share/nwrt-theme-54"
  cp "$S/control/control" "$work/ctrl/control"
  cp "$S/control/postinst" "$work/ctrl/postinst"
  cp "$S/control/prerm"   "$work/ctrl/prerm"
  chmod 755 "$work/ctrl/postinst" "$work/ctrl/prerm"
  sed -i "s|^Version: .*|Version: ${VER}-r1|" "$work/ctrl/control"
  cp -R "$S/resources"/. "$work/data/usr/share/nwrt-theme-54/"
  printf '%s\n' "$VER" > "$work/data/usr/share/nwrt-theme-54/VERSION"
  ( cd "$work/data/usr/share/nwrt-theme-54" && \
    find . -type f ! -name MANIFEST.sha256 | sed 's|^\./||' | sort | while read -r f; do
      printf '%s  %s\n' "$(sha256sum "$f" | cut -d' ' -f1)" "$f"
    done ) > "$work/data/usr/share/nwrt-theme-54/MANIFEST.sha256"
  chmod 755 "$work/data/usr/share/nwrt-theme-54/revert.sh"
  local out="$DIST/nwrt-theme-ubnt-54_${VER}-1_all.ipk"
  printf '2.0\n' > "$work/debian-binary"
  ( cd "$work/ctrl" && tar czf "$work/control.tar.gz" ./control ./postinst ./prerm )
  ( cd "$work/data" && tar czf "$work/data.tar.gz" ./usr )
  command -v ar >/dev/null 2>&1 || die "缺少 ar (binutils)"
  ( cd "$work" && ar rcs "$out" debian-binary control.tar.gz data.tar.gz )
  log "5.4 / ipk -> ${out##*/}（$(du -h "$out" | cut -f1)）"
}

pack_54_ipk
pack_618_apk
( cd "$DIST" && sha256sum nwrt-theme-ubnt-* 2>/dev/null || true ) > "$DIST/kernel-sha256sums.txt"
log "完成，产物在 $DIST/"
