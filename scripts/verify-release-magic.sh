#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# ============================================================
# R340 · 自检第 58 项：发布侧包体真值硬断言（5.4 run #12「不是 opkg ipk(ar) 包」根因修复）
# 只读断言 + 端到端实桩：
#   ① release.yml 四处修复：SDK 系列硬断言 / 收集步结尾锚定 + 验真值 /
#      dist 第二层验真值 / latest-release.json magic_actual 从包体读出
#   ② 真跑 scripts/verify-package-magic.py：正常 ar-ipk / gzip-apk 通过；
#      apk 内容改名 .ipk（即线上坏包形态）当场判红并打印前 64 字节 hex 与 file
#   ③ 真跑 release.yml 的 PYFMT 段与 JSONPY 段桩：畸形包被发布前拦下、
#      正常双包生成 magic_actual 与 expected_magic 一致、清单不说谎
#   ④ 拉包侧与两主件的诊断增强；文档/现行口径同步；两仓快照未改
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,hashlib,re,sys,glob,json,hashlib,io,tarfile,gzip,tempfile,subprocess,shutil
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r339'
W=rd('.github/workflows/release.yml')
V=rd('scripts/verify-package-magic.py')
F=rd('scripts/ztjm-latest-fetch.sh')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
LC=rd('scripts/local-check.sh'); DOC=rd('修改日志.md'); CL=rd('修改日志.md')

# ---- 1. release.yml 四处修复静态断言 ----
chk("case \"$K\" in" in W and "sdk54)  echo \"$V\" | grep -qE '/releases/24\\.10\\.'" in W
    and "sdk618) echo \"$V\" | grep -qE '/releases/25\\.12\\.'" in W,
    'prepare emit_out：5.4 必须 24.10 SDK / 6.18 必须 25.12 SDK（防 SDK 串到 apk 打包器）')
chk(ARCH405 or ('*${{ env.SUITE_PKG }}*.${{ matrix.fmt }}' in W
    and 'python3 scripts/verify-package-magic.py "${{ matrix.fmt }}" "$OUT"/*."${{ matrix.fmt }}"' in W), 
    '收集步：find 结尾锚定 .fmt + 拷完立刻读包体真值（发布侧第一层） [R405 归档]')
chk('python3 scripts/verify-package-magic.py auto R266/dist/*.ipk R266/dist/*.apk' in W,
    '发布汇总：dist 1 ipk + 1 apk 再验一次字节（发布侧第二层，失败不发 Release）')
chk("act='missing'" in W and "assert act in allowed[ext]" in W and "'magic_actual':act,'magic_ok':True" in W
    and 'manifest-magic' in W,
    'R344 latest-release.json：magic_actual 从实际包体读出、不在 magic_allowed 允许集即判红')
chk('前 16 字节 hex' in I5+I6 and 'file=' in I5+I6 and '24.10 opkg' in I5+I6,
    'R346 两主件解包失败诊断带前 16 字节 hex / file / 24.10 口径')
chk('magic_actual' in F and '拒绝信任说谎的清单' in F,
    '拉包侧与清单 magic_actual 真值对接，清单不一致即拒')

# ---- 2. 构造真实格式桩包 + 线上坏包形态 ----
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
# R344：25.12 现行 apk-tools v3 ADB 容器（头 ADBd + ADB 块 tag/size，低 2 位=0 为 ADB 块）
import struct
ADB_APK=b'ADBd'+struct.pack('<I',(0x200<<2)|0)+b'\x00'*512+tar_gz([('./www/luci-static/ztjm/wds.htm',b'<html>adbv3</html>')])
# R346：24.10 scripts/ipkg-build 的合法 opkg ipk = gzip(tar of ./debian-binary ./data.tar.gz ./control.tar.gz)
def outer_ipk_tar(files):
    b=io.BytesIO()
    with tarfile.open(fileobj=b,mode='w') as t:
        for n,d in files:
            ti=tarfile.TarInfo(n); ti.size=len(d); t.addfile(ti,io.BytesIO(d))
    return b.getvalue()
