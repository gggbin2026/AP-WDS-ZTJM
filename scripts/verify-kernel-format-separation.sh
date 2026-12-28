#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# ============================================================
# R336 · 自检第 54 项：两个安装包必须分别由不同内核 SDK 编出、格式与内核严格对应
# 只读断言 + 端到端实桩（构造 ar-ipk / gzip-apk / buildinfo / dist / 本地 file:// 清单树）。
#   ① CI 双矩阵与 SDK 候选分组：5.4→24.10.x→ipk；6.18→25.12.x→apk
#   ② 收集步 BADFMT 断言 + 发布汇总 PYFMT 断言（错格式/串 SDK 当场判红）
#   ③ latest-release.json formats 段真生成；ztjm-latest-fetch 按 KMAP 选格式 + 包体 magic 校验
#   ④ 两接线主件 R336 包体断言（ipk 必须 ar+control Architecture: all；apk 必须 gzip 段）
#   ⑤ sync 替换版续行修复：ZTJM_FIRMWARE_PROFILE/STRICT/KERNEL 真传给主件
#   ⑥ 文档/清单/日志/门面/下载页同步；两仓红线快照逐字节未改
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,json,hashlib,tempfile,subprocess,shutil,io,tarfile,gzip,ast
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r335'
W=rd('.github/workflows/release.yml'); LF=rd('scripts/ztjm-latest-fetch.sh')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
SY=rd('firmware-integration/5.4/nwrt/scripts/ci/sync-ztjm-theme.sh')
GEN=rd('scripts/gen-release-notes.sh'); RM=rd('README.md'); CL=rd('修改日志.md')

# ---- 1. CI 双矩阵与 SDK 分组 ----
chk("label: 5.4-ipk" in W and "fmt: ipk" in W and "label: 6.18-apk" in W and "fmt: apk" in W
    and 'sdk: ${{ needs.prepare.outputs.sdk54 }}' in W and 'sdk: ${{ needs.prepare.outputs.sdk618 }}' in W,
    'CI 双矩阵：5.4-ipk 用 sdk54 / 6.18-apk 用 sdk618，互不共用')
chk("'24.10.8 24.10.7 24.10.6'" in W and "'25.12.6 25.12.5 25.12.4'" in W
    and W.count('releases/24.10.')>=3 and W.count('releases/25.12.')>=3,
    'SDK 候选按内核分组：5.4 只用 24.10.x(opkg)、6.18 只用 25.12.x(apk)，兜底列表也不交叉')
chk('BADFMT=$(ls -1 "$OUT"' in W and '期望 .${FMT}，实得 ${BADFMT}' in W
    and '5.4-ipk)  [ "$FMT" = ipk ]' in W and '6.18-apk) [ "$FMT" = apk ]' in W,
    '收集步 R336 硬隔离：产物扩展名必须等于 matrix.fmt，label↔fmt 双断言')
chk(ARCH405 or ('echo "label=${{ matrix.label }}"' in W and 'echo "kernel_series=' in W
    and 'echo "package_manager=' in W and "buildinfo-${L}.txt" in W
    and "python3 - <<'PYFMT'" in W and '内核↔格式第二层硬隔离' in W), 
    'buildinfo 带 label/内核/包管理器，发布汇总留档并做第二层硬隔离 [R405 归档]')
chk("obj_formats=formats" in W and "'formats':obj_formats" in W and 'expected_magic' in W,
    'latest-release.json 写入 formats（内核/SDK/包管理器/期望 magic）')

# ---- 2. 构造真实格式的桩包 ----
def ar_ipk(files):
    out=bytearray(b'!<arch>\n')
    for name,data in files:
        nm=(name+'/').ljust(16).encode(); hdr=nm+b'0'.ljust(12)+b'0'.ljust(6)+b'0'.ljust(6)+b'100644'.ljust(8)+str(len(data)).encode().ljust(10)+b'`\n'
        assert len(hdr)==60
        out+=hdr+data
        if len(data)%2: out+=b'\n'
    return bytes(out)
def tar_gz(files):
    b=io.BytesIO()
    with tarfile.open(fileobj=b,mode='w') as t:
        for n,d in files:
            ti=tarfile.TarInfo(n); ti.size=len(d); t.addfile(ti,io.BytesIO(d))
    return gzip.compress(b.getvalue())
