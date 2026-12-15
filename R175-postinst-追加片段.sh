#!/bin/sh
# R175-UI-FULL 安装片段  幂等  guard=R175-UI-FULL
GUARD='R175-UI-FULL'
CSSD=/www/luci-static/ubnt
MARK="/* $GUARD */"
if grep -q "$GUARD" "$CSSD/cascade.css" 2>/dev/null; then
  echo "[R175] 已安装，跳过"; exit 0
fi
mkdir -p "$CSSD"
cp "$(dirname "$0")/r175-ui.css" "$CSSD/r175-ui.css" || exit 1
cp "$(dirname "$0")/R175-ui.js"  "$CSSD/R175-ui.js"  || exit 1
{
  echo ""
  echo "$MARK"
  echo "/* 来源：R175 全量包  回滚：删除 R175-UI-FULL ~ R175-UI-FULL-END 段 */"
  cat "$(dirname "$0")/r175-ui.css"
  echo "/* $GUARD-END */"
} >> "$CSSD/cascade.css"
# 给 WDS / AP 页挂脚本（若页面有挂载点）
for f in /www/index-wds.html /www/index-ap.html; do
  [ -f "$f" ] || continue
  grep -q 'R175-ui.js' "$f" || sed -i 's#</body>#<script src="/luci-static/ubnt/R175-ui.js"></script></body>#' "$f"
done
echo "[R175] 安装完成  guard=$GUARD"
grep -c "$GUARD" "$CSSD/cascade.css"
