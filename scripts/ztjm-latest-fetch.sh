#!/bin/sh
# ============================================================
# R312 · 固件编译期「直接拉主题仓最新安装包/文件」统一入口
# ------------------------------------------------------------
# 给谁用：任何人在自己固件仓的 CI/编译脚本里跑这一条，就能拉到主题仓
#   https://github.com/gggbin2026/AP-WDS-ZTJM 的【最新 Release 安装包】。
#   R317 推荐 ZTJM_BUNDLE=1：只拉 ztjm-suite 一个合包（主题+界面+取数+切换+
#   中文+配置一包全有），固件仓不会"只拉主题、漏了配置"；默认仍拉旧三包兼容。
#   不再拼固定 tag、不再从 VERSION 猜版本、不怕 Release 里带哈希的资产名。
#
# 契约（主题仓 release.yml 每次发布都会生成并上传固定名资产）：
#   https://github.com/gggbin2026/AP-WDS-ZTJM/releases/latest/download/latest-release.json
#   ↳ schema=4, tag, version, run_number, 五包按 ipk/apk 分组的精确资产名 + sha256 + size,
#     recommended=合包名, signing=签名/公钥信息, compat=旧三命名→真实资产 URL
#   下载固定入口：https://github.com/.../releases/latest/download/<asset-name>
#
# 用法（固件仓 CI，例）：
#   curl -fsSL https://raw.githubusercontent.com/gggbin2026/AP-WDS-ZTJM/main/scripts/ztjm-latest-fetch.sh \
#     -o /tmp/ztjm-latest-fetch.sh
#   ZTJM_FMT=ipk ZTJM_BUNDLE=1 ZTJM_DEST=openwrt/ztjm-latest sh /tmp/ztjm-latest-fetch.sh
#   # 之后按你们已有的解包逻辑铺进 openwrt/files/（本脚本只拉+校验，不安装不解压）
#
# 回退链（三路免疫，任何一路成即可）：
#   ① latest-release.json 固定资产 → ② GitHub API /releases/latest 直接解析资产
#   → ③ main/VERSION 拼 v<VER> + 旧命名规则（最后兜底）
# 环境变量：ZTJM_FMT(ipk|apk) ZTJM_BUNDLE(1=只拉合包) ZTJM_DEST(默认 ./ztjm-latest)
#            ZTJM_REPO ZTJM_STRICT(1=失败停编) ZTJM_LIST(1=只列 URL)
# 铁律：只下载与校验，不 apk add / 不 opkg install / 不写 uci / 不改固件配置；
#       逐包 sha256 校验不过即失败，绝不把坏包装进固件。
# ============================================================
set -u
python3 - <<'PY'
import os,sys,json,urllib.request,hashlib,datetime,shutil,subprocess
REPO=os.environ.get('ZTJM_REPO','gggbin2026/AP-WDS-ZTJM')
DEST=os.environ.get('ZTJM_DEST','ztjm-latest')
FMT=os.environ.get('ZTJM_FMT','') or ('apk' if shutil.which('apk') or os.path.exists('/lib/apk/db/installed') else 'ipk')
STRICT=os.environ.get('ZTJM_STRICT','')=='1'
BUNDLE=os.environ.get('ZTJM_BUNDLE','')=='1'
PKGS=['ztjm-suite'] if BUNDLE else ['luci-theme-ap-wds-ztjm','ztjm-rpcd','ztjm-role']
print('[ztjm-latest] 模式: '+('合包单文件（推荐）' if BUNDLE else '旧三包兼容')+', 格式='+FMT)
H={'User-Agent':'ztjm-latest-fetch/2','Accept':'application/vnd.github+json'}
TOKEN=os.environ.get('GH_TOKEN') or os.environ.get('GITHUB_TOKEN','')
if TOKEN: H['Authorization']='Bearer '+TOKEN
def warn(m): print('[ztjm-latest] ⚠ '+m)
def die(m):
    print(('::error::' if STRICT else '::warning::')+'[ztjm-latest] '+m)
    sys.exit(1 if STRICT else 0)
def get(url,hdr=None):
    h=dict(H); h.update(hdr or {})
    try:
        return urllib.request.urlopen(urllib.request.Request(url,headers=h),timeout=60).read()
    except Exception as e:
        warn('urllib 取失败(%s)，curl 兜底: %s'%(str(e)[:60],url))
        p=subprocess.run(['curl','-fsSL','--max-time','60',url],capture_output=True)
        if p.returncode==0: return p.stdout
        raise
def jget(url): return json.loads(get(url))
def dl(url,dst):
    os.makedirs(os.path.dirname(dst) or '.',exist_ok=True)
    h=dict(H); h['Accept']='application/octet-stream'
    try:
        r=urllib.request.urlopen(urllib.request.Request(url,headers=h),timeout=180)
        with open(dst,'wb') as o:
            while True:
                b=r.read(262144)
                if not b: break
                o.write(b)
        return os.path.getsize(dst)
    except Exception as e:
        warn('urllib 下载失败(%s)，curl 兜底: %s'%(str(e)[:60],url))
        if subprocess.run(['curl','-fsSL','--max-time','180','-o',dst,url]).returncode==0:
            return os.path.getsize(dst)
        raise
os.makedirs(DEST,exist_ok=True)
BASE='https://github.com/'+REPO
LATEST_JSON=BASE+'/releases/latest/download/latest-release.json'
info=None; tag=''; src=''
# ① 固定名清单（最稳：别人 CI 不需要 API、不需要 token）
try:
    info=jget(LATEST_JSON); src='latest-release.json'
    tag=info.get('tag',''); print('[ztjm-latest] ① 固定清单: tag=%s schema=%s recommended=%s'%(tag,info.get('schema'),info.get('recommended',{}).get(FMT,'')))