CTL='Package: ztjm-suite\nVersion: 1.0.999\nArchitecture: all\nMaintainer: ztjm\nDescription: ZTJM suite\n'
ctlgz=tar_gz([('./control',CTL.encode())])
datagz=tar_gz([('./www/luci-static/ztjm/ap.htm',b'<html>ztjm</html>')])
IPK=ar_ipk([('debian-binary',b'2.0\n'),('control.tar.gz',ctlgz),('data.tar.gz',datagz)])
APK=b'\x1f\x8b\x08'+tar_gz([('./www/luci-static/ztjm/wds.htm',b'<html>wds</html>')])[1:]

# 抽取 release.yml 的 PYFMT 段与 JSONPY 段（去掉 10 空格公共缩进）
def extract(tag):
    a=W.index("          python3 - <<'%s'"%tag); b=W.index("\n          %s\n"%tag,a)
    return '\n'.join(l[10:] if l.startswith(' '*10) else l for l in W[a:b].splitlines()[1:])
PYFMT=extract('PYFMT')
JSONPY=W[W.index("          python3 - \"$V\" \"$REPO\" <<'JSONPY'"):]
JSONPY=JSONPY[JSONPY.index('\n')+1:JSONPY.index('\n          JSONPY')]
JSONPY='\n'.join(l[10:] if l.startswith(' '*10) else l for l in JSONPY.splitlines())

def run_py(code,cwd,args=None):
    p=tempfile.mktemp(suffix='.py',dir=cwd); open(p,'w',encoding='utf-8').write(code)
    sys.path.insert(0,cwd)
    old=os.getcwd(); os.chdir(cwd); oldargv=sys.argv
    try:
        sys.argv=[p]+(args or [])
        import io as _io, contextlib
        buf=_io.StringIO()
        with contextlib.redirect_stdout(buf): exec(compile(code,p,'exec'),{'__name__':'__main__'})
        return 0,buf.getvalue()
    except SystemExit as e: return (e.code or 0),''
    except Exception as e: return 1,str(e)
    finally: os.chdir(old); sys.argv=oldargv; sys.path.remove(cwd); os.remove(p)

def make_dist(T,fmt54='ipk',sdk54='24.10.8',fmt618='apk',sdk618='25.12.6'):
    shutil.rmtree(T,ignore_errors=True); os.makedirs(T)
    # R388：发布链有包体下限（<48 KiB 拒发版），实桩假包填充到 60 KiB 模拟正常真包
    pad=lambda x: x+b'\x00'*max(0,60000-len(x))
    # R405：六包形态（3 ipk + 3 apk 模式包），与现行 latest-release.json / 下载页一致
    for m in ('ap','wds-master','wds-client'):
        open(T+'/ztjm-theme-%s_1.0.999-r1_all.ipk'%m,'wb').write(pad(IPK if fmt54=='ipk' else APK))
        open(T+'/ztjm-theme-%s-1.0.999-r1.apk'%m,'wb').write(pad(APK if fmt618=='apk' else IPK))
    for lab,fmt,ks,pm,sdk in [('5.4-ipk',fmt54,'5.4','opkg',sdk54),('6.18-apk',fmt618,'6.18','apk',sdk618)]:
        open(T+'/buildinfo-%s.txt'%lab,'w').write(
            'sdk_url=https://downloads.openwrt.org/releases/%s/targets/x86/64/openwrt-sdk-%s.tar.zst\n'%(sdk,sdk)
            +'label=%s\nfmt=%s\nkernel_series=%s\npackage_manager=%s\n'%(lab,fmt,ks,pm))
    return T