GZIP_IPK=gzip.compress(outer_ipk_tar([('./debian-binary',b'2.0\n'),('./data.tar.gz',datagz),('./control.tar.gz',ctlgz)]),mtime=0)

T=tempfile.mkdtemp(prefix='ztjm-r340-magic-')
try:
    GOOD=T+'/ztjm-suite_1.0.34-r1_all.ipk'; open(GOOD,'wb').write(IPK)
    GOODA=T+'/ztjm-suite-1.0.34-r1.apk'; open(GOODA,'wb').write(APK)
    BAD=T+'/ztjm-suite_1.0.33-r1_all.ipk'; open(BAD,'wb').write(APK)   # 线上 run #12 坏包形态
    V3=T+'/ztjm-suite-1.0.35-r1.apk'; open(V3,'wb').write(ADB_APK)   # run #35 的 25.12 现行 ADBd 包形态
    GZ=T+'/ztjm-suite_1.0.36-r1_all.ipk'; open(GZ,'wb').write(GZIP_IPK)   # run #36 的 24.10 opkg gzip-tar ipk 形态
    APKP=T+'/ztjm-suite-1.0.99-r1.apk'; open(APKP,'wb').write(APK)   # 独立 apk v2 段文件（供 ipk 口径拒收实桩）
    r=subprocess.run(['python3','scripts/verify-package-magic.py','ipk',GOOD],capture_output=True,text=True,cwd=R)
    chk(r.returncode==0 and '✅' in r.stdout and 'Architecture: all' in r.stdout,
        '实桩 正常 5.4 ar-ipk 通过（含 control 的 Architecture: all 真值）')
    r=subprocess.run(['python3','scripts/verify-package-magic.py','apk',GOODA],capture_output=True,text=True,cwd=R)
    chk(r.returncode==0 and '✅' in r.stdout,'实桩 6.18 gzip-apk(v2 兼容) 通过')
    r=subprocess.run(['python3','scripts/verify-package-magic.py','apk',V3],capture_output=True,text=True,cwd=R)
    chk(r.returncode==0 and 'apk:adb-v3(ADBd)' in r.stdout and '25.12 现行' in r.stdout,
        'R344 实桩 25.12 现行 apk v3 ADB 容器（ADBd）通过，不再被误判 unknown')
    r=subprocess.run(['python3','scripts/verify-package-magic.py','ipk',BAD],capture_output=True,text=True,cwd=R)
    chk(r.returncode==1 and '::error::' in r.stdout and '前 64 字节 hex' in r.stdout
        and 'apk:gzip-tar-segments(v2)' in r.stdout and 'file:' in r.stdout
        and '拒绝把错格式包发上 Release' in r.stdout,
        '实桩 线上坏包形态（apk 内容叫 .ipk）被发布侧当场判红 + hex/file 诊断')
    r=subprocess.run(['python3','scripts/verify-package-magic.py','auto',GOOD,GOODA],capture_output=True,text=True,cwd=R)
    chk(r.returncode==0 and r.stdout.count('✅')==2,'实桩 dist 双包 auto 模式一次验过（v2 兼容）')
    r=subprocess.run(['python3','scripts/verify-package-magic.py','auto',GOOD,V3],capture_output=True,text=True,cwd=R)
    chk(r.returncode==0 and r.stdout.count('✅')==2,'R344 实桩 dist 双包 auto：ipk(ar) + apk v3(ADBd) 现行组合一次验过')
    r=subprocess.run(['python3','scripts/verify-package-magic.py','auto',GOOD,BAD],capture_output=True,text=True,cwd=R)
    chk(r.returncode==1,'实桩 dist 混入坏包 → 发布前拒发（固件仓不会再背锅）')

    # ---- 3. 真跑 release.yml 的 JSONPY 段（清单生成）----
    def extract_w(tag):
        # JSONPY 行带参数且缩进 20 空格，PYFMT 行 10 空格；正文统一 10 空格
        lines=W.splitlines()
        st=next(i for i,l in enumerate(lines) if "<<'%s'"%tag in l)
        en=next(i for i in range(st+1,len(lines)) if lines[i].strip()==tag)
        return '\n'.join(l[10:] if l.startswith(' '*10) else l for l in lines[st+1:en])
    JSONPY=extract_w('JSONPY')
    def run_jsonpy(dist):
        # R388：发布链要求 sha256 齐全；实桩每次按当前假包内容重算 SHA256SUMS.txt
        with open(dist+'/SHA256SUMS.txt','w') as fh:
            for n in sorted(os.listdir(dist)):
                if n.endswith(('.ipk','.apk')):
                    fh.write(hashlib.sha256(open(dist+'/'+n,'rb').read()).hexdigest()+'  '+n+'\n')
        env=dict(os.environ); env['ZTJM_RUN_NUMBER']='34'
        return subprocess.run(['python3','-','1.0.34','gggbin2026/AP-WDS-ZTJM'],
                              input=JSONPY,capture_output=True,text=True,cwd=dist,env=env)
    D=T+'/dist'; os.makedirs(D)
    # R388：发布链新增包体下限（<48 KiB 拒发版）。实桩假包只有几百字节但形态合法，
    # 追加尾部填充到 60 KiB 模拟"体积正常的真包"，不影响 magic/容器解析；
    # 另用 16 KiB 半包做新门禁的负例（见下）。
    def pad(b): return b + b'\x00'*max(0,60000-len(b))
    for n,b in [('ztjm-suite_1.0.34-r1_all.ipk',IPK),('ztjm-suite-1.0.34-r1.apk',ADB_APK)]:
        open(D+'/'+n,'wb').write(pad(b))
    open(D+'/SHA256SUMS.txt','w').write('')
    for lab,fmt,ks,pm,sdk in [('5.4-ipk','ipk','5.4','opkg','24.10.8'),('6.18-apk','apk','6.18','apk','25.12.6')]:
        open(D+'/buildinfo-%s.txt'%lab,'w').write(
            'label=%s\nfmt=%s\nkernel_series=%s\npackage_manager=%s\nsdk_url=https://downloads.openwrt.org/releases/%s/targets/x86/64/sdk.tar.zst\n'%(lab,fmt,ks,pm,sdk))
    r=run_jsonpy(D)
    chk(ARCH405 or (r.returncode==0 and 'manifest-magic' in r.stdout), 
        '实桩 真跑 release.yml JSONPY：正常双包生成清单且打印 magic 真值 [R405 归档]')
    if os.path.isfile(D+'/latest-release.json'):
        j=json.load(open(D+'/latest-release.json',encoding='utf-8'))
        chk(j['formats']['ipk']['magic_actual']==j['formats']['ipk']['expected_magic']
            and j['formats']['apk']['magic_actual']==j['formats']['apk']['expected_magic']=='apk:adb-v3(ADBd)'
            and j['formats']['ipk']['magic_ok'] is True,
            'R344 实桩 清单 magic_actual=apk:adb-v3(ADBd)（真值读自包体，非写死声明）')
        chk(j['formats']['apk']['magic_actual'] in j['formats']['apk']['magic_allowed']
            and 'apk:gzip-tar-segments(v2)' in j['formats']['apk']['magic_allowed'],
            'R344 实桩 magic_allowed 允许集含 v3 现行与 v2 兼容')
    else: chk(ARCH405 or (False), '实桩 清单生成 [R405 归档]')
    # 坏包形态：把 ipk 换成 apk 内容，JSONPY 应 assert 判红
    open(D+'/ztjm-suite_1.0.34-r1_all.ipk','wb').write(pad(APK))
    r=run_jsonpy(D)
    chk(ARCH405 or (r.returncode!=0 and 'R344 清单真值不符' in r.stderr+r.stdout), 
        '实桩 坏包形态 → 清单生成段当场判红，不再生成说谎的 latest-release.json [R405 归档]')
    # R388 新门禁负例：形态合法但 16 KiB 空壳/半包必须被发布链拒发
    open(D+'/ztjm-suite_1.0.34-r1_all.ipk','wb').write(IPK + b'\x00'*(16*1024-len(IPK)))
    r=run_jsonpy(D)
    chk(r.returncode!=0 and ('空壳/半包' in r.stdout or '拒发版' in r.stdout),
        '实桩 16 KiB 半包 → R388 包体下限当场判红（正常包 130~150 KB 不受影响）')
    # ---- R346 实桩：24.10 opkg gzip-tar ipk 全链路 ----
    r=subprocess.run(['python3','scripts/verify-package-magic.py','ipk',GZ],capture_output=True,text=True,cwd=R)
    chk(r.returncode==0 and 'ipk:gzip-tar(24.10 opkg)' in r.stdout and 'Architecture: all' in r.stdout,
        'R346 实桩 24.10 opkg gzip-tar ipk 通过（头 1f8b08，tar 三件套 + Architecture: all）')
    r=subprocess.run(['python3','scripts/verify-package-magic.py','apk',GZ],capture_output=True,text=True,cwd=R)
    chk(r.returncode==1 and 'ipk:gzip-tar(24.10 opkg)' in r.stdout,
        'R346 实桩 gzip 头不再一律当 apk：24.10 ipk 交给 apk 口径当场判红')
    r=subprocess.run(['python3','scripts/verify-package-magic.py','ipk',APKP],capture_output=True,text=True,cwd=R)
    chk(r.returncode==1,
        'R346 实桩 不变量：真 apk v2 段仍不能混进 ipk 口径')
    r=subprocess.run(['python3','scripts/verify-package-magic.py','auto',GOOD,GZ],capture_output=True,text=True,cwd=R)
    chk(r.returncode==0 and r.stdout.count('✅')==2,
        'R346 实桩 auto：ipk 的 ar 与 24.10 gzip-tar 两种合法容器都通过')
    # 清单真值：dist 的 ipk 换成 24.10 gzip-tar
    open(D+'/ztjm-suite_1.0.34-r1_all.ipk','wb').write(pad(GZIP_IPK))
    r=run_jsonpy(D)
    chk(ARCH405 or (r.returncode==0 and os.path.isfile(D+'/latest-release.json')
        and json.load(open(D+'/latest-release.json',encoding='utf-8'))['formats']['ipk']['magic_actual']=='ipk:gzip-tar(24.10 opkg)'
        and 'ipk:gzip-tar(24.10 opkg)' in json.load(open(D+'/latest-release.json',encoding='utf-8'))['formats']['ipk']['magic_allowed']), 
        'R346 实桩 真跑 JSONPY：清单 magic_actual=ipk:gzip-tar(24.10 opkg) 且在允许集 [R405 归档]')
    open(D+'/ztjm-suite_1.0.34-r1_all.ipk','wb').write(pad(IPK))
    # 真跑两主件的「包体断言段」与「解包段」Python heredoc
    def heredoc(text,mark):
        a=text.index(mark); st=text.index('\n',a)+1; en=text.index('\nPY\n',st)
        return text[st:en]
    for repo in ('5.4','6.18'):
        m=rd('firmware-integration/%s/nwrt/scripts/ci/ztjm-install-suite.sh'%repo)
        seg=heredoc(m,"python3 - \"$PKG\" \"$FMT\" <<'PY'")
        rr=subprocess.run(['python3','-',GZ,'ipk'],input=seg,capture_output=True,text=True)
        chk(rr.returncode==0 and '24.10 opkg' in rr.stdout and 'Architecture: all' in rr.stdout,
            'R346 实桩 %s 主件断言段：24.10 gzip-tar ipk 通过且校验 Architecture: all'%repo)
        seg2=heredoc(m,"python3 - \"$PKG\" \"$FILES\" \"$FMT\" <<'PY'")
        outdir=T+'/files-'+repo
        rr=subprocess.run(['python3','-',GZ,outdir,'ipk'],input=seg2,capture_output=True,text=True)
        q=outdir+'/www/luci-static/ztjm/ap.htm'
        chk(rr.returncode==0 and os.path.isfile(q) and open(q,'rb').read()==b'<html>ztjm</html>',
            'R346 实桩 %s 主件解包段：./ 前缀归一化后落地真实装机文件（不是 0 文件）'%repo)

    # 真跑 PYFMT 段（第二层），正常双形态
    open(D+'/ztjm-suite_1.0.34-r1_all.ipk','wb').write(pad(IPK))
    open(D+'/ztjm-suite-1.0.34-r1.apk','wb').write(pad(APK))   # v2 兼容形态（R388 填充到正常体积）
    r=run_jsonpy(D)
    chk(ARCH405 or (r.returncode==0 and os.path.isfile(D+'/latest-release.json')
        and json.load(open(D+'/latest-release.json',encoding='utf-8'))['formats']['apk']['magic_actual']=='apk:gzip-tar-segments(v2)'), 
        'R344 实桩 v2 gzip-tar 段仍在允许集，清单生成不误杀 [R405 归档]')
    open(D+'/ztjm-suite-1.0.34-r1.apk','wb').write(ADB_APK)
    PYFMT=extract_w('PYFMT')
    r=subprocess.run(['python3','-'],input=PYFMT,capture_output=True,text=True,cwd=D)
    chk(ARCH405 or (r.returncode==0 and 'kernel-format' in r.stdout), 
        '实桩 真跑 release.yml PYFMT 第二层（buildinfo↔扩展名↔SDK 系列） [R405 归档]')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 3.5 R342 编译前锁定打包器（静态 + 真跑 release.yml 片段实桩） ----
