#!/bin/sh
# R280 · 清理主题仓无用文件（只删过程稿/重复目录，绝不碰编译链）
# 用法：在本地仓库根目录执行
#   sh 清理仓库-一键.sh            # 预览将删什么，不动文件
#   sh 清理仓库-一键.sh --apply    # 真删（git 可随时恢复）
# 说明：删完直接 push；或改用同包「清空重建」方式整份上传。

set -e
ROOT="${1:-.}"
[ "$1" = "--apply" ] && ROOT="." && APPLY=1
[ "${ROOT}" = "--apply" ] && ROOT="." && APPLY=1
[ -f "$ROOT/.github/workflows/release.yml" ] || { echo ":: 找不到 release.yml，请到仓库根目录跑"; exit 1; }
cd "$ROOT"

DEL_DIRS="FINAL pkg ztjm-full-R258"
DEL_FILES="wds.htm keep拉取.log workflow补丁-必须改.patch 接线片段-复制进三个页面.html
一键修复.sh 修复中文jobID.patch R275-装完看这里.md 日志核验-R263.md 更新说明-R261.md
清空与合并指引.md 编译说明-为什么这里编不出ipk-apk.md 说明-R264.md 说明.md SHA256SUMS-files.txt
ztjm-full-R258.tar.gz"

echo "=== 将删除的目录 ==="; for d in $DEL_DIRS; do [ -e "$d" ] && echo "  $d/"; done
echo "=== 将删除的文件 ==="; for f in $DEL_FILES; do [ -e "$f" ] && echo "  $f"; done
echo "=== 保留（编译链，一个不动） ==="
echo "  .github/workflows/release.yml  package/(3包)  resources-5.4/  resources-6.18/"
echo "  scripts/  docs/  Makefile  README.md  VERSION  配置清单.md  修改日志.md  修改原则.md"

[ -z "$APPLY" ] && { echo; echo "[预览模式] 加 --apply 才真删"; exit 0; }

for d in $DEL_DIRS; do rm -rf "$d"; done
for f in $DEL_FILES; do rm -f "$f"; done
echo; echo "[已清理] 剩余文件数：$(find . -type f -not -path './.git/*' | wc -l)"
echo "下一步：git add -A && git commit -m 'R280 清理过程稿' && git push"