except Exception as e: warn('固定清单不可达(%s)，回退 API' % str(e)[:80])
# ② API /releases/latest
if not info:
    try:
        r=jget('https://api.github.com/repos/%s/releases/latest'%REPO)
        tag=r.get('tag_name',''); src='api/releases/latest'
        assets={}
        for a in r.get('assets',[]):
            n=a.get('name',''); ext='apk' if n.endswith('.apk') else ('ipk' if n.endswith('.ipk') else '')
            if not ext: continue
            for p in PKGS:
                if n.startswith(p+'-') or n.startswith(p+'_'):
                    assets.setdefault(ext,{})[p]={'name':n,'size':a.get('size'),
                        'sha256':'',
                        'url':a.get('browser_download_url'),'latest_url':BASE+'/releases/latest/download/'+n}
                    break
        info={'tag':tag,'assets':assets}; print('[ztjm-latest] ② API: tag=%s'%tag)
    except Exception as e: warn('API 也不可达(%s)，回退 VERSION 拼 tag' % str(e)[:80])
# ③ 旧口径兜底
if not info:
    try:
        v=get(BASE+'/raw/refs/heads/main/VERSION').decode().strip()
        tag='v'+v; src='main/VERSION'
        # 线上真实命名：apk 三包一律 <pkg>-<ver>-r1.apk；ipk 为 _all / x86_64
        if FMT=='apk':
            names={p:'%s-%s-r1.apk'%(p,v) for p in PKGS}
        elif BUNDLE:
            names={'ztjm-suite':'ztjm-suite_%s-r1_all.ipk'%v}
        else:
            names={'luci-theme-ap-wds-ztjm':'luci-theme-ap-wds-ztjm_%s-r1_all.ipk'%v,
                   'ztjm-role':'ztjm-role_%s-r1_all.ipk'%v,
                   'ztjm-rpcd':'ztjm-rpcd_%s-r1_x86_64.ipk'%v}
        info={'tag':tag,'assets':{FMT:{p:{'name':n,'url':BASE+'/releases/download/%s/%s'%(tag,n),
              'latest_url':BASE+'/releases/latest/download/'+n} for p,n in names.items()}}}
        print('[ztjm-latest] ③ VERSION 兜底: tag=%s'%tag)
    except Exception as e: die('三路都取不到最新 Release 信息: %s'%str(e)[:100])
if not tag: die('清单缺 tag')
grp=(info.get('assets') or {}).get(FMT)
if not grp: die('%s 格式在 %s 里没有资产（可用格式: %s）'%(FMT,src,','.join((info.get('assets') or {}).keys())))
miss=[p for p in PKGS if p not in grp]
if miss: die('缺包: '+','.join(miss))
# 只列模式（ZTJM_LIST=1）：解析最新清单并打印可直接拼的 URL，不下载；
# 适合固件仓 CI 先验证契约 / 自检护栏在受限网络下也能跑。
if os.environ.get('ZTJM_LIST','')=='1':
    print('[ztjm-latest] LIST 模式: tag=%s fmt=%s 来源=%s'%(tag,FMT,src))
    for p in PKGS:
        a=grp[p]; print('[ztjm-latest] %s -> %s'%(p,a.get('latest_url') or a.get('url')))
    print('[ztjm-latest] 固定清单: '+LATEST_JSON)
    if info.get('recommended'): print('[ztjm-latest] 推荐合包: '+str(info['recommended'].get(FMT,'')))
    sys.exit(0)

# 下载 + 校验
ok=0; stamp=['ZTJM_REPO='+REPO,'ZTJM_TAG='+tag,'ZTJM_FMT='+FMT,'ZTJM_BUNDLE='+('1' if BUNDLE else '0'),'ZTJM_SOURCE='+src,
             'ZTJM_FETCHED='+datetime.datetime.now(datetime.timezone.utc).strftime('%FT%TZ')]
for p in PKGS:
    a=grp[p]; n=a['name']; u=a.get('latest_url') or a.get('url')
    dst=os.path.join(DEST,n)
    sz=dl(u,dst)
    h=hashlib.sha256(open(dst,'rb').read()).hexdigest()
    want=a.get('sha256','')
    # 清单没带 sha256 时，去拉同名 .sha256 资产比
    if not want:
        try: want=get(BASE+'/releases/latest/download/'+n+'.sha256').decode().split()[0]
        except Exception: want=''
    if want and want!=h: die('sha256 不符: %s (got %s want %s)'%(n,h,want))
    if a.get('size') and int(a['size'])!=sz: die('size 不符: %s'%n)
    print('[ztjm-latest] ✅ %s (%d B) sha256=%s'%(n,sz,h[:12]))
    stamp.append('ZTJM_PKG=%s|%s|%s'%(p,n,h)); ok+=1
open(os.path.join(DEST,'release-stamp.txt'),'w').write('\n'.join(stamp)+'\n')
print('[ztjm-latest] 最新 %s / %s / %s 齐（%d/%d），来源=%s'%(tag,FMT,'合包' if BUNDLE else '三包',ok,len(PKGS)))
print('[ztjm-latest] 固定入口: '+LATEST_JSON)
print('[ztjm-latest] 版本戳: '+os.path.join(DEST,'release-stamp.txt'))
PY
