#!/bin/sh
# 第 119 项：交付累计补丁包标签 = 唯一日志最新补记轮次（防「自称 R410、包名写 R405」回归）
python3 - <<'PY'
import os,sys,io,re,glob,zipfile
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd(); WS='/data/workspace'
LOG=rd('修改日志.md'); GEN=rd('scripts/gen-cumulative-patch.py')
# 1. 现行补记轮次 = 日志中最大 ## Rxxx
rs=re.findall(r'^## (R\d+)\b',LOG,re.M)
LATEST=max(rs,key=lambda x:int(x[1:])) if rs else ''
chk(LATEST!='','唯一日志可解析出最新补记轮次：%s'%LATEST)
chk('label_round' in GEN and '^## (R\\d+)' in GEN.replace("r'^## (R\\d+)\\b'","'^## (R\\d+)\\b'")
    or "r'^## (R\\d+)" in GEN,
    '生成器 label_round 从唯一日志抓最新 ## Rxxx 标题')
chk('round_now' in GEN and "'累计至'+label_round" in GEN,
    '生成器标签用 label_round，台账/基线轮次 round_now 不参与命名')
# 2. 唯一交付包标签一致
pkgs=glob.glob(WS+'/ZTZM-累计补丁包-*.zip')
chk(len(pkgs)==1,'当前只有一个累计补丁交付包：%d'%len(pkgs))
if pkgs:
    nm=os.path.basename(pkgs[0])
    m=re.search(r'累计至(R\d+)',nm)
    chk(m is not None and m.group(1)==LATEST,
        '交付包标签「累计至%s」= 现行补记 %s（不再停在基线目录名 R405）'%(m.group(1) if m else '?',LATEST))
    z=zipfile.ZipFile(pkgs[0]); idx=z.read('PATCH-INDEX.md').decode('utf-8')
    chk('# 累计补丁包 · %s'%LATEST in idx,'包内 PATCH-INDEX.md 标题轮次 = %s'%LATEST)
    chk('→ 当前轮：`%s`'%LATEST in idx and '编号口径' in idx,
        '包内口径写明 基线→当前轮 = %s 与三套编号互不套用'%LATEST)
    chk('label_round' not in idx and 'round_now' not in idx,
        '包内索引不泄漏生成器内部变量名')
    chk(len(z.namelist())>=190,'包内文件数 %d（含 PATCH-INDEX.md）'%len(z.namelist()))
    chk('累计至R405' not in nm,'交付包名不再残留 R405 旧标签')
    # 3. .cum-name 与实包一致
    cn=rd(WS+'/.cum-name').strip() if os.path.isfile(WS+'/.cum-name') else ''
    chk(cn==nm,'出包脚本记录的 .cum-name 与实际交付包一致')
# 4. 全仓无「现行包名是 R405」的活口径
chk('累计至R405' not in rd('README.md') and '累计至R405' not in rd('docs/三包分模式架构-现行口径.md'),
    'README / 现行总纲无「累计至R405」现行口径')
chk('【R410 编号口径消歧】' in rd('scripts/patch-ledger.json') or 'R410' in rd('scripts/patch-ledger.json'),
    '台账核验提示含 R410 编号口径消歧')
lc=rd('scripts/local-check.sh')
chk('verify-r410-cumulative-label.sh' in lc and '== 119.' in lc,'第 119 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R410 交付包标签复核通过：包名 / 包内索引 / .cum-name / 生成器 / 台账 全部对齐 %s'%LATEST)
PY
