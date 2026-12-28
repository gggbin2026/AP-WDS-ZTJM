#!/bin/sh
# ============================================================
# R312 · 固件编译期「直接拉主题仓最新安装包/文件」统一入口
# ------------------------------------------------------------
# 给谁用：任何人在自己固件仓的 CI/编译脚本里跑这一条，就能拉到主题仓
#   https://github.com/gggbin2026/AP-WDS-ZTJM 的【最新 Release 安装包】。
#   R405 起【按模式拉一个包】：每内核三个模式包 ztjm-theme-ap / ztjm-theme-wds-master /
#   ztjm-theme-wds-client，用 ZTJM_MODE=ap|wds-master|wds-client 指定本次固件模式（默认 ap）；
#   只拉该模式对应资产。主题包只含界面+系统后台+只读取数+中文词表，不打包配置、不做模式切换；
#   配置与 uhttpd.main.index_page=ztjm.html 由固件仓出厂固化。
#   不再拼固定 tag、不再从 VERSION 猜版本、不怕 Release 里带哈希的资产名。
#
# 契约（主题仓 release.yml 每次发布都会生成并上传固定名资产）：
#   https://github.com/gggbin2026/AP-WDS-ZTJM/releases/latest/download/latest-release.json
#   ↳ tag, version, run_number, mode_packages 三个包名, assets 按 ipk/apk 分组的精确资产名
#     + sha256 + size, single_package=false, recommended 按模式给资产名, compat.MODE 按模式 URL
#   下载固定入口：https://github.com/.../releases/latest/download/<asset-name>
#
# 用法（固件仓 CI，例）：
#   curl -fsSL https://raw.githubusercontent.com/gggbin2026/AP-WDS-ZTJM/main/scripts/ztjm-latest-fetch.sh \
#     -o /tmp/ztjm-latest-fetch.sh
#   ZTJM_FMT=ipk ZTJM_MODE=ap ZTJM_DEST=openwrt/ztjm-latest sh /tmp/ztjm-latest-fetch.sh
#   # 之后按你们已有的解包逻辑铺进 openwrt/files/（本脚本只拉+校验，不安装不解压）
#
# 回退链（三路免疫，任何一路成即可）：
#   ① latest-release.json 固定资产 → ② GitHub API /releases/latest 直接解析资产
#   → ③ main/VERSION 拼 v<VER> + 旧命名规则（最后兜底）
# 环境变量：ZTJM_FMT(ipk|apk) ZTJM_MODE(ap|wds-master|wds-client) ZTJM_DEST(默认 ./ztjm-latest)
#            ZTJM_REPO ZTJM_STRICT(1=失败停编) ZTJM_LIST(1=只列 URL) ZTJM_BUNDLE(历史兼容项，忽略)
#            ZTJM_REPO ZTJM_STRICT(1=失败停编) ZTJM_LIST(1=只列 URL)
# 铁律：只下载与校验，不 apk add / 不 opkg install / 不写 uci / 不改固件配置；
#       逐包 sha256 校验不过即失败，绝不把坏包装进固件。
# ============================================================
set -u
python3 - <<'PY'
import os,sys,json,urllib.request,hashlib,datetime,shutil,subprocess,io,tarfile,gzip
REPO=os.environ.get('ZTJM_REPO','gggbin2026/AP-WDS-ZTJM')
DEST=os.environ.get('ZTJM_DEST','ztjm-latest')
KERNEL=os.environ.get('ZTJM_KERNEL','')
# R336：内核↔格式唯一判定表（5.4/24.10/QSDK=opkg=ipk；6.18/25.12/NSS=apk）。
# ZTJM_FMT 显式指定优先；未指定但有 ZTJM_KERNEL 时按表选，绝不靠"runner 上有没有 apk 命令"猜，
# 否则 5.4 固件仓在装了 apk 的 runner 上会把 apk 当 ipk 拉 → "格式不符合它这个内核"。
# R351：KMAP 扩到 21.02~24.10 老线内核（4.14/4.19/5.4/5.10/5.15/6.1/6.6 → ipk），
# 25.12+ 新线（6.12/6.18/6.x → apk）。仍以 ZTJM_FMT 显式指定优先，不靠 runner 猜。
KMAP={'5.4':'ipk','5.4.164':'ipk','6.18':'apk','6.18.64':'apk',
      '4.14':'ipk','4.19':'ipk','5.10':'ipk','5.15':'ipk','6.1':'ipk','6.6':'ipk',
      '6.12':'apk','6.19':'apk','21.02':'ipk','22.03':'ipk','23.05':'ipk','24.10':'ipk',
      '25.12':'apk','snapshot':'apk'}
