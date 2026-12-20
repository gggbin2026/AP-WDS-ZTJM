#!/bin/sh
# ============================================================
# ZTJM 主题仓 · 冗余日志/历轮产物清理器（R312）
# ------------------------------------------------------------
# 为什么需要：每轮交付都会往仓库里堆 修改日志/核验报告/清单/diff/补丁包/
# 效果图/健康报告/仓副本，时间一长"日志文件太多"。本脚本按【类别+白名单+
# 轮次保留+引用保护】自动收敛，只删历轮冗余，绝不动在用的源码与现行文档。
#
# 用法：
#   sh scripts/cleanup-logs.sh                 # 默认试运行，只列不删（安全）
#   sh scripts/cleanup-logs.sh --apply         # 真正删除
#   sh scripts/cleanup-logs.sh --keep 3        # 按 R<轮次> 保留最近 3 轮（默认 2）
#   sh scripts/cleanup-logs.sh --root /path    # 指定仓库根（默认脚本上一级）
#   sh scripts/cleanup-logs.sh --report FILE   # 额外把报告写到文件
#   sh scripts/cleanup-logs.sh --yes           # --apply 时不再逐类提示（CI 用）
#
# 铁律：
#  ① 默认 dry-run，没有 --apply 一个字节都不删；
#  ② 白名单路径/现行十一份文档+docs 效果图/三包源码/两内核资源快照/CI/scripts 在用脚本，永不删；
#  ③ 删除前做【引用保护】：仓库内任一其它文件文本提到该文件名 → 跳过；
#  ④ --keep N 保留最近 N 轮（按文件名内 R<数字> 或 -R<数字> 提取轮次）；
#  ⑤ --apply 后清理由此变空的目录（保护目录除外），重复执行幂等（0 可删）；
#  ⑥ 报告含 类别/相对路径/字节数/动作，--report 可落盘备查。
# ============================================================
set -u
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
APPLY=0; KEEP=2; YES=0; REPORT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --apply) APPLY=1; shift ;;
    --keep) KEEP="${2:-2}"; shift 2 ;;
    --root) ROOT="${2:-$ROOT}"; shift 2 ;;
    --report) REPORT="${2:-}"; shift 2 ;;
    --yes) YES=1; shift ;;
    -h|--help) sed -n '3,30p' "$0"; exit 0 ;;
    *) echo "未知参数: $1" >&2; exit 2 ;;
  esac
done
case "$KEEP" in ''|*[!0-9]*) KEEP=2 ;; esac
cd "$ROOT" || { echo "仓库根不存在: $ROOT" >&2; exit 1; }
[ -f VERSION ] || { echo "不是 ZTJM 仓库根（缺 VERSION）: $ROOT" >&2; exit 1; }

OUT="/tmp/ztjm-cleanup.$$"; : > "$OUT"
say(){ echo "$*"; echo "$*" >> "$OUT"; }
report(){ printf '%-10s %10s  %-70s %s\n' "$1" "$2" "$3" "$4" | tee -a "$OUT"; }

# ---- 白名单：路径前缀 + 精确文件名，命中即保护 ----
protected(){
  p="$1"
  case "$p" in
    .git/*|.github/*|package/*|resources-5.4/*|resources-6.18/*|scripts/*|docs/*) return 0 ;;
  esac
  case "$p" in
    VERSION|Makefile|README.md|界面更新记录.md|清空重建说明.md|SHA256SUMS.txt|全包内容清单.txt|修改日志.md|核验报告.md|\
    配置清单.md|修改原则.md|交付标准说明.md|上游主题版本适配核验-R311.md) return 0 ;;
  esac
  return 1
}
# 保护目录（清空目录时不删）
protected_dir(){
  case "$1" in .|.git|.github|package|resources-5.4|resources-6.18|scripts|docs|docs/screenshots) return 0 ;; esac
  return 1
}

# ---- 轮次：从路径里提取最大 R<数字>（-R198 / R311- / R2xx 之类） ----
round_of(){
  # 只认形如 -R198 / R311- / 中文后的 R305 这类轮次标记；RAX3000Q、MR3000DCI 里的型号数字不算轮次
  echo "$1" | grep -oE '(^|[^A-Za-z0-9])R[0-9]{2,4}([^A-Za-z0-9]|$)' | grep -oE 'R[0-9]+' | sed 's/R//' | sort -n | tail -1
}
MAXR=0
for f in $(find . -type f ! -path './.git/*' | sed 's|^\./||'); do
  r="$(round_of "$f")"; [ -n "$r" ] && [ "$r" -gt "$MAXR" ] && MAXR=$r
done
[ "$MAXR" -eq 0 ] && MAXR=311
KEEPFROM=$((MAXR - KEEP + 1))
[ "$KEEPFROM" -lt 1 ] && KEEPFROM=1

# ---- 引用保护：仓库内其它文件里出现该文件名则跳过 ----
referenced(){
  b="$(basename "$1")"
  [ -z "$b" ] && return 0
  grep -rlF -- "$b" . --exclude="$b" --exclude-dir=.git 2>/dev/null | grep -qv '^$' && return 0
  return 1
}

# ---- 类别判定：输出 类别 或 空（不清理） ----
classify(){
  p="$1"; b="$(basename "$p")"
  # D 日志/临时/编辑器残留（任何位置，含 scripts/）
  case "$b" in
    *.log|*.tmp|*.bak|*.swp|*~|.DS_Store|Thumbs.db|*.orig|*.rej|*.pyc) echo "D日志临时"; return ;;
  esac
  case "$p" in
    # A 历轮补丁/差异/报告
    *.diff|*/changes/*|*/改动与新增清单.md|*/修复说明-R*.md|*版本矩阵健康报告*.json|\
    */R[0-9]*.diff|*/patch/*) echo "A历轮差异"; return ;;
    # B 历轮打包/效果图/仓副本/诊断脚本
    R[0-9]*-*.zip|效果图R*.png|效果图R*.jpg|效果*R[0-9]*.png|R[0-9]*-*.png|\
    pack[0-9]*/*|check[0-9]*.py|shot[0-9]*.py|stub[0-9]*_test.py|upstream[0-9]*/*) echo "B历轮产物"; return ;;
  esac
  # C 根级历轮单轮文档（带 R<数字> 的 md/txt，非白名单）
  case "$p" in
    R[0-9]*.md|R[0-9]*.txt|*-R[0-9]*.md|*-R[0-9]*.txt) echo "C历轮文档"; return ;;
  esac
  # E 根级 r<数字>/ 旧轮次完整仓副本目录里的文件
  case "$p" in r[0-9]*/[0-9]*|r[0-9]*/) echo "E旧仓副本"; return ;;
  esac
  echo ""
}

