#!/bin/sh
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
import os,re,sys,glob,json,hashlib,io,tarfile,gzip,tempfile,subprocess,shutil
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
LC=rd('scripts/local-check.sh'); DOC=rd('现行口径-R339.md'); CL=rd('R340-配置清单.md')

# ---- 1. release.yml 四处修复静态断言 ----
chk("case \"$K\" in" in W and "sdk54)  echo \"$V\" | grep -qE '/releases/24\\.10\\.'" in W
    and "sdk618) echo \"$V\" | grep -qE '/releases/25\\.12\\.'" in W,
    'prepare emit_out：5.4 必须 24.10 SDK / 6.18 必须 25.12 SDK（防 SDK 串到 apk 打包器）')
chk('*${{ env.SUITE_PKG }}*.${{ matrix.fmt }}' in W
    and 'python3 scripts/verify-package-magic.py "${{ matrix.fmt }}" "$OUT"/*."${{ matrix.fmt }}"' in W,
    '收集步：find 结尾锚定 .fmt + 拷完立刻读包体真值（发布侧第一层）')
chk('python3 scripts/verify-package-magic.py auto R266/dist/*.ipk R266/dist/*.apk' in W,
    '发布汇总：dist 1 ipk + 1 apk 再验一次字节（发布侧第二层，失败不发 Release）')
chk("act='missing'" in W and "assert act==exp" in W and "'magic_actual':act,'magic_ok':True" in W
    and 'manifest-magic' in W,
    'latest-release.json：magic_actual 从实际包体读出、与 expected_magic 不符即判红（清单不再说谎）')
chk('ipk(ar) 包' in I5+I6 and '前 16 字节 hex' in I5+I6 and 'file=' in I5+I6,
    '两主件解包失败诊断带前 16 字节 hex 与 file（下次一眼定位）')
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

T=tempfile.mkdtemp(prefix='ztjm-r340-magic-')
try:
    GOOD=T+'/ztjm-suite_1.0.34-r1_all.ipk'; open(GOOD,'wb').write(IPK)
    GOODA=T+'/ztjm-suite-1.0.34-r1.apk'; open(GOODA,'wb').write(APK)
    BAD=T+'/ztjm-suite_1.0.33-r1_all.ipk'; open(BAD,'wb').write(APK)   # 线上 run #12 坏包形态
    r=subprocess.run(['python3','scripts/verify-package-magic.py','ipk',GOOD],capture_output=True,text=True,cwd=R)
    chk(r.returncode==0 and '✅' in r.stdout and 'Architecture: all' in r.stdout,
        '实桩 正常 5.4 ar-ipk 通过（含 control 的 Architecture: all 真值）')
    r=subprocess.run(['python3','scripts/verify-package-magic.py','apk',GOODA],capture_output=True,text=True,cwd=R)
    chk(r.returncode==0 and '✅' in r.stdout,'实桩 正常 6.18 gzip-apk 通过')
    r=subprocess.run(['python3','scripts/verify-package-magic.py','ipk',BAD],capture_output=True,text=True,cwd=R)
    chk(r.returncode==1 and '::error::' in r.stdout and '前 64 字节 hex' in r.stdout
        and 'gzip/apk' in r.stdout and 'file:' in r.stdout
        and '拒绝把错格式包发上 Release' in r.stdout,
        '实桩 线上坏包形态（apk 内容叫 .ipk）被发布侧当场判红 + hex/file 诊断')
    r=subprocess.run(['python3','scripts/verify-package-magic.py','auto',GOOD,GOODA],capture_output=True,text=True,cwd=R)
    chk(r.returncode==0 and r.stdout.count('✅')==2,'实桩 dist 双包 auto 模式一次验过')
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
        env=dict(os.environ); env['ZTJM_RUN_NUMBER']='34'
        return subprocess.run(['python3','-','1.0.34','gggbin2026/AP-WDS-ZTJM'],
                              input=JSONPY,capture_output=True,text=True,cwd=dist,env=env)
    D=T+'/dist'; os.makedirs(D)
    for n,b in [('ztjm-suite_1.0.34-r1_all.ipk',IPK),('ztjm-suite-1.0.34-r1.apk',APK)]:
        open(D+'/'+n,'wb').write(b)
    open(D+'/SHA256SUMS.txt','w').write('')
    for lab,fmt,ks,pm,sdk in [('5.4-ipk','ipk','5.4','opkg','24.10.8'),('6.18-apk','apk','6.18','apk','25.12.6')]:
        open(D+'/buildinfo-%s.txt'%lab,'w').write(
            'label=%s\nfmt=%s\nkernel_series=%s\npackage_manager=%s\nsdk_url=https://downloads.openwrt.org/releases/%s/targets/x86/64/sdk.tar.zst\n'%(lab,fmt,ks,pm,sdk))
    r=run_jsonpy(D)
    chk(r.returncode==0 and 'manifest-magic' in r.stdout,
        '实桩 真跑 release.yml JSONPY：正常双包生成清单且打印 magic 真值')
    if os.path.isfile(D+'/latest-release.json'):
        j=json.load(open(D+'/latest-release.json',encoding='utf-8'))
        chk(j['formats']['ipk']['magic_actual']==j['formats']['ipk']['expected_magic']
            and j['formats']['apk']['magic_actual']==j['formats']['apk']['expected_magic']
            and j['formats']['ipk']['magic_ok'] is True,
            '实桩 清单 magic_actual == expected_magic（真值读自包体，非写死声明）')
    else: chk(False,'实桩 清单生成')
    # 坏包形态：把 ipk 换成 apk 内容，JSONPY 应 assert 判红
    open(D+'/ztjm-suite_1.0.34-r1_all.ipk','wb').write(APK)
    r=run_jsonpy(D)
    chk(r.returncode!=0 and 'R340 清单真值不符' in r.stderr+r.stdout,
        '实桩 坏包形态 → 清单生成段当场判红，不再生成说谎的 latest-release.json')
    # 真跑 PYFMT 段（第二层），正常双形态
    open(D+'/ztjm-suite_1.0.34-r1_all.ipk','wb').write(IPK)
    PYFMT=extract_w('PYFMT')
    r=subprocess.run(['python3','-'],input=PYFMT,capture_output=True,text=True,cwd=D)
    chk(r.returncode==0 and 'kernel-format' in r.stdout,
        '实桩 真跑 release.yml PYFMT 第二层（buildinfo↔扩展名↔SDK 系列）')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 4. 文档 / 护栏 / 不变量 ----
chk('## R340 ·' in rd('修改日志.md') and '## 70.' in rd('配置清单.md') and '五之四十八' in rd('核验报告.md')
    and 'R340 详细配置清单' in CL and 'R340 变更摘要' in rd('R340-变更摘要.md')
    and all('R340' in rd(p) for p in ['修改原则.md','交付标准说明.md','界面更新记录.md','清空重建说明.md']),
    '六文档 + 清单/摘要/日志/核验报告同步 R340')
chk('R340' in DOC and '包体真值' in DOC,'现行口径唯一真源同步发布侧包体真值')
chk('== 58.' in LC and 'verify-release-magic.sh' in LC and len(glob.glob(R+'/scripts/verify-*.sh'))==30,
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
print('R340 复核通过：发布侧包体真值双层硬断言 / SDK 系列防串 / 清单不说谎 / 线上坏包形态当场判红 端到端实桩全部可复验')
PY
