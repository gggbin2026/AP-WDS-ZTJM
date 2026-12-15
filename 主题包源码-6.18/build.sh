#!/bin/sh
# nwrt-theme-ubnt · 主题包制作脚本（改完 resources/ 里的文件跑一次即可，几秒出包）
# 用法: sh build.sh [版本号]   例: sh build.sh 1.1-r151
# 产物: ../nwrt-theme-ubnt_<版本>_all.ipk
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
VER=${1:-1.0-r150}
OUT="$HERE/../nwrt-theme-ubnt_${VER}_all.ipk"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/ctrl" "$TMP/data/usr/share/nwrt-theme/fonts"
cp "$HERE/control/control" "$TMP/ctrl/control"
cp "$HERE/control/postinst" "$TMP/ctrl/postinst"
cp "$HERE/control/prerm" "$TMP/ctrl/prerm"
chmod 755 "$TMP/ctrl/postinst" "$TMP/ctrl/prerm"
# 版本号同步写进 control
sed -i "s|^Version: .*|Version: $VER|" "$TMP/ctrl/control"

( cd "$HERE/resources" && find . -type f -print ) | while read f; do
  mkdir -p "$TMP/data/usr/share/nwrt-theme/$(dirname "$f")"
  cp -f "$HERE/resources/$f" "$TMP/data/usr/share/nwrt-theme/$f"
done
chmod 755 "$TMP/data/usr/share/nwrt-theme/revert.sh"
printf '%s\n' "$VER" > "$TMP/data/usr/share/nwrt-theme/VERSION"
( cd "$TMP/data/usr/share/nwrt-theme" && find . -type f ! -name MANIFEST.sha256 | sed 's|^\./||' | sort | while read f; do
    printf '%s  %s\n' "$(sha256sum "$f" | cut -d' ' -f1)" "$f"
  done ) > "$TMP/data/usr/share/nwrt-theme/MANIFEST.sha256"

printf '2.0\n' > "$TMP/debian-binary"
( cd "$TMP/ctrl" && tar czf "$TMP/control.tar.gz" ./control ./postinst ./prerm )
( cd "$TMP/data" && tar czf "$TMP/data.tar.gz" ./usr )
rm -f "$OUT"
ar rcs "$OUT" "$TMP/debian-binary" "$TMP/control.tar.gz" "$TMP/data.tar.gz"

echo "[build] $OUT"
echo "[build] $(wc -c < "$OUT") B / $(( $(wc -c < "$OUT") / 1024 )) KiB"
echo "[build] sha256 $(sha256sum "$OUT" | cut -d' ' -f1)"
echo "[build] 资源 $(find "$HERE/resources" -type f | wc -l) 个 · 结构自检："
ar t "$OUT" | sed 's/^/  /'
tar tzf "$TMP/control.tar.gz" | sed 's/^/  ctrl: /'
echo "  data: $(tar tzf "$TMP/data.tar.gz" | wc -l) 项"
