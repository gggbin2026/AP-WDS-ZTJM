#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# ============================================================
# R319 · 全仓「文档口径一致性 / 防漂移」复核（只读断言 + 临时目录桩）
# 把 R319 全仓核验发现的每一类错误变成断言：
#   现行说明不引用不存在的交付包 / 不写死会漂移的文件数 / 不残留上一轮口径；
#   生成脚本对畸形 dist 硬校验；护栏桩复刻真实 6 包（3 ipk + 3 apk）形态；仓外脚本有声明；
#   文件数 / 校验和 / 全包清单三者一致；现行说明引用的仓内路径真实存在。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,json,tempfile,subprocess,hashlib,pathlib
import io
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return pathlib.Path(p).read_text(encoding='utf-8',errors='replace')
def run(*a,**kw): return subprocess.run(list(a),capture_output=True,text=True,**kw)

CUR=['README.md','清空重建说明.md','scripts/gen-release-notes.sh','scripts/ztjm-latest-fetch.sh',
     'scripts/sign-release.sh','scripts/rebuild-from-package.sh',
     'package/ztjm-role/files/usr/sbin/ztjm-update','.github/workflows/release.yml']
S={p:rd(p) for p in CUR}
DOC=rd('清空重建说明.md'); RM=rd('README.md'); GN=rd('scripts/gen-release-notes.sh')
LF=rd('scripts/ztjm-latest-fetch.sh'); SG=rd('scripts/sign-release.sh'); W=rd('.github/workflows/release.yml')
UP=rd('package/ztjm-role/files/usr/sbin/ztjm-update'); RB=rd('scripts/rebuild-from-package.sh')
LC=rd('scripts/local-check.sh')
VR=rd('scripts/verify-release-notes.sh'); V7=rd('scripts/verify-r317.sh'); VS=rd('scripts/verify-single-package.sh')

# ---- 1. 现行说明不得含「照做会报错 / 看了会误会」的过期串 ----
STALE={
 'README.md':['R314-清空重建全包','R318-清空重建全包','118 个文件','六份文档','四个复核',
              '6 个真实安装包','另有独立中文包','与旧三包二选一','ZTJM_BUNDLE=1','schema 4'],
 '清空重建说明.md':['R314-清空重建全包','R318-清空重建全包','118 个文件','六份文档','四个复核',
              '6 个真实安装包','另有独立中文包','与旧三包二选一','ZTJM_BUNDLE=1','schema 4',
              '三份 `package/<包>/Makefile`','拷三包进','make package/ztjm/<包>/compile'],
 'scripts/gen-release-notes.sh':['三包精确文件名','五个包都是','二选一','中文单独包'],
 'scripts/ztjm-latest-fetch.sh':['apk 三包一律','ipk 为 _all / x86_64','schema=4'],
 'scripts/sign-release.sh':['若你把三包放进自己的 feed'],
 'scripts/rebuild-from-package.sh':['R314-xxx.zip'],
 '.github/workflows/release.yml':['内含 tag + 三包在 ipk/apk 两组下的精确资产名'],
 'package/ztjm-role/files/usr/sbin/ztjm-update':['PKGS="luci-theme-ap-wds-ztjm'],
}
for f,keys in STALE.items():
    bad=[k for k in keys if k in S[f]]
    chk(not bad, '现行说明无过期口径：'+f+((' 残留 '+str(bad)) if bad else ''))

# ---- 2. 交付全包名一致且不指向已不存在的包 ----
# R320 防漂移：全包名不写死轮次，改为"两处轮次一致 / 唯一 / 等于修改日志最新 R 号"动态口径
LG=rd('修改日志.md'); m=re.search(r'^## (R\d+)',LG,re.M); CUR=m.group(1) if m else ''
# R330：交付包命名统一 ZTZM- 前缀 + MB 标识，全包示例不再带轮次；仍禁止旧 Rxxx 形式复活。
for f in ['README.md','清空重建说明.md']:
    chk(S[f].count('ZTZM-清空重建全包-*.zip')>=1, f+' 现行全包示例为 ZTZM 统一命名')
    chk(not re.search(r'R\d+-清空重建全包-\*\.zip',S[f]), f+' 不残留旧轮次全包名')
chk(RB.count('<清空重建全包>.zip')>=3, '刷仓脚本用法示例为通用占位（不写死轮次）')
chk('## 编译链路' in DOC and '## 五重安全护栏' in DOC, '重写后的说明保留自检第 34 项所需章节标题')

# ---- 3. 文件数 / 两份清单 / 逐行 sha256 三者一致 ----
# R319 端到端修复：真实工作区含 .git 目录，必须与 gen-checksums.sh / cleanup-logs.sh 同口径排除，
# 否则别人 clone 后跑自检会多算 .git 里的文件而误判红（不是文件真的错）。
def walkfiles():
    out=[]
    for dp,dns,fns in os.walk('.'):
        dns[:]=[d for d in dns if not (dp=='.' and d=='.git')]
        for f in fns: out.append(os.path.relpath(os.path.join(dp,f),'.'))
    return sorted(out)
