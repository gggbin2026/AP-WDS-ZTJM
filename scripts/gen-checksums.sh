#!/bin/sh
# 重生成 全包内容清单.txt 与 SHA256SUMS.txt（R291：只排除真 .git，不误排 .github）
# 用法：sh scripts/gen-checksums.sh   然后 sha256sum -c SHA256SUMS.txt
set -u
cd "$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)" || exit 1
# R431：每次出包/重算清单前刷新「最近两次更新」快报与完整历轮（随累计包交付）
python3 scripts/gen-update-digest.py >/dev/null
TMP=$(mktemp 2>/dev/null || echo /tmp/ztjm-files.$$)
find . -type f ! -path './.git/*' ! -name 'SHA256SUMS.txt' ! -name '全包内容清单.txt' \
  | sed 's|^\./||' | LC_ALL=C sort > "$TMP"
{
  echo '# ZTJM 主题仓 · 全包内容清单（逐文件字节数 + SHA256）'
  echo '# 口径：含 .github/workflows/release.yml 与全部包源码/资源/文档；不含本清单与 SHA256SUMS.txt'
  echo "文件数: $(wc -l < "$TMP" | tr -d ' ')"
  tot=0
  while IFS= read -r f; do
    sz=$(wc -c < "$f" | tr -d ' '); h=$(sha256sum "$f" | awk '{print $1}')
    printf '%8d  %s  %s\n' "$sz" "$h" "$f"
    tot=$((tot + sz))
  done < "$TMP"
  echo "原始总字节: $tot"
} > 全包内容清单.txt
{
  echo '# SHA256SUMS.txt — sha256sum -c SHA256SUMS.txt 应全过'
  while IFS= read -r f; do sha256sum "$f"; done < "$TMP"
  sha256sum 全包内容清单.txt
} > SHA256SUMS.txt
rm -f "$TMP"
echo "生成完成：$(grep -c . SHA256SUMS.txt) 行"