FMT=os.environ.get('ZTJM_FMT','') or KMAP.get(KERNEL,'') or ('apk' if shutil.which('apk') or os.path.exists('/lib/apk/db/installed') else 'ipk')
if KERNEL and KERNEL in KMAP and FMT!=KMAP[KERNEL]:
    print('::error::[ztjm-latest] 内核 %s 期望 %s，却被要求拉 %s（格式与内核不符）'%(KERNEL,KMAP[KERNEL],FMT)); sys.exit(1)
print('[ztjm-latest] 内核/版本=%s 期望格式=%s（21.02~24.10→ipk / 25.12+→apk）'%(KERNEL or '未指定',FMT))
STRICT=os.environ.get('ZTJM_STRICT','')=='1'
BUNDLE=os.environ.get('ZTJM_BUNDLE','')=='1'   # 历史兼容项，R405 起忽略
MODE=os.environ.get('ZTJM_MODE','ap')
MODES=['ap','wds-master','wds-client']
if MODE not in MODES:
    print('::error::[ztjm-latest] ZTJM_MODE 必须是 ap / wds-master / wds-client，实得 '+MODE); sys.exit(1)
PKG='ztjm-theme-'+MODE
PKGS=[PKG]
print('[ztjm-latest] 模式: %s → %s（R405 每内核三模式包，只拉本模式一个）, 格式=%s'%(MODE,PKG,FMT))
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
    tag=info.get('tag',''); print('[ztjm-latest] ① 固定清单: tag=%s schema=%s modes=%s'%(tag,info.get('schema'),info.get('mode_packages',[])))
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
        # R319：VERSION 兜底只拼【大包】名（现行发布形态）；旧三包的 _all / x86_64 命名已不再发布
        # R405：VERSION 兜底也按模式拼现行包名（历史合包名不再发布）
        if FMT=='apk': names={PKG:'%s-%s-r1.apk'%(PKG,v)}
        elif FMT=='ipk': names={PKG:'%s_%s-r1_all.ipk'%(PKG,v)}
        else: names={}
        info={'tag':tag,'assets':{FMT:{p:{'name':n,'url':BASE+'/releases/download/%s/%s'%(tag,n),
              'latest_url':BASE+'/releases/latest/download/'+n} for p,n in names.items()}}}
        print('[ztjm-latest] ③ VERSION 兜底: tag=%s'%tag)
    except Exception as e: die('三路都取不到最新 Release 信息: %s'%str(e)[:100])
if not tag: die('清单缺 tag')
grp=(info.get('assets') or {}).get(FMT)
if not grp: die('%s 格式在 %s 里没有资产（可用格式: %s）'%(FMT,src,','.join((info.get('assets') or {}).keys())))
miss=[p for p in PKGS if p not in grp]
if miss: die('缺本模式资产 %s: %s'%(PKG,','.join(miss)))
# R336：清单里的 formats 段必须与所选内核/格式一致（发布侧已写，拉到旧清单明确告警不猜）
fmts=info.get('formats') or {}
if fmts and FMT in fmts:
    f=fmts[FMT]
    if KERNEL and f.get('kernel_series') not in (KERNEL,KERNEL.split('.')[0]+'.'+KERNEL.split('.')[1] if KERNEL.count('.')>1 else KERNEL):
        die('清单 formats.%s.kernel_series=%s 与本机内核 %s 不符'%(FMT,f.get('kernel_series'),KERNEL))
    print('[ztjm-latest] 清单确认: label=%s / kernel=%s / SDK=%s / 期望 magic=%s'%(
        f.get('label'),f.get('kernel_series'),f.get('sdk_url','')[:90],f.get('expected_magic')))
for p in PKGS:
    n=grp[p].get('name','')
    if not n.endswith('.'+FMT):
        die('清单 %s 组里的资产名 %s 不是 .%s（分组/扩展名错配）'%(FMT,n,FMT))
# 只列模式（ZTJM_LIST=1）：解析最新清单并打印可直接拼的 URL，不下载；
# 适合固件仓 CI 先验证契约 / 自检护栏在受限网络下也能跑。
if os.environ.get('ZTJM_LIST','')=='1':
    print('[ztjm-latest] LIST 模式: tag=%s fmt=%s 来源=%s'%(tag,FMT,src))
    for p in PKGS:
        a=grp[p]; print('[ztjm-latest] %s -> %s'%(p,a.get('latest_url') or a.get('url')))
    print('[ztjm-latest] 固定清单: '+LATEST_JSON)
    if info.get('recommended'): print('[ztjm-latest] 本模式推荐资产: '+str((info['recommended'].get(FMT) or {}).get(PKG,'')))
    sys.exit(0)

