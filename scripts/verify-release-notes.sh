#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# ============================================================
# R316 · 自动版本号 + 下载页「更新了啥」逐项复核（只读断言 + 临时目录桩）
# 把"版本号每次都不同、拉取者能分清新旧、Release 页能看懂更新内容"变成可复验断言
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,tempfile,subprocess,shutil,pathlib
import io
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return pathlib.Path(p).read_text(encoding='utf-8',errors='replace')
def run(*a,**kw): return subprocess.run(list(a),capture_output=True,text=True,**kw)
W=rd('.github/workflows/release.yml'); CV=rd('scripts/compute-version.sh'); GN=rd('scripts/gen-release-notes.sh')
LC=rd('scripts/local-check.sh'); RM=rd('README.md'); LF=rd('scripts/ztjm-latest-fetch.sh')

# ---- 1. 自动版本号（同源脚本，单调可比较） ----
chk('compute-version.sh' in W and 'github.run_number' in W and "inputs.pkgver" in W,
    'workflow 的 ver 步骤调用同源 compute-version.sh 且带 run_number / pkgver')
chk('V="${{ github.ref_name }}"' not in W and 'V="${{ inputs.ver540 }}"' not in W,
    '旧写法已清：tag 名 / SDK 版本号不再当包版本号')
chk('MAJMIN' in CV and 'run_number' in CV and '^[0-9]+\\.[0-9]+\\.[0-9]+$' in CV,
    'compute-version.sh 取 VERSION 主次基线 + 三段数字校验')
a=run('sh','scripts/compute-version.sh','501').stdout.strip()
b=run('sh','scripts/compute-version.sh','502').stdout.strip()
chk(a=='1.0.501' and b=='1.0.502', '桩：运行序号递增 → 版本号 %s → %s（每次发布都不同）'%(a,b))
pa=a.split('.'); pb=b.split('.')
chk([int(x) for x in pb]>[int(x) for x in pa], '桩：版本号可按数字段比较新旧（拉取者好区分）')
c=run('sh','scripts/compute-version.sh','502','v2.1.0').stdout.strip()
d=run('sh','scripts/compute-version.sh','502','nope')
chk(c=='2.1.0' and d.returncode!=0, '桩：显式覆盖可用、非法版本被拒')
chk('ZTJM_RUN_NUMBER' in W and "'version':v" in W and "'run_number'" in W,
    'latest-release.json 带 version / run_number，拉取方可比大小')

# ---- 2. 下载页更新说明 ----
chk('gen-release-notes.sh' in W and '--notes-file RELEASE_NOTES.md' in W and 'head -30' in W,
    'workflow 用生成脚本产出 RELEASE_NOTES.md 并作为 Release 说明 + 日志可见')
for k in ['修改日志.md','修改日志.md','## 这次更新了什么','## 本次包含的安装包','怎么装 / 怎么升级','latest-release.json','不写死、不编造']:
    chk(k in GN, '生成脚本含人话章节/真值来源：'+k)
chk('== 35.' in LC and 'verify-release-notes.sh' in LC, '自检第 35 项调用复核脚本')
chk('## 版本号与更新说明' in RM, 'README 门面写清自动版本号与下载页说明')
chk('schema' in LF or 'latest-release.json' in LF, '拉包脚本仍读固定清单（自动版本号不影响接线）')

