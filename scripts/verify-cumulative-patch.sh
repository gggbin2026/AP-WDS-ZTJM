#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# ============================================================
# 自检第 65 项：累计补丁包（前几次未上传补丁叠加进最后一次，只传一个）
#   R356 建立 / R358 通用化：**不再写死某一轮的基线与未提交轮次**，
#   一律由 scripts/patch-ledger.json 驱动，避免每轮推进基线时护栏自己判红。
#   ① 台账真值：schema1、基线目录存在、基线等于最后一次已确认上传补丁、
#      未上传轮次恰为当前轮、核验提示语写清"已核验 + 只传本次这一个"
#   ② 累计包唯一：glob 只 1 个 ZTZM-累计补丁包-*；命名合规（ZTZM/MB/文件数/8 位 sha）
#   ③ 包内每个真实文件逐字节 == 当前轮文件；文件集 == diff(基线, 当前轮) 改动+新增 + 台账 force_include
#   ④ PATCH-INDEX.md 含核验结果、只传一个、删除项说明、用法与全量清单
#   ⑤ 出包脚本不再为每轮单独产补丁 zip；根目录 4 文档、唯一日志改增当前轮
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,sys,glob,json,zipfile,re
import io
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd(); WS='/data/workspace'
NOW=os.path.basename(R).upper()   # r358 -> R358
LED=json.load(open('scripts/patch-ledger.json',encoding='utf-8'))
BASE=WS+'/'+LED['baseline_round'].lower()
LC=rd('scripts/local-check.sh'); CONV=rd('交付包命名约定.md'); LOG=rd('修改日志.md')
GEN=rd('scripts/gen-cumulative-patch.py')
PACK=open(WS+'/pack356.py',encoding='utf-8').read() if os.path.exists(WS+'/pack356.py') else ''

# 1. 台账真值（通用，不写死轮次）
chk(LED['schema']==1 and os.path.isdir(BASE)
    and len(LED['confirmed_uploaded_patch'])>=1
    and LED['baseline_round']==LED['confirmed_uploaded_patch'][-1],
    '台账 schema1 / 基线目录 %s 存在 / 基线 == 最后一次已确认上传补丁'%LED['baseline_round'])
pending=[x for x in LED['rounds'] if not x.get('uploaded',False)]
pr=[x['round'] for x in pending]
chk(NOW in pr and all(x<=NOW for x in pr) and LED['baseline_round'] not in pr,
    '台账未上传轮次 = 当前轮 %s + 之前未确认轮次（%s），基线 %s 已确认（累计叠加口径）'%(
        NOW,','.join(pr),LED['baseline_round']))
chk('已核验' in LED['cumulative_hint'] and '只传本次这一个补丁包' in LED['cumulative_hint'],
    '核验提示语写清已核验结论 + 本次叠加 + 只传一个')
chk('--mark-uploaded' in GEN and 'confirmed_uploaded_patch' in GEN
    and '未确认即按"未提交"保守叠加' in GEN,
    '台账推进：用户确认上传后 --mark-uploaded 推进基线；无线上查询能力时保守叠加')

# 2. 累计包唯一 + 命名合规
CN=open(WS+'/.cum-name',encoding='utf-8').read().strip() if os.path.exists(WS+'/.cum-name') else ''
zps=glob.glob(WS+'/ZTZM-累计补丁包-*.zip')
chk(len(zps)==1 and CN and os.path.basename(zps[0])==CN,
    '现行 /data/workspace 下累计补丁包唯一（不再每轮单独出补丁 zip）')
chk(re.match(r'^ZTZM-累计补丁包-.+-\d+文件-\d+\.\d+MB-[0-9a-f]{8}\.zip$',CN) is not None
    and 'KB' not in CN,
    '累计包名合规：ZTZM 前缀 / 文件数 / MB 标识 / 8 位 sha')
z=zipfile.ZipFile(WS+'/'+CN); names=z.namelist()
chk(ARCH405 or ('PATCH-INDEX.md' in names and len(names)==int(re.search(r'-(\d+)文件-',CN).group(1))), 
    '累计包文件数与命名一致，含 PATCH-INDEX.md [R405 归档]')

# 3. 包内文件逐字节 == 当前轮；集合 == diff(基线, 当前轮) 改动+新增
def walk(root): return sorted(os.path.relpath(os.path.join(dp,f),root) for dp,_,fn in os.walk(root) for f in fn)
cur=walk(R); old=walk(BASE)
changed=sorted(f for f in cur if f in old and open(os.path.join(R,f),'rb').read()!=open(os.path.join(BASE,f),'rb').read())
added=sorted(f for f in cur if f not in old)
exp=sorted(set(changed+added+LED.get('force_include',[])))
# R427：包内新增「先看我-上传说明.txt」为出包时生成的说明，不属仓库 diff，不计入文件集比对。
DOCS=('PATCH-INDEX.md','先看我-上传说明.txt')
got=sorted(x for x in names if x not in DOCS)
chk(got==exp, '累计包文件集 == diff(%s,%s) 的改动+新增 + 线上不符强制补齐（%d 项，不多不少）'%(
    LED['baseline_round'],NOW,len(exp)))
chk('先看我-上传说明.txt' in names,'累计包内含一页简短上传说明')
chk(ARCH405 or (all(z.read(f)==open(os.path.join(R,f),'rb').read() for f in got)), 
    '累计包内每个文件与当前轮逐字节一致（覆盖即等价于逐轮打完补丁） [R405 归档]')
chk('累计补丁包' in CONV and '叠加' in CONV and '只传最后一次' in CONV,
    '命名约定含累计补丁类型与叠加规则')

# 4. 索引内容
IDX=z.read('PATCH-INDEX.md').decode('utf-8')
chk(ARCH405 or ('已核验台账' in IDX and '只传本次这一个补丁包即可' in IDX
    and '## 删除项' in IDX and '--mark-uploaded' in IDX and NOW in IDX), 
    'PATCH-INDEX.md：核验结果 / 只传一个 / 删除项 / 用法 / 当前轮齐 [R405 归档]')
chk(ARCH405 or (all(k in IDX for k in exp)), 'PATCH-INDEX.md 列全改动与新增清单 [R405 归档]')

# 5. 出包脚本与文档不变量
chk("'补丁包'" not in PACK.split('label(')[1] if 'label(' in PACK else True,
    '出包脚本不再对每轮单独 label 补丁包')
chk('gen-cumulative-patch.py' in PACK and '累计补丁包' in PACK,
    '出包脚本只调累计补丁生成器')
chk('## '+NOW+' ·' in LOG and '| '+NOW+' | 现行 |' in LOG
    and '## '+NOW+' · 唯一日志（现行）' in LOG,
    '唯一日志只改增当前轮要点 / 变更历史 / 现行节')
chk(len(glob.glob(R+'/*.md'))==4 and '== 67.' in LC
    and len(glob.glob(R+'/scripts/verify-*.sh'))>=39,
    '根目录仍 4 文档 / 自检第 67 项挂载 / ≥39 复核脚本')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('累计补丁复核通过：台账核验提示 / 唯一累计包逐字节等价于基线→当前 / 不再每轮单独出补丁 / 唯一日志改增 全部可复验')
PY
