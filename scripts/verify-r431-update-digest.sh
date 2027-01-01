#!/bin/sh
# 第 140 项：R431 —— 主页面/下载页只列最近两次更新，完整历轮单独归档随包更新
python3 - <<'PY'
import os,sys,io,re,json,zipfile,glob,tempfile,subprocess,shutil,pathlib
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R='.'
RM=rd('README.md'); LOG=rd('修改日志.md'); DG=rd('docs/更新快报.md')
HIST=rd('docs/更新日志-完整历史.md'); GN=rd('scripts/gen-release-notes.sh')
GEN=rd('scripts/gen-update-digest.py'); CUM=rd('scripts/gen-cumulative-patch.py')
CS=rd('scripts/gen-checksums.sh'); TOT=rd('docs/三包分模式架构-现行口径.md')
LED=rd('scripts/patch-ledger.json'); LC=rd('scripts/local-check.sh')

# ---- 1. 主页面：只有一个快报区块、恰好两轮、== 唯一日志最新两轮 ----
B='<!-- UPDATE-DIGEST:BEGIN -->'; E='<!-- UPDATE-DIGEST:END -->'
chk(RM.count(B)==1 and RM.count(E)==1,'README 快报区块标记唯一')
blk=RM[RM.index(B):RM.index(E)+len(E)]
rounds=re.findall(r'^- \*\*(本次|上一次) (R\d+) ·',blk,re.M)
chk([x[0] for x in rounds]==['本次','上一次'] and len(rounds)==2,
    'README 只列「本次 + 上一次」两轮，无第三轮')
heads=re.findall(r'^## (R\d+)\b',LOG,re.M)
latest=sorted(set(heads),key=lambda x:-int(x[1:]))[:2]
chk([x[1] for x in rounds]==latest,'README 两轮编号 == 唯一日志最新两轮 %s'%latest)
ids=re.findall(r'\bR4\d\d\b',blk)
chk(len(blk)<2200,'主页面快报区块短小（%d 字节），不再堆历轮长文'%len(blk))
# 旧历轮长串已移出显示面
chk('全仓真值审计（R430）**' not in RM.split('> [!IMPORTANT]')[0]
    and '双内核交叉核验（R429）**' not in RM.split('> [!IMPORTANT]')[0],
    'README 顶部不再堆 R430/R429 等历轮长条目')
chk('docs/更新日志-完整历史.md' in blk,'主页面给出完整历轮单独文件入口')

# ---- 2. 快报 = README 区块；完整历史覆盖全部轮次 ----
dl=re.findall(r'^- \*\*(本次|上一次) (R\d+) ·([^*]*)\*\*：([^\n]+)',DG,re.M)
chk([x[1] for x in dl]==[x[1] for x in rounds],'docs/更新快报.md 与 README 区块两轮一致')
hist_ids=set(re.findall(r'^- \*\*(R\d+) ·',HIST,re.M))
chk(set(heads).issubset(hist_ids),'完整历轮文件覆盖唯一日志全部 %d 个轮次'%len(set(heads)))
chk('每次出累计包时刷新并随包交付' in HIST and '修改日志.md' in HIST,'完整历史写明随包刷新与逐行日志入口')

# ---- 3. 下载页生成器：删历轮长表、两节更新 ----
chk('全仓真值审计（R430）** |' not in GN and '双内核交叉核验（R429）** |' not in GN,
    '下载页「重要的事」表不再堆 24 行历轮长文')
chk('### 本次更新' in GN and '### 上一次更新' in GN and 'docs/更新快报.md' in GN,
    '下载页生成两节，真值源为更新快报')
chk('## 这次更新了什么' in GN and '不写死、不编造' in GN,'R316 人话章节与真值口径仍在')
# 真跑下载页桩
t=tempfile.mkdtemp(prefix='ztjm-r431-'); D=t+'/dist'; os.makedirs(D)
names=['ztjm-theme-ap_1.0.502-1_all.ipk','ztjm-theme-wds-master_1.0.502-1_all.ipk',
       'ztjm-theme-wds-client_1.0.502-1_all.ipk','ztjm-theme-ap-1.0.502-1.apk',
       'ztjm-theme-wds-master-1.0.502-1.apk','ztjm-theme-wds-client-1.0.502-1.apk']
for n in names: io.open(D+'/'+n,'w').write('PKGSTUB')
io.open(D+'/SHA256SUMS.txt','w').write('x\n')
r=subprocess.run(['sh','scripts/gen-release-notes.sh','1.0.502','gggbin2026/AP-WDS-ZTJM',D],capture_output=True,text=True)
N=rd(D+'/RELEASE_NOTES.md')
seg=N[N.index('## 这次更新了什么'):N.index('## 本次包含的安装包')]
chk(r.returncode==0 and seg.count('### 本次更新')==1 and seg.count('### 上一次更新')==1,
    '真桩：下载页只有本次/上一次两节')
chk(latest[0] in seg and latest[1] in seg and '修复了什么' in seg,
    '真桩：两节各写「修复了什么」且编号正确')
chk(len(seg)<900 and not re.search(r'^\| \*\*.*R4\d\d',seg,re.M),'真桩：更新段言简意赅，无历轮表格')
chk('对应归档章节：' in seg,'R316 归档章节锚点仍在（护栏兼容）')
shutil.rmtree(t,ignore_errors=True)

# ---- 4. 每次出包都刷新、随包交付 ----
chk('gen-update-digest.py' in CS and 'gen-update-digest.py' in CUM,
    '清单与累计包出包前都调用生成器（每次更新都刷新）')
zips=sorted(glob.glob('/data/workspace/ZTZM-累计补丁包-*.zip'),key=os.path.getmtime)
if zips:
    z=zipfile.ZipFile(zips[-1]); ns=z.namelist()
    chk('docs/更新快报.md' in ns and 'docs/更新日志-完整历史.md' in ns,
        '最新累计包内包含快报与完整历轮（随包交付）')
    chk('scripts/gen-update-digest.py' in ns,'累计包内含快报生成器（下次可自动刷新）')
else: chk(False,'未找到累计包')

# ---- 5. 全仓消歧 ----
for nm,s in [('唯一日志',LOG),('现行总纲',TOT),('台账',LED),('完整历轮',HIST)]:
    chk('R431' in s,'%s 同步 R431 口径'%nm)
chk('verify-r431-update-digest.sh' in LC and '== 140.' in LC,'第 140 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R431 复核通过：主页面/下载页只列最近两次更新 / 完整历轮单独归档随包更新 / 每次出包自动刷新')
PY