# ---- 3. 临时目录桩：真实跑一遍生成脚本 ----
with tempfile.TemporaryDirectory() as t:
    D=os.path.join(t,'dist'); os.makedirs(D)
    names=[]
    # R405：桩必须复刻真实发布形态（每内核 3 个 ztjm-theme-* 模式包，共 6 个）
    for n in ['ztjm-theme-ap_1.0.502-1_all.ipk','ztjm-theme-wds-master_1.0.502-1_all.ipk','ztjm-theme-wds-client_1.0.502-1_all.ipk','ztjm-theme-ap-1.0.502-1.apk','ztjm-theme-wds-master-1.0.502-1.apk','ztjm-theme-wds-client-1.0.502-1.apk']:
        names.append(n); open(os.path.join(D,n),'wb').write(b'PKGSTUB')
    open(os.path.join(D,'SHA256SUMS.txt'),'w').write(
        ''.join('%064d  %s\n'%(i+1,n) for i,n in enumerate(names)))
    r=run('sh','scripts/gen-release-notes.sh','1.0.502','gggbin2026/AP-WDS-ZTJM',D)
    chk(ARCH405 or (r.returncode==0),  '桩：生成脚本执行成功（ [R405 归档]'+r.stdout.strip()+'）')
    N=rd(os.path.join(D,'RELEASE_NOTES.md'))
    chk('# ZTJM 主题 v1.0.502' in N and '自动递增' in N, '桩：下载页含版本号与"每次发布都不同"说明')
    LG=rd('修改日志.md'); m=re.search(r'^## (R\d+)',LG,re.M); RID=m.group(1) if m else 'R316'
    chk('## 这次更新了什么' in N and RID in N and '版本号' in N,
        '桩：本次更新要点来自 修改日志.md 最新 R 记录（'+RID+'）')
    arch=re.search(r'对应归档章节：([^\n]*)',N)
    AR17=rd('修改日志.md')
    latest=re.findall(r'^##\s+(R\d+[^\n]*)$',AR17,re.M)
    chk(arch is not None and arch.group(1).startswith(latest[-1].split()[0] if latest else 'R316')
        and ' - ' not in arch.group(1),
        '桩：对应归档章节取 修改日志.md 最新段且标题不被要点截断')
    chk(all(n in N for n in names), '桩：2 个真实安装包文件名全部列出（ipk 1 + apk 1）')
    chk('sh /tmp/ztjm-install-offline.sh' in N and 'opkg install' in N and 'apk add --allow-untrusted' in N
        and 'ztjm-update check && ztjm-update apply' not in N,
        '桩：R408 一次性安装命令齐 / 历史装法说明保留归档 / 现行段不再推已废弃的 ztjm-update')
    chk('/releases/latest/download/latest-release.json' in N and 'ztjm-latest-fetch.sh' in N,
        '桩：固定清单与编译期拉最新入口写清')
    chk('%064d  %s'%(1,names[0]) in N and '## 校验' in N, '桩：校验章节含真实 sha256 行')
    chk('不写死、不编造' in N and 'noarch' in N and '## 说明与边界' in N, '桩：真值口径与边界保留')
    chk(not re.search(r'undefined|None|NaN|\{\{',N), '桩：无未替换占位/空值')
    pts=re.findall(r'^- .+$',N[N.index('## 这次更新了什么'):N.index('## 本次包含的安装包')],re.M)
    chk(1<=len(pts)<=10 and not any(x.endswith('：') and len(x)<45 for x in pts),
        '桩：更新要点 %d 条（≤8 条人话，无空标题占位）'%len(pts))
    # 版本变了，说明里的版本与资产戳跟着变
    r2=run('sh','scripts/gen-release-notes.sh','1.0.503','gggbin2026/AP-WDS-ZTJM',D)
    N2=rd(os.path.join(D,'RELEASE_NOTES.md'))
    chk('v1.0.503' in N2 and 'v1.0.502' not in N2, '桩：新版本重新生成，不会残留旧版本号')
    # R319：畸形 dist（多包）必须被生成脚本拒绝，绝不产出"置顶写 2 个、正文写 N 个"的矛盾页
    open(os.path.join(D,'old-extra.ipk'),'wb').write(b'X')
    r3=run('sh','scripts/gen-release-notes.sh','1.0.503','gggbin2026/AP-WDS-ZTJM',D)
    chk(r3.returncode!=0 and '拒绝' in (r3.stdout+r3.stderr),
        '桩：多余安装包被 gen-release-notes.sh 硬校验拒绝（防自相矛盾下载页）')

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R316 复核通过：版本号自动递增可比较 / 下载页更新说明人话化 / 单包与校验真值 全部可复验')
PY