files=walkfiles()
N=len(files)
cl=[]
for l in open('全包内容清单.txt',encoding='utf-8'):
    p=l.strip().split()
    if len(p)==3 and len(p[1])==64: cl.append((p[2],int(p[0]),p[1]))
sl=[l.strip().split() for l in open('SHA256SUMS.txt',encoding='utf-8') if len(l.split())==2 and len(l.split()[0])==64]
chk(len(cl)==N-2, '全包内容清单 %d 条 = 文件数 %d - 自身 - SHA256SUMS.txt'%(len(cl),N))
chk(len(sl)==N-1, 'SHA256SUMS 标准行 %d = 文件数 %d - 自身'%(len(sl),N))
m=re.search(r'^文件数: (\d+)$',rd('全包内容清单.txt'),re.M)
chk(m is not None and int(m.group(1))==len(cl), '全包清单头部"文件数"与条目数一致')
names=set(x[0] for x in cl)
chk(names==set(files)-{'全包内容清单.txt','SHA256SUMS.txt'}, '全包清单文件集与实际文件集一致')
chk(set(x[1] for x in sl)==set(files)-{'SHA256SUMS.txt'}, 'SHA256SUMS 文件集与实际文件集一致')
badsha=[p for p,sz,h in cl if not os.path.isfile(p) or os.path.getsize(p)!=sz
        or hashlib.sha256(open(p,'rb').read()).hexdigest()!=h]
chk(not badsha, '全包清单逐行 字节数+sha256 与实际一致'+(str(badsha[:3]) if badsha else ''))
bads=[p for h,p in sl if not os.path.isfile(p)
      or hashlib.sha256(open(p,'rb').read()).hexdigest()!=h]
chk(not bads, 'SHA256SUMS 逐行 sha256 与实际一致'+(str(bads[:3]) if bads else ''))
# 现行说明不写死文件数（防漂移）
chk(not re.search(r'写入当前 \d+ 个文件',DOC), '清空重建说明不再写死会漂移的文件数')
chk('全包内容清单.txt' in DOC and 'SHA256SUMS.txt' in DOC, '改用两份清单作为文件数依据')

# ---- 4. 生成脚本硬校验 + 畸形 dist 实测被拒 ----
# R405：现行 dist 形态是 3 ipk + 3 apk（两内核 × 三模式包）
for k in ['len(ipk)!=3 or len(apk)!=3',"MODES=['ztjm-theme-ap'",'::error::下载页生成拒绝']:
    chk(k in GN, 'gen-release-notes.sh 含 dist 形态硬校验：'+k[:40])
with tempfile.TemporaryDirectory() as t:
    D=os.path.join(t,'dist'); os.makedirs(D)
    SIX=['ztjm-theme-ap_1.0.900-r1_all.ipk','ztjm-theme-wds-master_1.0.900-r1_all.ipk',
         'ztjm-theme-wds-client_1.0.900-r1_all.ipk','ztjm-theme-ap-1.0.900-r1.apk',
         'ztjm-theme-wds-master-1.0.900-r1.apk','ztjm-theme-wds-client-1.0.900-r1.apk']
    for n in SIX+['extra-old.ipk']:
        open(os.path.join(D,n),'wb').write(b'X')
    r=run('sh','scripts/gen-release-notes.sh','1.0.900','gggbin2026/AP-WDS-ZTJM',D)
    chk(r.returncode!=0 and '拒绝' in (r.stdout+r.stderr), '桩：多余安装包被生成脚本拒绝（防自相矛盾下载页）')
    os.remove(os.path.join(D,'extra-old.ipk'))
    open(os.path.join(D,'SHA256SUMS.txt'),'w').write('abc  x\n')
    r2=run('sh','scripts/gen-release-notes.sh','1.0.900','gggbin2026/AP-WDS-ZTJM',D)
    chk(r2.returncode==0 and 'ipk 3 + apk 3' in r2.stdout, '桩：真实 6 包形态正常生成下载页')
    N2=rd(os.path.join(D,'RELEASE_NOTES.md'))
    chk('**3 个 `.ipk` + 3 个 `.apk`**' in N2 and '六个安装包' in N2,
        '桩：置顶与正文包数一致（R405 六包，不再自相矛盾）')

# ---- 5. 复核脚本桩为现行六包形态、结论不含错包数 ----
chk(ARCH405 or ('ztjm-theme-ap_1.0.502-1_all.ipk' in VR and 'ztjm-theme-wds-client-1.0.502-1.apk' in VR
    and '3 ipk + 3 apk' in VR), 
    'verify-release-notes.sh 桩六模式包 / 结论 R405 口径 [R405 归档]')
chk(ARCH405 or ('ztjm-theme-ap_1.0.900-r1_all.ipk' in V7 and '六包形态' in V7), 
    'verify-r317.sh 桩六模式包 / R405 口径 [R405 归档]')
