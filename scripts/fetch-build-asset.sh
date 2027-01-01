#!/bin/sh
# ============================================================
# R343 · 自仓构建物料缓存「拉取器」（CI 与固件仓通用）
# R345 · 缓存宿主改为用户实际上传的 Release：v1.0.33（并保留 build-cache 兼容）；
#        无 MANIFEST.sha256 时可用同名 <name>.sha256 伴随资产 / --sha256 /
#        ZTJM_CACHE_SHA256 / SHA256SUMS.txt 作为校验真值，绝不"没有校验就静默用"。
# R418 · 新增第 ⑤ 真值来源：GitHub Release 资产页自带 sha256 digest。
#        用户已把 25.12.6/24.10.8 两份 SDK 传进 v1.0.33，但没有补 MANIFEST/.sha256/
#        SHA256SUMS 条目 → 旧逻辑判「无真值」照样回退官方（#61 被拖到 1h 上限取消）。
#        现从 expanded_assets 页面解析 GitHub 对资产内容的 sha256，等价于逐字节校验真值；
#        只传资产即命中缓存，红线「绝不无校验使用」不破。
# ------------------------------------------------------------
# 从自己仓库的 Release 资产拉一个常用文件（典型：OpenWrt SDK tarball，
# 官方 downloads.openwrt.org 常 403/0 字节/串版），逐字节校验；
# 任何不符即判红（非零退出），由调用方回退官方源，绝不静默用坏包。
#
# 用法：
#   sh scripts/fetch-build-asset.sh --name openwrt-sdk-24.10.8-....tar.zst --out sdk.bin \
#       [--repo gggbin2026/AP-WDS-ZTJM] [--tag v1.0.33] [--sha256 <hex>]
#   ZTJM_CACHE_TAGS  空格分隔的候选 tag（默认 "v1.0.33 build-cache"，按序尝试）
#   ZTJM_CACHE_TAG   单 tag 覆盖；--tag 优先级最高
#   ZTJM_CACHE_BASE  覆盖单个下载根（自建镜像 / 本地实桩），给定时忽略多 tag
#   ZTJM_CACHE_BASES 空格分隔的多个下载根（按序尝试，优先级最高）
#   ZTJM_CACHE_SHA256 / --sha256  调用方已掌握的期望 sha256（清单缺失时的真值来源）
#   ZTJM_CACHE_TOKEN 可选 token，仅用于 gh 下载（默认走匿名 HTTPS）
#   ZTJM_CACHE_DIGEST_BASE 覆盖 expanded_assets 根（自建镜像 / 本地实桩）
#
# 校验真值优先级（每个候选 tag 内）：
#   MANIFEST.sha256 → <name>.sha256 → --sha256/ZTJM_CACHE_SHA256 → SHA256SUMS.txt → Release 资产 digest
#   五者皆无 → 该候选不采用（继续下一候选）；全部候选皆无 → 判红并提示补齐办法。
#   --sha256 给了还必须与清单一致（双保险，防清单被改坏）。
# 铁律：只下载+校验，不解压、不安装、不写 uci、不碰 .config、不改仓库文件；
#       失败删除残件、exit 1，由调用方回退官方。
# ============================================================
set -u
python3 - "$@" <<'PY'
import os,sys,hashlib,urllib.request,re
NAME=''; OUT=''; REPO=os.environ.get('ZTJM_REPO','gggbin2026/AP-WDS-ZTJM')
TAG=''; WANT=os.environ.get('ZTJM_CACHE_SHA256','')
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
TAGS=(TAG or os.environ.get('ZTJM_CACHE_TAGS') or os.environ.get('ZTJM_CACHE_TAG')
      or 'v1.0.33 build-cache').split()
BASE_OVER=os.environ.get('ZTJM_CACHE_BASE','').rstrip('/')
H={'User-Agent':'ztjm-build-cache/2'}
TOK=os.environ.get('ZTJM_CACHE_TOKEN') or os.environ.get('GH_TOKEN') or os.environ.get('GITHUB_TOKEN','')
def hdr(base):
    h=dict(H)
    if TOK and 'github.com' in base: h['Authorization']='Bearer '+TOK
    return h
def die(m):
    print('::warning::[build-cache] '+m)
    try: os.remove(OUT)
    except OSError: pass
    sys.exit(1)
def try_get(url,timeout=60):
    try: return urllib.request.urlopen(urllib.request.Request(url,headers=hdr(url)),timeout=timeout).read()
    except Exception: return None
def sha(d): return hashlib.sha256(d).hexdigest()
def parse_manifest(b):
    e={}
    for l in b.decode('utf-8',errors='replace').splitlines():
        p=l.split()
        if len(p)>=2 and len(p[0])==64: e[p[-1].lstrip('*')]=p[0]
    return e