# 下载 + 校验
ok=0; stamp=['ZTJM_REPO='+REPO,'ZTJM_TAG='+tag,'ZTJM_FMT='+FMT,'ZTJM_MODE='+MODE,'ZTJM_PKG='+PKG,'ZTJM_SOURCE='+src,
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
    # R336 包体 magic 真校验：拉下来先认格式，错格式立刻报"与内核不符"，绝不把 apk 交给 5.4 解包
    d=open(dst,'rb').read()
    if FMT=='ipk':
        ok=(d[:8]==b'!<arch>\n' and b'debian-binary' in d[:4096]
            and b'control.tar.gz' in d[:4096] and b'data.tar.gz' in d[:65536])
        # R346：24.10 scripts/ipkg-build 产 gzip(tar of debian-binary/data.tar.gz/control.tar.gz)
        if not ok and d.startswith(b'\x1f\x8b\x08'):
            try:
                raw=gzip.GzipFile(fileobj=io.BytesIO(d)).read()
                t=tarfile.open(fileobj=io.BytesIO(raw))
                names={m.name.lstrip('./').lstrip('/') for m in t.getmembers()}
                ok={'debian-binary','control.tar.gz','data.tar.gz'} <= names
            except Exception: ok=False
        desc='24.10 opkg 格式（!<arch> ar 或 gzip-tar: debian-binary+control.tar.gz+data.tar.gz）'
    else:
        # R344：25.12 现行 apk-tools v3 ADB 容器（ADBd）+ 旧 v2 gzip-tar 段兼容
        ok=(d[:4]==b'ADBd') or (d.startswith(b'\x1f\x8b\x08') and not d.startswith(b'!<arch>\n'))
        desc='25.12 apk v3 ADB 容器（ADBd）或 v2 gzip-tar 段（排除 ipk 的 !<arch> 头）'
    if not ok: die('包体格式与内核不符: %s 不是 %s（期望 .%s / %s，前 8 字节 hex=%s）'%(n,desc,FMT,desc,d[:8].hex()))
    # R340：与清单 formats[ext].magic_actual 真值对照（R340 起由包体读出，不再只是写死声明）；
    # 老清单没该字段时跳过，本地 magic 判定仍是硬闸。
    try:
        fm=(MF.get('formats',{}).get(FMT,{}) or {})
        exp=fm.get('magic_actual','')
        allowed=fm.get('magic_allowed') or ([fm.get('expected_magic','')] if fm.get('expected_magic') else [])
        if exp and exp!='unknown:'+d[:8].hex():
            if d[:8]==b'!<arch>\n': got='ar:!<arch>+debian-binary+control.tar.gz+data.tar.gz'
            elif d[:4]==b'ADBd': got='apk:adb-v3(ADBd)'
            elif d.startswith(b'\x1f\x8b\x08'):
                # R346：gzip 头按 tar 成员区分 24.10 opkg ipk 与 apk v2 段
                got='apk:gzip-tar-segments(v2)'
                try:
                    raw=gzip.GzipFile(fileobj=io.BytesIO(d)).read()
                    t=tarfile.open(fileobj=io.BytesIO(raw))
                    nn={m.name.lstrip('./').lstrip('/') for m in t.getmembers()}
                    if {'debian-binary','control.tar.gz','data.tar.gz'} <= nn: got='ipk:gzip-tar(24.10 opkg)'
                except Exception: pass
            else: got='apk:gzip-tar-segments(v2)'
            if exp!=got or (allowed and got not in allowed):
                die('清单 magic_actual=%s 与实得 %s 不符/不在允许集（拒绝信任说谎的清单）'%(exp,got))
    except SystemExit: raise
    except Exception: pass
    print('[ztjm-latest] ✅ %s (%d B) sha256=%s magic=%s 与内核口径一致'%(n,sz,h[:12],FMT))
    stamp.append('ZTJM_PKG=%s|%s|%s'%(p,n,h)); ok+=1
open(os.path.join(DEST,'release-stamp.txt'),'w').write('\n'.join(stamp)+'\n')
print('[ztjm-latest] 最新 %s / %s / 单包齐（%d/%d），来源=%s'%(tag,FMT,ok,len(PKGS),src))
print('[ztjm-latest] 固定入口: '+LATEST_JSON)
print('[ztjm-latest] 装到已开机系统: opkg install / apk add 会跑 postinst 当场收敛；个别 apk 环境未挂 .post-install 时手动 /usr/lib/ztjm/ztjm-postinst.sh 补跑一次（幂等）')
print('[ztjm-latest] 版本戳: '+os.path.join(DEST,'release-stamp.txt'))
PY
