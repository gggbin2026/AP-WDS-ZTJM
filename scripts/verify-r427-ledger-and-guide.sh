#!/bin/sh
# 第 136 项：R427 —— 未提交状态回归台账真值（不再残留 381）、包内一页简短介绍与 diff 一致
python3 - <<'PY'
import os,sys,io,re,json,glob,zipfile
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd(); WS='/data/workspace'
LED=json.load(open('scripts/patch-ledger.json',encoding='utf-8'))
GEN=rd('scripts/gen-cumulative-patch.py'); LOG=rd('修改日志.md'); RM=rd('README.md')
TOT=rd('docs/三包分模式架构-现行口径.md'); DOWN=rd('scripts/gen-release-notes.sh')
LC=rd('scripts/local-check.sh'); CUMV=rd('scripts/verify-cumulative-patch.sh')
LATEST=max(re.findall(r'^## (R\d+)\b',LOG,re.M),key=lambda x:int(x[1:]))

# ---- 1. 台账真值：R381 已确认、pending 为空、基线保守 ----
r381=next(x for x in LED['rounds'] if x['round']=='R381')
chk(r381['uploaded'] is True and '已提交' in r381['status'],'台账 R381 已由用户确认提交（不再 pending）')
NOW=os.path.basename(R).upper()
pending=[x for x in LED['rounds'] if not x.get('uploaded',False) and x['round']!=NOW]
chk(pending==[],'台账前轮未提交轮次为 0（真实未提交状态，实得 %s）'%[x['round'] for x in pending])
chk(LED['baseline_round']=='R357' and LED['baseline_round']==LED['confirmed_uploaded_patch'][-1],
    '基线 R357 保守保留且 == 最后一次已确认上传补丁')
chk('R381 累计包经用户' in LED['cumulative_hint'] and '前轮未提交轮次为 0' in LED['cumulative_hint'],
    '台账 hint 开头已消歧，不再写「R381 尚未单独提交」')
chk('【R427】' in LED['cumulative_hint'],'台账 hint 含 R427 段')

# ---- 2. 生成器：note 与核验文案反映真值 ----
chk("('累计至'+label_round+'前轮全已提交')" in GEN,'生成器 pending 为空时 note = 累计至<轮次>前轮全已提交')
chk('前轮未提交轮次为 0' in GEN and '已提交轮次不再在包名里单列' in GEN
    and '不能说成「只含本轮改动」' in GEN,'生成器核验文案准确（不再说只含本轮改动）')
chk('GUIDE=' in GEN and "zipfile.ZipInfo('先看我-上传说明.txt')" in GEN
    and 'z.writestr(zi,GUIDE.encode' in GEN,'生成器出包时自动写包内简短介绍')
for k in ['【这是什么】','【包含哪些】','【传哪些文件】','【传完做什么】','【注意】',
          'PATCH-INDEX.md','推 v*','两固件仓文件零改动','前轮未提交轮次：%d','基线 %s 保守保留']:
    chk(k in GEN,'介绍模板含：%s'%k)
chk('R427 未提交状态口径' in GEN,'包内索引口径段补 R427 说明')
chk("DOCS=('PATCH-INDEX.md','先看我-上传说明.txt')" in CUMV,
    '累计包护栏把两个说明文件排除出文件集比对')

# ---- 3. 唯一交付包：包名不再残留 381 / 未提交 ----
pkgs=glob.glob(WS+'/ZTZM-累计补丁包-*.zip')
chk(len(pkgs)==1,'当前只有一个累计补丁交付包')
if pkgs:
    nm=os.path.basename(pkgs[0]); z=zipfile.ZipFile(pkgs[0]); names=z.namelist()
    chk('累计至'+LATEST in nm,'包名标签 = 现行补记 %s'%LATEST)
    chk('累计至'+LATEST+'前轮全已提交' in nm,'包名 note = 前轮全已提交（真实未提交状态）')
    chk('381' not in nm and '未提交' not in nm.replace('前轮全已提交',''),
        '包名不再残留 381 与「未提交」历史标记')
    cn=rd(WS+'/.cum-name').strip(); chk(cn==nm,'.cum-name 与实际交付包一致')
    # 包内介绍内容
    chk('先看我-上传说明.txt' in names,'包内含一页简短介绍')
    g=z.read('先看我-上传说明.txt').decode('utf-8')
    chk('累计至'+LATEST in g and '基线 R357' in g,'介绍写明现行轮次与保守基线')
    for k in ['【这是什么】','【包含哪些】','【传哪些文件】','【传完做什么】','【注意】',
              '只传这一个 zip','按相对路径覆盖','推 v*','两固件仓文件零改动','前轮未提交轮次：0']:
        chk(k in g,'介绍含：%s'%k)
    chk(not re.search(r'undefined|None|NaN|\{\{',g),'介绍无未替换占位/空值')
    # 介绍数字与 diff 真值一致
    BASE=WS+'/'+LED['baseline_round'].lower()
    def walk(root): return sorted(os.path.relpath(os.path.join(dp,f),root) for dp,_,fn in os.walk(root) for f in fn)
    cur=walk(R); old=walk(BASE)
    ch=[f for f in cur if f in old and open(os.path.join(R,f),'rb').read()!=open(os.path.join(BASE,f),'rb').read()]
    ad=[f for f in cur if f not in old]
    fo=[f for f in LED.get('force_include',[]) if os.path.isfile(os.path.join(R,f))]
    m=re.search(r'改动 (\d+) 个文件',g); m2=re.search(r'新增 (\d+) 个文件',g)
    m3=re.search(r'强制补齐 (\d+) 个',g); m4=re.search(r'共 (\d+) 项',g)
    chk(m and int(m.group(1))==len(ch),'介绍改动数 == diff 真值 %d'%len(ch))
    chk(m2 and int(m2.group(1))==len(ad),'介绍新增数 == diff 真值 %d'%len(ad))
    chk(m3 and int(m3.group(1))==len(fo),'介绍强制补齐数 == 台账真值 %d'%len(fo))
    chk(m4 and int(m4.group(1))==len(names),'介绍总项数 == 包内实际条目数 %d'%len(names))
    exp=sorted(set(ch+ad+fo)); got=sorted(x for x in names if x not in ('PATCH-INDEX.md','先看我-上传说明.txt'))
    chk(got==exp,'包内文件集 == diff+强制补齐（排除两个说明文件）')
    # 索引核验文案
    idx=z.read('PATCH-INDEX.md').decode('utf-8')
    chk('前轮未提交轮次为 0' in idx and '已提交轮次不再在包名里单列' in idx,
        '包内索引核验结果准确')
    chk('只含 %s 改动'%LATEST not in idx,'包内索引不再说「只含本轮改动」')
    chk('R427 未提交状态口径' in idx,'包内索引含 R427 口径段')

# ---- 4. 全仓消歧 ----
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('唯一日志',LOG),('现行总纲',TOT),('台账',LED.__str__()),('完整历轮',HIST)]:
    chk('R427' in s,'%s 同步 R427 口径'%nm)
chk('verify-r427-ledger-and-guide.sh' in LC and '== 136.' in LC,'第 136 项已挂 local-check')

print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R427 复核通过：台账 R381 已提交 / 包名反映真实未提交状态 / 包内一页介绍与 diff 一致 / 全仓消歧')
PY
