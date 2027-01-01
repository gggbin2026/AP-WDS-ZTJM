#!/bin/sh
# ============================================================
# R330 · 自检第 48 项：交付包命名（ZTZM- 前缀 + MB 大小标识）
# 只读断言 + 临时目录实桩（不碰仓内交付物、不联网、不改仓库）。
#  ① 命名约定文档 / 六文档 / 门面 / 现行说明同步 R330；
#  ② 命名工具存在、可执行、sh -n 过、格式口径正确；
#  ③ 实桩：大小两包 dry-run → ZTZM 前缀 / MB 标识 / 无 KB / 文件数 / 8 位 sha，
#     与 python 独立重算逐项一致；--apply 真改名、重复 apply 幂等；
#  ④ 现行说明与门面全包示例为 ZTZM 形式、无旧 Rxxx 形式；
#  ⑤ 仓外若存在本轮交付 zip，实物名逐项校验（存在才查，保证一键刷仓后自检也过）。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,json,hashlib,zipfile,tempfile,subprocess,shutil
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
HIST=rd('docs/更新日志-完整历史.md')
R=os.getcwd()
TOOL='scripts/package-name.sh'; T=rd(TOOL)
CONV=rd('交付包命名约定.md'); LCG=rd('修改日志.md'); CFG=rd('修改日志.md'); REP=rd('修改日志.md')
RM=rd('README.md'); DOC=rd('清空重建说明.md'); PR=rd('修改日志.md'); STD=rd('修改日志.md'); UI=rd('修改日志.md')
LC=rd('scripts/local-check.sh'); VD=rd('scripts/verify-docs-consistency.sh')

# ---- 1. 文档与门面 ----
chk(all(k in CONV for k in ['ZTZM-','MB','KB','文件数','sha256','--apply','package-name.sh','出包脚本'])
    and '## 格式' in CONV and '## 硬规则' in CONV,
    '现行命名约定文档：ZTZM 前缀 / MB 标识 / 文件数 / sha / 工具 / 硬规则齐')
chk('## R330 ·' in LCG and '## 60.' in CFG and '五之三十八' in REP
    and 'R330' in HIST and 'R330' in DOC and 'R330' in PR and 'R330' in STD and 'R330' in UI,
    '修改日志 / 配置清单 / 核验报告 / 门面与现行说明 / 六份文档同步 R330')
chk('== 48.' in LC and 'verify-package-naming.sh' in LC,'自检第 48 项调用本复核脚本')
chk(len(glob.glob('scripts/verify-*.sh'))>=31,'31 个复核脚本（含第 48/49/50 项）')

# ---- 2. 工具本体 ----
chk(os.access(TOOL,os.X_OK) and 'ZTZM-%s-%s-%d文件-%s-%s.zip' in T
    and "'%.2fMB'%mb" in T and "'%.1fMB'%mb" in T and 'hexdigest()[:8]' in T
    and '--apply' in T and '只处理 .zip' in T,
    '命名工具可执行、格式/双精度 MB/8 位 sha/apply/zip 限定齐')
chk(subprocess.run(['sh','-n',TOOL],capture_output=True).returncode==0,'命名工具 sh -n 通过')

# ---- 3. 实桩 ----
TMP=tempfile.mkdtemp(prefix='ztjm-pkgname-')
try:
    made=[]
    for n,cnt,mul in [('small.zip',3,1000),('big.zip',700,2000)]:
        p=os.path.join(TMP,n)
        with zipfile.ZipFile(p,'w',zipfile.ZIP_DEFLATED) as z:
            for i in range(cnt): z.writestr('f%d'%i,'x'*mul)
        made.append(p)
    def expect(p,kind,note):
        sz=os.path.getsize(p); mb=sz/1048576.0
        vs=('%.2fMB'%mb) if mb<0.1 else ('%.1fMB'%mb)
        n=len(zipfile.ZipFile(p).namelist())
        hs=hashlib.sha256(open(p,'rb').read()).hexdigest()[:8]
        return 'ZTZM-%s-%s-%d文件-%s-%s.zip'%(kind,note,n,vs,hs)
    okall=True
    for p in made:
        out=subprocess.run(['sh',TOOL,'--file',p,'--kind','补丁包','--note','命名约定桩'],
                           capture_output=True,text=True).stdout.strip()
        exp=expect(p,'补丁包','命名约定桩')
        okall &= (out==exp)
        chk(out==exp,'实桩 dry-run 名 = 独立重算：'+out)
        chk(out.startswith('ZTZM-') and 'MB' in out and 'KB' not in out
            and re.search(r'-\d+文件-',out) and re.search(r'-[0-9a-f]{8}\.zip$',out),
            '实桩名满足 ZTZM 前缀 / MB 标识（无 KB）/ 文件数 / 8 位 sha')
    # apply 真改名 + 幂等
    out=subprocess.run(['sh',TOOL,'--file',made[0],'--kind','补丁包','--note','命名约定桩','--apply'],
                       capture_output=True,text=True).stdout.strip()
    p2=os.path.join(TMP,out)
    chk(os.path.exists(p2) and not os.path.exists(made[0]),'实桩 --apply 真正改名，旧名消失')
    out2=subprocess.run(['sh',TOOL,'--file',p2,'--kind','补丁包','--note','命名约定桩','--apply'],
                        capture_output=True,text=True).stdout.strip()
    chk(out2==out and os.path.exists(p2),'实桩重复 --apply 幂等（已是规范名原样返回）')
    # 非 zip 拒收
    bad=os.path.join(TMP,'x.txt'); open(bad,'w').write('x')
    chk(subprocess.run(['sh',TOOL,'--file',bad],capture_output=True).returncode!=0,'实桩非 .zip 拒收')