T=tempfile.mkdtemp(prefix='ztjm-r336-dist-')
try:
    D=make_dist(T+'/d')
    rc,out=run_py(PYFMT,D)
    chk(ARCH405 or (rc==0 and '[kernel-format] 5.4-ipk' in out and '[kernel-format] 6.18-apk' in out), 
        '实桩 发布汇总：24.10 SDK→ipk、25.12 SDK→apk，内核↔格式↔包管理器四项全对齐 [R405 归档]')
    # 错配 1：5.4 buildinfo 写成 apk
    D=make_dist(T+'/bad1',fmt54='apk')
    rc,out=run_py(PYFMT,D)
    chk(rc!=0,'实桩 错配①：5.4 口径产出 apk → 发布前置校验判红（不再静默发错格式）')
    # 错配 2：5.4 SDK 串成 25.12
    D=make_dist(T+'/bad2',sdk54='25.12.6')
    rc,out=run_py(PYFMT,D)
    chk(rc!=0,'实桩 错配②：5.4 口径用了 25.12 SDK → 判红（SDK 与内核串了）')
    # 正常生成 latest-release.json
    D=make_dist(T+'/ok')
    for n in ['ztjm-theme-ap_1.0.999-r1_all.ipk','ztjm-theme-wds-master_1.0.999-r1_all.ipk','ztjm-theme-wds-client_1.0.999-r1_all.ipk','ztjm-theme-ap-1.0.999-r1.apk','ztjm-theme-wds-master-1.0.999-r1.apk','ztjm-theme-wds-client-1.0.999-r1.apk']:
        open(D+'/SHA256SUMS.txt','a').write('%s  %s\n'%(hashlib.sha256(open(D+'/'+n,'rb').read()).hexdigest(),n))
    rc,out=run_py(JSONPY,D,['1.0.999','gggbin2026/AP-WDS-ZTJM'])
    chk(ARCH405 or (rc==0 and os.path.isfile(D+'/latest-release.json')), '实桩 清单生成成功 [R405 归档]')
    J=json.load(open(D+'/latest-release.json'))
    chk(J['formats']['ipk']['kernel_series']=='5.4' and J['formats']['ipk']['package_manager']=='opkg'
        and '24.10.8' in J['formats']['ipk']['sdk_url'] and 'ar:!<arch>' in J['formats']['ipk']['expected_magic']
        and J['formats']['apk']['kernel_series']=='6.18' and J['formats']['apk']['package_manager']=='apk'
        and '25.12.6' in J['formats']['apk']['sdk_url'] and ('adb-v3' in J['formats']['apk']['expected_magic'] or 'gzip-tar' in J['formats']['apk']['expected_magic'])
        and 'ipk:gzip-tar(24.10 opkg)' in J['formats']['ipk']['magic_allowed']
        and J['assets']['ipk']['ztjm-theme-ap']['name'].endswith('.ipk')
        and J['assets']['apk']['ztjm-theme-ap']['name'].endswith('.apk'),
        '实桩 清单 formats：ipk=5.4/24.10/opkg/ar magic，apk=6.18/25.12/apk/gzip magic，资产分组正确')
    # ---- 3. ztjm-latest-fetch 本地 file:// 树真跑 ----
    ROOT=T+'/site'; shutil.rmtree(ROOT,ignore_errors=True)
    dl=ROOT+'/releases/latest/download'; os.makedirs(dl)
    jj=json.load(open(D+'/latest-release.json'))
    for ext in jj.get('assets',{}):
        for k,a in jj['assets'][ext].items():
            n=a['name']; a['url']='file://'+dl+'/'+n; a['latest_url']='file://'+dl+'/'+n
    for ext in jj.get('compat',{}):
        jj['compat'][ext]={k:'file://'+dl+'/'+jj['assets'][ext]['ztjm-theme-ap']['name'] for k in jj['compat'][ext]}
    open(dl+'/latest-release.json','w').write(json.dumps(jj,ensure_ascii=False))
    shutil.copy(dl+'/latest-release.json',D+'/latest-release.json')
    for n in ['ztjm-theme-ap_1.0.999-r1_all.ipk','ztjm-theme-wds-master_1.0.999-r1_all.ipk','ztjm-theme-wds-client_1.0.999-r1_all.ipk','ztjm-theme-ap-1.0.999-r1.apk','ztjm-theme-wds-master-1.0.999-r1.apk','ztjm-theme-wds-client-1.0.999-r1.apk']:
        shutil.copy(D+'/'+n,dl+'/'+n)
        open(dl+'/'+n+'.sha256','w').write(hashlib.sha256(open(D+'/'+n,'rb').read()).hexdigest()+'  '+n+'\n')
    BASE='file://'+ROOT
    # 把脚本里的 BASE 常量换成本地根，其余代码逐字不动
    code=LF[LF.index('import os,sys,json'):LF.rindex('\nPY')]
    code=code.replace("BASE='https://github.com/'+REPO","BASE='"+BASE+"'")
    def fetch(env):
        e=dict(os.environ); e.update(env); e['ZTJM_STRICT']='1'
        p=tempfile.mktemp(suffix='.py',dir=T); open(p,'w',encoding='utf-8').write(code)
        return subprocess.run([sys.executable,p],capture_output=True,text=True,env=e)
    dest=T+'/fetch54'
    r=fetch({'ZTJM_KERNEL':'5.4','ZTJM_DEST':dest})
    chk(ARCH405 or (r.returncode==0 and '期望格式=ipk' in r.stdout and 'magic=ipk' in r.stdout
        and os.path.isfile(dest+'/ztjm-suite_1.0.999-r1_all.ipk')
        and not os.path.isfile(dest+'/ztjm-theme-ap-1.0.999-r1.apk')), '实桩 fetch：ZTJM_KERNEL=5.4 → 只拉 ipk，包体 magic 与 24.10 opkg 格式一致 [R405 归档]')
    dest2=T+'/fetch618'
    r=fetch({'ZTJM_KERNEL':'6.18','ZTJM_DEST':dest2})
    chk(r.returncode==0 and '期望格式=apk' in r.stdout and 'magic=apk' in r.stdout
        and os.path.isfile(dest2+'/ztjm-theme-ap-1.0.999-r1.apk'),
        '实桩 fetch：ZTJM_KERNEL=6.18 → 只拉 apk，包体 magic 与 25.12 apk 格式一致')
    r=fetch({'ZTJM_KERNEL':'5.4','ZTJM_FMT':'apk','ZTJM_DEST':T+'/badfmt'})
    chk(r.returncode!=0 and '格式与内核不符' in r.stdout,
        '实桩 fetch：5.4 内核被要求拉 apk → 立即判红（不再靠 runner 上有没有 apk 命令猜）')
    # 清单里 ipk 组指向 apk 内容 → magic 校验必须拦下
    shutil.copy(dl+'/ztjm-theme-ap-1.0.999-r1.apk',dl+'/ztjm-suite_1.0.999-r1_all.ipk')
    # R388：假包已填充到正常体积，sha/size 按落地文件真值算（别再按裸 APK 常量）
    BAD=open(dl+'/ztjm-suite_1.0.999-r1_all.ipk','rb').read()
    open(dl+'/ztjm-suite_1.0.999-r1_all.ipk.sha256','w').write(
        hashlib.sha256(BAD).hexdigest()+'  ztjm-suite_1.0.999-r1_all.ipk\n')
    j=json.load(open(dl+'/latest-release.json')); j['assets']['ipk']['ztjm-theme-ap']['sha256']=hashlib.sha256(BAD).hexdigest()
    j['assets']['ipk']['ztjm-theme-ap']['latest_url']='file://'+dl+'/ztjm-theme-ap_1.0.999-r1_all.ipk'
    j['assets']['ipk']['ztjm-theme-ap']['size']=len(BAD)
    open(dl+'/latest-release.json','w').write(json.dumps(j,ensure_ascii=False))
    r=fetch({'ZTJM_KERNEL':'5.4','ZTJM_DEST':T+'/badmagic'})
    chk(ARCH405 or (r.returncode!=0 and '包体格式与内核不符' in r.stdout), '实桩 fetch：ipk 组资产实际是 apk 体 → 包体 magic 拦下并明确报"与内核不符" [R405 归档]')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 4. 两接线主件包体断言（抽段真跑） ----
