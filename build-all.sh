#!/bin/sh
# 按内核/口径分别打包（改完 resources/ 跑一次，几秒出包，完全不碰固件仓库）
# 用法: sh build-all.sh            出两个包
#       sh build-all.sh 6.18       只出 6.18 包
#       sh build-all.sh 5.4 1.1    只出 5.4 包，版本 1.1
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
K=${1:-}
VER=${2:-1.0-r150}
mk(){
  k=$1; ver=$2
  case "$k" in
    6.18) S="$HERE/主题包源码-6.18"; PKG=nwrt-theme-ubnt-618; DATA=usr/share/nwrt-theme ;;
    5.4)  S="$HERE/主题包源码-5.4";  PKG=nwrt-theme-ubnt-54;  DATA=usr/share/nwrt-theme-54 ;;
    *) echo "未知口径: $k"; exit 1 ;;
  esac
  OUT="$HERE/${PKG}_${ver}_all.ipk"
  TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
  mkdir -p "$TMP/ctrl" "$TMP/data/$DATA"
  cp "$S/control/control" "$TMP/ctrl/control"
  cp "$S/control/postinst" "$TMP/ctrl/postinst"
  cp "$S/control/prerm" "$TMP/ctrl/prerm"
  chmod 755 "$TMP/ctrl/postinst" "$TMP/ctrl/prerm"
  sed -i "s|^Version: .*|Version: $ver|" "$TMP/ctrl/control"
  grep -q "^Package: $PKG" "$TMP/ctrl/control" || { echo "control 包名不符: $PKG"; exit 1; }
  ( cd "$S/resources" && find . -type f -print ) | while read f; do
    mkdir -p "$TMP/data/$DATA/$(dirname "$f")"
    cp -f "$S/resources/$f" "$TMP/data/$DATA/$f"
  done
  chmod 755 "$TMP/data/$DATA/revert.sh"
  printf '%s\n' "$ver" > "$TMP/data/$DATA/VERSION"
  ( cd "$TMP/data/$DATA" && find . -type f ! -name MANIFEST.sha256 | sed 's|^\./||' | sort | while read f; do
      printf '%s  %s\n' "$(sha256sum "$f" | cut -d' ' -f1)" "$f"
    done ) > "$TMP/data/$DATA/MANIFEST.sha256"
  printf '2.0\n' > "$TMP/debian-binary"
  ( cd "$TMP/ctrl" && tar czf "$TMP/control.tar.gz" ./control ./postinst ./prerm )
  ( cd "$TMP/data" && tar czf "$TMP/data.tar.gz" ./usr )
  rm -f "$OUT"
  ar rcs "$OUT" "$TMP/debian-binary" "$TMP/control.tar.gz" "$TMP/data.tar.gz"
  echo "[build-all] $k → $(basename "$OUT") · $(wc -c < "$OUT") B · sha256 $(sha256sum "$OUT" | cut -d' ' -f1)"
  echo "            ctrl: $(tar tzf "$TMP/control.tar.gz" | tr '\n' ' ') / data: $(tar tzf "$TMP/data.tar.gz" | wc -l) 项"
  rm -rf "$TMP"; trap - EXIT
}
if [ -n "$K" ]; then mk "$K" "$VER"; else
  mk 6.18 "$VER"; mk 5.4 "$VER"
fi
