#!/bin/sh
# ============================================================
# R343 · 自仓构建物料缓存「拉取器」（CI 与固件仓通用）
# ------------------------------------------------------------
# 从自己仓库固定 Release tag `build-cache` 拉一个常用文件，按 MANIFEST.sha256
# 逐字节校验；任何不符即判红（非零退出），由调用方回退官方源，绝不静默用坏包。
# 典型：OpenWrt SDK tarball（官方 downloads.openwrt.org 常 403/0 字节/串版）。
#
# 用法：
#   sh scripts/fetch-build-asset.sh --name openwrt-sdk-24.10.8-....tar.zst --out sdk.bin \
#       [--repo gggbin2026/AP-WDS-ZTJM] [--tag build-cache] [--sha256 <hex>]
#   ZTJM_CACHE_BASE 可覆盖下载根（自建镜像 / 本地实桩），默认 github.com/<repo>/releases/download/<tag>
#   ZTJM_CACHE_TOKEN 可选的 token，仅用于 gh 下载（默认走匿名 HTTPS）
#
# 契约：先拉 MANIFEST.sha256 → 查本名条目 → 拉本体 → sha256 必须等于清单值；
#   --sha256 给了还必须与清单一致（双保险，防清单被改坏）。失败删除残件、exit 1。
# 铁律：只下载+校验，不解压、不安装、不写 uci、不碰 .config、不改仓库文件。
# ============================================================
set -u
python3 - "$@" <<'PY'
import os,sys,hashlib,urllib.request,urllib.error,shutil
NAME=''; OUT=''; REPO=os.environ.get('ZTJM_REPO','gggbin2026/AP-WDS-ZTJM')
TAG=os.environ.get('ZTJM_CACHE_TAG','build-cache'); WANT=''
a=sys.argv[1:]
i=0
while i<len(a):
    if a[i]=='--name' and i+1<len(a): NAME=a[i+1]; i+=2
    elif a[i]=='--out' and i+1<len(a): OUT=a[i+1]; i+=2
    elif a[i]=='--repo' and i+1<len(a): REPO=a[i+1]; i+=2
    elif a[i]=='--tag' and i+1<len(a): TAG=a[i+1]; i+=2
    elif a[i]=='--sha256' and i+1<len(a): WANT=a[i+1]; i+=2
    else: print('[build-cache] 忽略未知参数: '+a[i],file=sys.stderr); i+=1
if not NAME or not OUT:
    print('[build-cache] 用法: --name <文件名> --out <路径> [--repo] [--tag] [--sha256]'); sys.exit(2)
BASE=os.environ.get('ZTJM_CACHE_BASE') or ('https://github.com/%s/releases/download/%s'%(REPO,TAG))
BASE=BASE.rstrip('/')
H={'User-Agent':'ztjm-build-cache/1'}
TOK=os.environ.get('ZTJM_CACHE_TOKEN') or os.environ.get('GH_TOKEN') or os.environ.get('GITHUB_TOKEN','')
if TOK and 'github.com' in BASE: H['Authorization']='Bearer '+TOK
def die(m):
    print('::warning::[build-cache] '+m)
    try: os.remove(OUT)
    except OSError: pass
    sys.exit(1)
def get(url,timeout=120):
    try: return urllib.request.urlopen(urllib.request.Request(url,headers=H),timeout=timeout).read()
    except Exception as e: die('下载失败: %s (%s)'%(url,str(e)[:120]))
def sha(d): return hashlib.sha256(d).hexdigest()
print('[build-cache] 自仓缓存: tag=%s / name=%s / base=%s'%(TAG,NAME,BASE))
mf=get(BASE+'/MANIFEST.sha256',timeout=60)
entries={}
for l in mf.decode('utf-8',errors='replace').splitlines():
    p=l.split()
    if len(p)>=2 and len(p[0])==64: entries[p[-1].lstrip('*')]=p[0]
if NAME not in entries: die('MANIFEST.sha256 无 %s 条目（缓存未收录该文件）'%NAME)
exp=entries[NAME]
if WANT and WANT!=exp: die('--sha256=%s 与缓存清单 %s 不符'%(WANT[:12],exp[:12]))
d=get(BASE+'/'+NAME)
got=sha(d)
if got!=exp: die('sha256 不符: 实得 %s / 清单 %s（拒绝使用损坏缓存）'%(got[:12],exp[:12]))
if len(d)<1024: die('缓存文件仅 %d 字节，疑似错误页'%len(d))
os.makedirs(os.path.dirname(os.path.abspath(OUT)) or '.',exist_ok=True)
open(OUT,'wb').write(d)
print('[build-cache] ✅ 命中自仓缓存: %s (%d B) sha256=%s 来源=%s'%(NAME,len(d),got[:12],BASE))
PY