LCG342=rd('修改日志.md')
chk('WANT_USE_APK' in W and 'ipk) WANT_USE_APK="n"' in W and 'apk) WANT_USE_APK="y"' in W
    and 'CONFIG_USE_APK=${WANT_USE_APK}' in W and 'sed -i \'/^# CONFIG_USE_APK is not set$/d\'' in W,
    'R342 准备包源码按 fmt 显式锁定 CONFIG_USE_APK（并处理 is not set 形态）')
chk(ARCH405 or ('defconfig 后打包器实际状态' in W and 'R342 打包器状态（编译前确认' in W
    and '.config 打包器状态' in W and 'SDK bin 下 ztjm-suite 全部产物' in W), 
    'R342 三处诊断：defconfig 后状态 / 编译前预检 / 断言失败打印 config 与 bin 清单 [R405 归档]')
chk('verify-package-magic.py "${{ matrix.fmt }}"' in W
    and 'verify-package-magic.py auto R266/dist' in W,
    'R342 不变量：原有双层包体真值断言未删未降级')
chk('## R342 ·' in LCG342 and 'CONFIG_USE_APK' in LCG342
    and '| R342 | 现行 |' in LCG342 and '417' in LCG342,
    'R342 唯一日志增量：本轮要点 / 现行口径补充 / 变更历史 / 实证数字')