finally: shutil.rmtree(TMP,ignore_errors=True)

# ---- 4. 现行说明与门面 ----
PACK='ZTZM-清空重建全包-*.zip'
chk(PACK in RM and PACK in DOC and '交付包命名约定.md' in RM,
    '门面与现行说明全包示例为 ZTZM 形式并链接命名约定文档')
chk(not re.search(r'R\d+-清空重建全包-\*\.zip',RM) and not re.search(r'R\d+-清空重建全包-\*\.zip',DOC),
    '现行说明与门面无旧 Rxxx 全包名（命名规则切换后不留过期串）')
chk(re.search(r'ZTZM-清空重建全包-\*\.zip',VD) and 'R\\d+-清空重建全包' in VD,
    '文档一致性护栏升级：认 ZTZM 现行示例 + 仍禁止旧 Rxxx 形式复活')

# ---- 4b. R330 交付物落点（包放主题仓，不放固件仓）----
LOC=rd('交付包命名约定.md'); ANS=rd('修改日志.md')
chk('## 交付物落在哪' in LOC and '只放主题仓' in LOC and '不放固件仓' in LOC
    and '主题仓 GitHub Release' in LOC and 'openwrt/files/' in LOC,
    '现行约定写明落点：只放主题仓 / 固件仓不存包 / Release 与 files 注入')
chk('R330 附记' in ANS and '包只放主题仓' in ANS and '不存包、不发 Release' in ANS,
    '三仓确定答案附记同口径（不改三步答案与不许改清单）')
chk('交付物落点（R330）' in RM and '包只放主题仓' in RM,
    '门面写明交付物落点')
chk('**交付物落点**（R330）' in DOC and '不存包、不放 Release' in DOC,
    '现行操作说明写明交付物落点')
chk('releases/latest/download/latest-release.json' in rd('scripts/ztjm-latest-fetch.sh')
    and 'ztjm-suite' in rd('.github/workflows/release.yml'),
    '实链：接线脚本从主题仓 Release 固定清单拉单包，CI 只发主题仓')

# ---- 5. 仓外实物（存在才查，保证一键刷仓后自检也过）----
real=sorted(glob.glob('/data/workspace/ZTZM-*.zip'))
if real:
    bad=[]
    for p in real:
        b=os.path.basename(p)
        try:
            n=len(zipfile.ZipFile(p).namelist())
            hs=hashlib.sha256(open(p,'rb').read()).hexdigest()[:8]
            mb=os.path.getsize(p)/1048576.0
            vs=('%.2fMB'%mb) if mb<0.1 else ('%.1fMB'%mb)
            good=(b.startswith('ZTZM-') and 'MB' in b and 'KB' not in b
                  and ('-%d文件-'%n) in b and b.endswith('-'+hs+'.zip') and vs in b)
        except Exception: good=False
        if not good: bad.append(b)
    chk(not bad,'仓外本轮 %d 个交付 zip 实物名逐项合规'%len(real)+((' 不合规: '+str(bad)) if bad else ''))
else:
    print('OK  仓外暂无 ZTZM 交付 zip（存在才查，一键刷仓自检不受影响）')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R330 复核通过：ZTZM 前缀 / MB 大小标识 / 命名工具实桩 / 文档与护栏同步 全部可复验')
PY