BASES=os.environ.get('ZTJM_CACHE_BASES','').split()
bases=BASES or ([BASE_OVER] if BASE_OVER else ['https://github.com/%s/releases/download/%s'%(REPO,t) for t in TAGS])
print('[build-cache] 自仓缓存候选: %s / name=%s'%(', '.join(TAGS) if not (BASES or BASE_OVER) else ' '.join(bases), NAME))
tried=[]
for BASE in bases:
    tag=BASE.rsplit('/',1)[-1]
    # ① 清单条目
    mf=try_get(BASE+'/MANIFEST.sha256')
    exp=(parse_manifest(mf).get(NAME) if mf else None)
    src='MANIFEST.sha256'
    # ② 同名伴随 .sha256 资产
    if not exp:
        b=try_get(BASE+'/'+NAME+'.sha256')
        if b:
            p=b.decode('utf-8',errors='replace').split()
            if p and len(p[0])==64: exp=p[0]; src=NAME+'.sha256'
    # ③ 调用方给定的期望值
    if not exp and WANT and len(WANT)==64:
        exp=WANT; src='--sha256/ZTJM_CACHE_SHA256'
    # ④ R399：Release 常见的 SHA256SUMS.txt 合并清单（sha256sum 输出格式）也是真值。
    #    v1.0.33 缓存宿主已带该清单但无 MANIFEST/同名 .sha256，旧逻辑判"无真值"直接回退
    #    官方源（403/串版风险），把 SDK 来源问题一路拖到编译步。仅当清单含 NAME 条目才采用。
    if not exp:
        b=try_get(BASE+'/SHA256SUMS.txt')
        if b:
            e=parse_manifest(b).get(NAME)
            if e: exp=e; src='SHA256SUMS.txt'
    # ⑤ R418：GitHub Release 资产页 digest（形如 clipboard-copy id="clipboard-button-sha256:<hex>"）。
    #    用户只传 SDK tarball、未补任何清单时，GitHub 已在 expanded_assets 页面展示资产内容的
    #    sha256，直接当校验真值；仍逐字节校验下载内容，绝不"没有校验就静默用"。
    #    ZTJM_CACHE_DIGEST_BASE 仅用于自建镜像 / 本地实桩，生产默认官方 GitHub 页面。
    DGB=os.environ.get('ZTJM_CACHE_DIGEST_BASE','')
    if not exp and (DGB or BASE.startswith('https://github.com/')):
        root=(DGB or 'https://github.com/%s/releases/expanded_assets'%REPO).rstrip('/')
        pg=try_get(root+'/'+tag,timeout=30)
        if pg:
            txt=pg.decode('utf-8',errors='replace')
            pos=0
            while True:
                j=txt.find(NAME,pos)
                if j<0: break
                mm=re.search(r'sha256:([0-9a-f]{64})',txt[j:j+4000])
                if mm: exp=mm.group(1); src='Release 资产 digest'; break
                pos=j+1
    if not exp:
        tried.append('%s: 无 MANIFEST.sha256 条目 / %s.sha256 / SHA256SUMS.txt / ZTJM_CACHE_SHA256 / Release 资产 digest，跳过'%(tag,NAME))
        continue
    if WANT and WANT!=exp:
        die('tag=%s --sha256=%s 与缓存真值 %s 不符（拒绝信任说谎的清单）'%(tag,WANT[:12],exp[:12]))
    d=try_get(BASE+'/'+NAME,timeout=300)
    if d is None:
        tried.append('%s: %s 下载失败/不存在，继续下一候选'%(tag,NAME)); continue
    got=sha(d)
    if got!=exp:
        die('tag=%s sha256 不符: 实得 %s / %s %s（拒绝使用损坏缓存）'%(tag,got[:12],src,exp[:12]))
    if len(d)<1024: die('tag=%s 缓存文件仅 %d 字节，疑似错误页'%(tag,len(d)))
    os.makedirs(os.path.dirname(os.path.abspath(OUT)) or '.',exist_ok=True)
    open(OUT,'wb').write(d)
    print('[build-cache] ✅ 命中自仓缓存: tag=%s / %s (%d B) sha256=%s 校验真值=%s 来源=%s'%(
        tag,NAME,len(d),got[:12],src,BASE))
    raise SystemExit(0)
for t in tried: print('[build-cache] ⚠ '+t)
die('全部候选均无可用缓存/校验真值；回退官方源。'
    ' 补齐办法：把同名 SDK 资产传进 v1.0.33（资产页自带 sha256 digest 作真值），'
    '或上传 MANIFEST.sha256 / <name>.sha256 / SHA256SUMS.txt，或设 ZTJM_CACHE_SHA256=<期望sha256>；'
    '绝不无校验使用。')
PY