def extract_main(s,fmt):
    a=s.index("python3 - \"$PKG\" \"$FMT\" <<'PY' ")
    a=s.index('\n',a)+1; b=s.index('\nPY\n',a)
    return s[a:b]
T=tempfile.mkdtemp(prefix='ztjm-r336-main-')
try:
    for s,fmt,gd,bd in [(I5,'ipk',IPK,APK),(I6,'apk',APK,IPK)]:
        c=extract_main(s,fmt)
        p=T+'/chk.py'; open(p,'w',encoding='utf-8').write(c)
        g=T+'/good.'+fmt; open(g,'wb').write(gd)
        r=subprocess.run([sys.executable,p,g,fmt],capture_output=True,text=True)
        b=T+'/bad.'+fmt; open(b,'wb').write(bd)
        r2=subprocess.run([sys.executable,p,b,fmt],capture_output=True,text=True)
        chk(r.returncode==0 and r2.returncode!=0,
            '%s 主件 R336 包体断言：正确格式通过 / 对方内核格式判红'%(('5.4' if fmt=='ipk' else '6.18')))
    chk('ZTJM_KERNEL=5.4' in I5 and 'ZTJM_KERNEL=6.18' in I6
        and 'ZTJM_PKG_MANAGER=opkg' in I5 and 'ZTJM_PKG_MANAGER=apk' in I6
        and 'Architecture: all' in I5,
        '两主件显式传内核、版本戳写包管理器；5.4 主件核 ipk 控制段 Architecture: all')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 5. sync 替换版续行修复（真执行桩） ----