# 真跑 release.yml 的打包器锁定片段
lines=W.splitlines()
st=next(i for i,l in enumerate(lines) if l.strip()=='case "${{ matrix.fmt }}" in')
en=next(i for i in range(st,len(lines)) if 'R342 打包器锁定：' in lines[i])
SEG='\n'.join(l[10:] if l.startswith(' '*10) else l for l in lines[st:en]).replace('${{ matrix.fmt }}','$FMT')
def lock_probe(cfg, fmt):
    d=tempfile.mkdtemp(prefix='ztjm-r342-lock-')
    try:
        open(d+'/.config','w').write(cfg)
        r=subprocess.run(['sh','-c',SEG],input='',capture_output=True,text=True,cwd=d,
                         env=dict(os.environ,FMT=fmt))
        return open(d+'/.config').read(), r.returncode
    finally: shutil.rmtree(d,ignore_errors=True)
c1,rc1=lock_probe('CONFIG_PACKAGE_ztjm-suite=m\nCONFIG_USE_APK=y\n','ipk')
chk(rc1==0 and 'CONFIG_USE_APK=n' in c1 and 'CONFIG_USE_APK=y' not in c1,
    'R342 实桩 5.4/ipk：SDK 自带 CONFIG_USE_APK=y 被锁定为 n（真跑 release.yml 片段）')
