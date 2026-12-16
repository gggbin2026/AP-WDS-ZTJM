#!/bin/sh
# 重新打包全部 ipk：在仓库根执行  sh build.sh
set -e
for p in ztjm-theme-base ztjm-theme-ap ztjm-theme-wds ztjm-theme-luci; do
  d=pkg/$p; cd "$d"
  rm -f control.tar.gz data.tar.gz debian-binary ../../${p}_1.0.0-r215_all.ipk
  tar -czf control.tar.gz -C CONTROL .
  [ -d data ] && tar -czf data.tar.gz -C data . || tar -czf data.tar.gz -T /dev/null
  echo 2.0 > debian-binary
  ar rc ../../${p}_1.0.0-r215_all.ipk debian-binary control.tar.gz data.tar.gz
  cd -
done
sh check-r215.sh
echo "构建完成："; ls -la *.ipk