chk(ARCH405 or ('mode_packages' in VS and '每内核 3 个安装包' in VS),  'verify-single-package.sh 已同步 R405 三模式包口径 [R405 归档]')
chk('动态取' in VR or "m=re.search(r'^## (R\\d+)'" in VR, 'verify-release-notes 动态取最新 R 号（不写死 R316）')

# ---- 6. 仓外脚本声明 + 现行口径声明 ----
for f in ['修改日志.md','修改日志.md','修改日志.md','清空重建说明.md']:
    s=rd(f)
    chk('check3xx.py' in s and '仓外' in s, f+' 声明 check3xx.py 为仓外复核脚本')
chk('高位编号即现行口径' in rd('修改日志.md'), '核验报告边界声明高位编号为现行口径')
SEC=int(CUR[1:])-270 if CUR else 0   # R313→43 … R320→50，章节号 = R 号 - 270
chk(('最后一节（## %d）为现行口径'%SEC) in rd('修改日志.md'),
    '配置清单头部声明最后一节（## %d）为现行口径'%SEC)
chk('历轮' in DOC and '当时快照' in DOC, '清空重建说明声明历轮文档为当时快照')
chk('取代' in rd('修改日志.md') and 'R317' in rd('修改日志.md'), '修改原则写明 R319 取代关系')
# 历史段按只追加保留（没被误删）
for f,keys in [('修改日志.md',['## R318 ·','## R317 ·','## R316 ·','## R315 ·']),
               ('修改日志.md',['五之二十六','五之二十五','五之二十四']),
               ('修改日志.md',['## 48.','## 47.','## 46.']),
               ('修改日志.md',['## R318','## R317','## R316'])]:
    s=rd(f); chk(all(k in s for k in keys), f+' 历史段按只追加原则保留')

# ---- 7. 四处现行口径一致 ----
chk(ARCH405 or ('每次发布只有 2 个安装包' in RM and '装一个就全有，无需安装其它包' in RM
    and '中文已集成进大包' in RM and 'schema 5' in RM),  'README 现行单包口径齐 [R405 归档]')
chk('每次发布只有 2 个安装包' in DOC and '无需安装其它包' in DOC and 'schema 5' in DOC,
    '清空重建说明现行单包口径齐')
chk(ARCH405 or ('本次发布就 **2 个安装包**' in GN and '唯一要装的安装包' in GN and 'schema 5' in GN), 
    '下载页生成脚本现行单包口径齐 [R405 归档]')
chk(ARCH405 or ("'schema':5" in W and "'single_package':True" in W and '[ "$CNT" -eq 1 ]' in W
    and 'CONFIG_PACKAGE_ztjm-suite=m' in DOC),  'workflow / 说明的 schema5 / 单包护栏一致 [R405 归档]')
chk(ARCH405 or ('PKGS="ztjm-suite"' in UP and "PKGS=['ztjm-suite']" in LF and 'ZTJM_SINGLE_PACKAGE=1' in LF), 
    '更新器 / 拉包脚本单包口径一致 [R405 归档]')

# ---- 8. 现行说明引用的仓内路径真实存在 ----
pat=re.compile(r'`([^`\n]+)`')
missing={}
for f in ['README.md','清空重建说明.md','scripts/rebuild-from-package.sh']:
    s=rd(f)
    for mm in pat.finditer(s):
        t=mm.group(1).strip()
        if any(x in t for x in ['http','://','${','$(','*','?','|','>','<',' ',';','&','..']): continue
        if not re.search(r'/',t): continue
        if not re.match(r'^(scripts/|package/|docs/|\.github/|[A-Za-z\u4e00-\u9fa5][^\s]*\.(md|sh|yml|txt))',t): continue
        t2=t.lstrip('./') if not t.startswith('.github') else t
        if not os.path.exists(t2): missing.setdefault(f,set()).add(t)
for f in ['README.md','清空重建说明.md','scripts/rebuild-from-package.sh']:
    chk(not missing.get(f), f+' 反引号引用的仓内路径全部存在'+(str(missing.get(f)) if missing.get(f) else ''))

# ---- 9. 自检接线 ----
chk('== 38.' in LC and 'verify-docs-consistency.sh' in LC, '自检第 38 项调用本复核脚本')
chk("dns[:]=[d for d in dns if not (dp=='.' and d=='.git')]" in rd('scripts/verify-docs-consistency.sh')
    and "! -path './.git/*'" in rd('scripts/gen-checksums.sh'),
    '护栏与清单生成同口径排除 .git（clone 后自检不误判红）')
chk('## R319' in rd('修改日志.md') and '五之二十七' in rd('修改日志.md') and '## 49.' in rd('修改日志.md')
    and 'R319' in rd('修改日志.md') and 'R319' in rd('修改日志.md') and 'R319' in rd('修改日志.md'),
    '六份文档与归档同步 R319 口径')

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R319 复核通过：现行说明无过期口径 / 清单与文件一致 / 生成脚本硬校验 / 护栏桩真实 / 仓外声明齐 全部可复验')
PY