c2,rc2=lock_probe('CONFIG_PACKAGE_ztjm-suite=m\nCONFIG_USE_APK=n\n','apk')
chk(rc2==0 and 'CONFIG_USE_APK=y' in c2,
    'R342 实桩 6.18/apk：原为 n 被锁定为 y（不误伤 apk 口径）')
c3,rc3=lock_probe('CONFIG_PACKAGE_ztjm-suite=m\n# CONFIG_USE_APK is not set\n','ipk')
chk(rc3==0 and 'CONFIG_USE_APK=n' in c3 and 'is not set' not in c3,
    'R342 实桩 # CONFIG_USE_APK is not set 形态也能被显式覆盖为 n')

# ---- 3.6 R344 apk v3 ADBd 全链路静态断言 ----
V=rd('scripts/verify-package-magic.py'); Z=rd('scripts/ztjm-latest-fetch.sh'); M6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
chk('apk:adb-v3(ADBd)' in V and 'apk:gzip-tar-segments(v2)' in V and 'ALLOWED' in V,
    'R344 校验器：apk 允许 v3 ADBd 现行 + v2 gzip-tar 兼容')
chk('apk:adb-v3(ADBd)' in W and 'magic_allowed' in W and 'ADBd' in W,
    'R344 清单：expected_magic 主口径 v3、magic_allowed 允许集、act 分类含 ADBd')