say "# ZTJM 仓库冗余日志清理报告"
say "# 仓库根: $ROOT"
say "# 模式: $([ "$APPLY" = 1 ] && echo APPLY || echo DRY-RUN)  保留最近 $KEEP 轮 (R$KEEPFROM ~ R$MAXR)"
say "# 时间: $(date '+%F %T %z' 2>/dev/null)"

TOTAL=0; DEL=0; SKIP_W=0; SKIP_R=0; SKIP_K=0; SKIP_REF=0; BYTES=0
# 用临时清单避免在删文件的同时改动 find 遍历
LIST="/tmp/ztjm-cleanup-list.$$"
find . -type f ! -path './.git/*' | sed 's|^\./||' | LC_ALL=C sort > "$LIST"
while IFS= read -r p; do
  [ -z "$p" ] && continue
  c="$(classify "$p")"; [ -z "$c" ] && continue
  TOTAL=$((TOTAL+1))
  sz=$(wc -c < "$p" 2>/dev/null | tr -d ' '); [ -n "$sz" ] || sz=0
  if protected "$p"; then SKIP_W=$((SKIP_W+1)); report "$c" "$sz" "$p" "跳过(白名单保护)"; continue; fi
  r="$(round_of "$p")"
  if [ -n "$r" ] && [ "$r" -ge "$KEEPFROM" ]; then SKIP_K=$((SKIP_K+1)); report "$c" "$sz" "$p" "跳过(保留轮次 R$r)"; continue; fi
  if referenced "$p"; then SKIP_REF=$((SKIP_REF+1)); report "$c" "$sz" "$p" "跳过(仍被仓库内文件引用)"; continue; fi
  if [ "$APPLY" = 1 ]; then
    if rm -f -- "$p" 2>/dev/null; then DEL=$((DEL+1)); BYTES=$((BYTES+sz)); report "$c" "$sz" "$p" "已删除";
    else SKIP_R=$((SKIP_R+1)); report "$c" "$sz" "$p" "失败(只读/占用)"; fi
  else
    report "$c" "$sz" "$p" "将删除"; DEL=$((DEL+1)); BYTES=$((BYTES+sz))
  fi
done < "$LIST"
rm -f "$LIST"

# ---- 清理变空的目录（排除保护目录），从深到浅 ----
EMPTY=0
if [ "$APPLY" = 1 ]; then
  find . -depth -type d ! -path './.git*' | while IFS= read -r d; do
    p="${d#./}"; protected_dir "$p" && continue
    [ -z "$(ls -A "$d" 2>/dev/null)" ] && { rmdir "$d" 2>/dev/null && echo "空目录已移除: $p" | tee -a "$OUT"; }
  done
  EMPTY=$(grep -c '^空目录已移除' "$OUT" 2>/dev/null); [ -n "$EMPTY" ] || EMPTY=0
fi

say "# 汇总: 命中 $TOTAL 项 | $([ "$APPLY" = 1 ] && echo 已删除 || echo 将删除) $DEL 项 / $((BYTES/1024)) KB"
say "# 跳过: 白名单 $SKIP_W | 保留轮次 $SKIP_K | 被引用 $SKIP_REF | 失败 $SKIP_R | 空目录 $EMPTY"
say "# 重复执行应收敛为 0 可删（幂等）"

if [ -n "$REPORT" ]; then cp -f "$OUT" "$REPORT" 2>/dev/null || { echo "报告写入失败: $REPORT" >&2; rm -f "$OUT"; exit 1; }; fi
rm -f "$OUT"
exit 0
