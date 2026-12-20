#!/bin/sh
# ============================================================
# R330 · 交付包统一命名工具（以后出补丁 / 全包一律走这里）
# ------------------------------------------------------------
# 格式：ZTZM-<类型>-<简述>-<N>文件-<X.XMB>-<8位sha256>.zip
#   · 前缀固定 ZTZM-（按用户指定字面，与仓库名 ZTJM 差一个字母，不擅自改）
#   · 大小一律用 MB 标识（<0.1MB 用两位小数），不再出现 KB
#   · 文件数 = zip 内条目数；sha = 包内容 sha256 前 8 位
#   · 类型：清空重建全包 / 补丁包 / 两固件仓接线补丁 / 效果图 / 交付汇总
# 用法：
#   sh scripts/package-name.sh --file <zip> --kind 清空重建全包 --note 三仓交叉核验版
#   sh scripts/package-name.sh --file <zip> --kind 补丁包 --note 命名约定 --apply
# 默认 dry-run 只打印目标名；--apply 才真正改名。幂等：已是规范名则原样返回。
# ============================================================
set -u
FILE=""; KIND=""; NOTE=""; APPLY=0
while [ $# -gt 0 ]; do
	case "$1" in
		--file) FILE="${2:-}"; shift 2 ;;
		--kind) KIND="${2:-}"; shift 2 ;;
		--note) NOTE="${2:-}"; shift 2 ;;
		--apply) APPLY=1; shift 1 ;;
		*) echo "[package-name] 忽略未知参数: $1" >&2; shift 1 ;;
	esac
done
[ -n "$FILE" ] && [ -f "$FILE" ] || { echo "[package-name] 缺少 --file 或文件不存在" >&2; exit 1; }
case "$FILE" in *.zip) : ;; *) echo "[package-name] 只处理 .zip" >&2; exit 1 ;; esac
[ -n "$KIND" ] || KIND=补丁包
[ -n "$NOTE" ] || NOTE=交付

NAME=$(python3 - "$FILE" "$KIND" "$NOTE" <<'PY'
import sys,os,zipfile,hashlib,re
p,kind,note=sys.argv[1],sys.argv[2],sys.argv[3]
def clean(s):
    s=re.sub(r'[^0-9A-Za-z\u4e00-\u9fff._-]+','-',s)
    return s.strip('-_')[:48] or '交付'
sz=os.path.getsize(p); mb=sz/1048576.0
vs=('%.2fMB'%mb) if mb<0.1 else ('%.1fMB'%mb)
n=len(zipfile.ZipFile(p).namelist())
hs=hashlib.sha256(open(p,'rb').read()).hexdigest()[:8]
print('ZTZM-%s-%s-%d文件-%s-%s.zip'%(clean(kind),clean(note),n,vs,hs))
PY
) || exit 1
DIR=$(dirname "$FILE"); BASE=$(basename "$FILE")
if [ "$BASE" = "$NAME" ]; then
	echo "$NAME"; exit 0
fi
if [ "$APPLY" = 1 ]; then
	[ -e "$DIR/$NAME" ] && { echo "[package-name] 目标名已存在，拒绝覆盖: $NAME" >&2; exit 1; }
	mv "$FILE" "$DIR/$NAME" || exit 1
fi
echo "$NAME"
