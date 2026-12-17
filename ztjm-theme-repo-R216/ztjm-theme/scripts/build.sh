#!/bin/sh
# 构建：25.x 出 APK（abuild -r）；5.4/6.18 出 IPK（opkg-build / 内置打包）
# 用法：sh scripts/build.sh [apk|ipk|all]   默认 all
set -e
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
OUT="$ROOT/out"; mkdir -p "$OUT"
MODE=${1:-all}
SUBS="base ap wds luci"

build_ipk(){
  command -v opkg-build >/dev/null 2>&1 || { echo "[!] 未找到 opkg-build，跳过 IPK"; return 0; }
  for s in $SUBS; do
    d="$ROOT/opkg/build/$s"
    rm -rf "$d"; mkdir -p "$d/CONTROL"
    cp -a "$ROOT/src/." "$d/" 2>/dev/null || true
    cp "$ROOT/opkg/control/$s/control" "$d/CONTROL/control"
    [ -f "$ROOT/opkg/control/$s/postinst" ] && cp "$ROOT/opkg/control/$s/postinst" "$d/CONTROL/postinst"
    [ -f "$ROOT/opkg/control/$s/prerm" ]   && cp "$ROOT/opkg/control/$s/prerm"   "$d/CONTROL/prerm"
    chmod +x "$d"/CONTROL/post* "$d"/CONTROL/prerm 2>/dev/null || true
    ( cd "$ROOT/opkg/build" && opkg-build -o root -g root "$s" "$OUT" ) \
      && echo "[ok] IPK $s" || echo "[x] IPK $s 失败"
  done
}

build_apk(){
  command -v abuild >/dev/null 2>&1 || { echo "[!] 未找到 abuild，跳过 APK"; return 0; }
  ( cd "$ROOT/apk" && abuild -r ) && echo "[ok] APK 构建完成（见 ~/packages）" \
    || echo "[x] APK 构建失败"
}

case "$MODE" in
  apk) build_apk ;;
  ipk) build_ipk ;;
  all) build_ipk; build_apk ;;
  *) echo "用法: $0 [apk|ipk|all]"; exit 1 ;;
esac
echo "产物目录: $OUT"
