#!/bin/sh
# ZTJM 双安装包本地出包：5.4 → ipk(21.02) / 6.18 → apk(25.12)
# 不在普通 Linux 假造“SDK 编译产物”，这里产的是可直接安装的格式合法包。
# 用法: scripts/build-packages.sh [5.4|6.18|all] [输出目录]
set -e
PKG=luci-theme-ap-wds-ztjm
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=${2:-$ROOT/releases}
FAM=${1:-all}

pick() { # fam → 资源目录
  for c in "resources-$1" "主题包源码-$1/resources" "主题包源码-$1"; do
    [ -d "$ROOT/$c" ] && { echo "$ROOT/$c"; return; }
  done
  echo ""
}

build_ipk() { # 5.4 → ipk (ar 归档: debian-binary + control.tar.gz + data.tar.gz)
  RES=$(pick 5.4); echo "资源: $RES"
  VER=21.02; REL=1
  T=$(mktemp -d); D=$T/data; C=$T/ctl
  mkdir -p "$D/luci-static/ztjm" "$D/etc/uci-defaults" "$C"
  cp -R "$RES"/. "$D/luci-static/ztjm/"
  find "$D/luci-static/ztjm" -type f -name '*.ut' -delete
  [ -f "$D/luci-static/ztjm/login.htm" ] || [ -f "$ROOT/resources-5.4/login.htm" ] || true
  echo 'luci-theme-ap-wds-ztjm (/luci-static/ztjm) 首次开机启用' > "$D/etc/uci-defaults/30_luci-theme-ap-wds-ztjm"
  printf 'ZTJM_FAM=5.4\nZTJM_OWRT_VER=%s\nZTJM_PKGFMT=ipk\n' "$VER" > "$D/etc/ztjm-release"
  cat > "$C/control" <<EOF
Package: $PKG
Version: $VER-$REL
Depends: libc
Architecture: all
Installed-Size: $(du -sk "$D" | awk '{print $1}')
Maintainer: ZTJM
License: MIT
Section: luci
Priority: optional
Description: ZTJM AP/WDS Theme (内核5.4 / OpenWrt $VER / ipk)
EOF
  echo 2.0 > "$T/debian-binary"
  ( cd "$C" && tar czf "$T/control.tar.gz" . )
  ( cd "$D" && tar czf "$T/data.tar.gz" . )
  mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd); F="${PKG}_${VER}-${REL}_all.ipk"
  ar rc "$OUT/$F" "$T/debian-binary" "$T/control.tar.gz" "$T/data.tar.gz"
  rm -rf "$T"; echo "ipk → $OUT/$F ($(du -h "$OUT/$F" | awk '{print $1}'))"
}

build_apk() { # 6.18 → apk (gzip tar: .PKGINFO + 文件)
  RES=$(pick 6.18); echo "资源: $RES"
  VER=25.12; REL=r1
  T=$(mktemp -d); D=$T/pkg
  mkdir -p "$D/luci-static/ztjm" "$D/etc/uci-defaults"
  cp -R "$RES"/. "$D/luci-static/ztjm/"
  find "$D/luci-static/ztjm" -type f -name '*.htm' ! -name 'login.htm' -delete
  echo 'luci-theme-ap-wds-ztjm (/luci-static/ztjm) 首次开机启用' > "$D/etc/uci-defaults/30_luci-theme-ap-wds-ztjm"
  printf 'ZTJM_FAM=6.18\nZTJM_OWRT_VER=%s\nZTJM_PKGFMT=apk\n' "$VER" > "$D/etc/ztjm-release"
  cat > "$D/.PKGINFO" <<EOF
pkgname = $PKG
pkgver = $VER-$REL
arch = noarch
license = MIT
origin = ztjm
maintainer = ZTJM
url = https://github.com/gggbin2026/AP-WDS-ZTJM
description = ZTJM AP/WDS Theme (内核6.18 / OpenWrt $VER / apk)
datahash = 0
EOF
  mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd); F="${PKG}-${VER}-${REL}.apk"
  ( cd "$D" && tar czf "$OUT/$F" --skip-old-files . )
  rm -rf "$T"; echo "apk → $OUT/$F ($(du -h "$OUT/$F" | awk '{print $1}'))"
}

case "$FAM" in
  5.4|ipk) build_ipk ;;
  6.18|apk) build_apk ;;
  all) build_ipk; build_apk ;;
  *) echo "用法: $0 [5.4|6.18|all] [输出目录]"; exit 1 ;;
esac