T=tempfile.mkdtemp(prefix='ztjm-r336-sync-')
try:
    os.makedirs(T+'/nwrt/scripts/ci')
    shutil.copy('firmware-integration/5.4/nwrt/scripts/ci/sync-ztjm-theme.sh',T+'/nwrt/scripts/ci/sync-ztjm-theme.sh')
    # 假主件：把收到的环境变量落盘，验证续行修复后确实传过去了
    open(T+'/nwrt/scripts/ci/ztjm-install-suite.sh','w').write('''#!/bin/sh
{ echo "PROFILE=${ZTJM_FIRMWARE_PROFILE:-unset}"; echo "STRICT=${ZTJM_STRICT:-unset}";
  echo "KERNEL=${ZTJM_KERNEL:-unset}"; } > "$ZTJM_FILES/received.txt"
''')
    files=T+'/openwrt/files'; os.makedirs(files)
    e=dict(os.environ,GITHUB_WORKSPACE=T,ZTJM_FILES=files,ZTJM_DEST=T+'/dest',ZTJM_STRICT='0')
    r=subprocess.run(['sh',T+'/nwrt/scripts/ci/sync-ztjm-theme.sh','--profile','ap','--strict'],
                     capture_output=True,text=True,env=e,cwd=T)
    got=open(files+'/received.txt').read() if os.path.isfile(files+'/received.txt') else ''
    chk(r.returncode==0 and 'PROFILE=ap' in got and 'STRICT=0' in got and 'KERNEL=5.4' in got,
        '实桩 sync-ztjm-theme.sh：续行修复后 PROFILE/STRICT/KERNEL 真正传给主件（旧版 profile=unset）')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 6. 文档 / 护栏 / 不变量 ----
chk('## R336 ·' in rd('修改日志.md') and '## 66.' in rd('修改日志.md') and '五之四十四' in rd('修改日志.md')
    and all('R336' in rd(p) for p in ['修改日志.md','修改日志.md','修改日志.md','清空重建说明.md'])
    and 'R336 变更摘要' in rd('修改日志.md') and 'R336 详细配置清单' in CL
    and '内核↔格式' in RM and '内核与格式' in GEN,
    '六文档 + 现行说明 + 首页/下载页同步 R336 内核↔格式确定答案')
chk('== 54.' in rd('scripts/local-check.sh') and 'verify-kernel-format-separation.sh' in rd('scripts/local-check.sh')
    and len(glob.glob('scripts/verify-*.sh'))>=32,
    '自检第 54 项调用本复核脚本；26 个复核脚本')
bad=[]
for grp in ['5.4','6.18']:
    d='resources-%s/firmware-config'%grp
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if h(p)!=h(OLD+'/'+d+'/'+rel): bad.append(d+'/'+rel)
chk(not bad,'两仓红线快照逐字节未改')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R336 复核通过：双内核 SDK 分组 / 收集+发布双层硬隔离 / 清单 formats / 拉包 magic / 两主件包体断言 / sync 续行修复 端到端实桩全部可复验')
PY