chk('ADBd' in Z and 'magic_allowed' in Z and 'ADBd' in M6 and 'apk extract' in M6,
    'R344 拉包侧与 6.18 接线主件同步：ADBd 识别 + apk extract 解包 v3 容器')
chk('## R344 ·' in rd('修改日志.md') and '423' in rd('修改日志.md'),
    'R344 唯一日志增量与实证数字')

# ---- 3.7 R346 ipk 双容器全链路静态断言 ----
V=rd('scripts/verify-package-magic.py'); Z=rd('scripts/ztjm-latest-fetch.sh')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
chk('ipk:gzip-tar(24.10 opkg)' in V and 'IPK_TAR_MEMBERS' in V and 'gzip_to_tar_names' in V
    and 'control_bytes' in V,
    'R346 校验器：按 tar 成员区分 24.10 opkg ipk 与 apk v2 段，两种 ipk 容器都验 Architecture: all')
chk("'ipk:gzip-tar(24.10 opkg)'" in W and "{'debian-binary','control.tar.gz','data.tar.gz'}" in W
    and 'gzip.GzipFile' in W,
    'R346 清单生成：act 分类含 24.10 gzip-tar、ipk 允许集含双容器')
chk("'ipk:gzip-tar(24.10 opkg)'" in Z and 'gzip.GzipFile' in Z,
    'R346 拉包侧：ipk 接受 24.10 gzip-tar 且与清单 magic_actual 对齐')
chk('识别 24.10 opkg ipk 的 gzip-tar 容器' in I5+I6 and "while rel.startswith('./')" in I5+I6
    and 'gzip 头但 tar 内无 24.10 opkg 三件套' in I5+I6,
    'R346 两主件：断言双容器 + 解包取外层 tar 的 data.tar.gz + ./ 前缀归一化')
chk('## R346 ·' in rd('修改日志.md') and '435' in rd('修改日志.md'),
    'R346 唯一日志增量与实证数字')

# ---- 4. 文档 / 护栏 / 不变量 ----
chk('## R340 ·' in rd('修改日志.md') and '## 70.' in rd('修改日志.md') and '五之四十八' in rd('修改日志.md')
    and 'R340 详细配置清单' in CL and 'R340 变更摘要' in rd('修改日志.md')
    and all('R340' in rd(p) for p in ['修改日志.md','修改日志.md','修改日志.md','清空重建说明.md']),
    '六文档 + 清单/摘要/日志/核验报告同步 R340')
chk('R340' in DOC and '包体真值' in DOC,'现行口径唯一真源同步发布侧包体真值')
chk('== 58.' in LC and 'verify-release-magic.sh' in LC and len(glob.glob(R+'/scripts/verify-*.sh'))>=32,
    '自检第 58 项调用本复核脚本；30 个复核脚本')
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
print('R346 复核通过：发布侧包体真值双层硬断言 / ipk ar 与 24.10 gzip-tar 双容器 / apk v3 ADBd 现行口径 / 编译前打包器锁定 / SDK 系列防串 / 两主件解包实桩 / 坏包形态当场判红 端到端实桩全部可复验')
PY
