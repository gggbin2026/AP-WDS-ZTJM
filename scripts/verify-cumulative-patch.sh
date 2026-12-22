#!/bin/sh
# ============================================================
# 自检第 65 项：R356 累计补丁包（前几次未上传补丁叠加进最后一次，只传一个）
#   ① 台账 patch-ledger.json 真值：基线 R353、未提交轮次 R354/R355、确认上传由 --mark-uploaded 推进
#   ② 核验提示语：明确"前两个补丁包尚未提交 / 本次已叠加 / 只传本次这一个"
#   ③ 累计包唯一：glob 只 1 个 ZTZM-累计补丁包-*；命名合规（ZTZM/MB/文件数/8 位 sha）
#   ④ 包内每个真实文件逐字节 == 当前轮文件；文件集 == diff(基线, 当前轮) 改动+新增，不多不少
#   ⑤ PATCH-INDEX.md 含核验结果、未提交轮次、删除项说明、用法
#   ⑥ 出包脚本不再为每轮单独产补丁 zip；根目录 4 文档、唯一日志改增 R356
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,sys,glob,json,hashlib,zipfile,re,subprocess
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd(); WS='/data/workspace'; BASE=WS+'/r353'
LED=json.load(open('scripts/patch-ledger.json',encoding='utf-8'))
LC=rd('scripts/local-check.sh'); CONV=rd('交付包命名约定.md'); LOG=rd('修改日志.md')
GEN=rd('scripts/gen-cumulative-patch.py'); PACK=open(WS+'/pack356.py',encoding='utf-8').read() if os.path.exists(WS+'/pack356.py') else ''

# 1. 台账真值
chk(LED['schema']==1 and LED['baseline_round']=='R353'
    and LED['confirmed_uploaded_patch']==[] and 'R355' in LED['confirmed_uploaded_full'],
    'R357 台账：基线 R353（最后已上传全包）/ 补丁包上传确认空 / 全包 R355 已传')
pending=[x for x in LED['rounds'] if not x.get('uploaded',False) and x['status']=='未提交']
chk([x['round'] for x in pending]==['R354','R355','R356'] and len(pending)==3,
    'R357 台账：前三个补丁包 R354 / R355 / R356 累计包状态=未提交')
chk('前三个补丁包（R354、R355、R356 累计）尚未提交' in LED['cumulative_hint']
    and '只传本次这一个补丁包' in LED['cumulative_hint'],
    'R357 核验提示语写清前三个未提交 + 本次叠加 + 只传一个')
chk('--mark-uploaded' in GEN and 'confirmed_uploaded_patch' in GEN
    and '未确认即按"未提交"保守叠加' in GEN,
    'R357 台账推进：用户确认上传后 --mark-uploaded 推进基线；无线上查询能力时保守叠加')

# 2. 累计包唯一 + 命名合规
CN=open(WS+'/.cum-name',encoding='utf-8').read().strip() if os.path.exists(WS+'/.cum-name') else ''
zps=glob.glob(WS+'/ZTZM-累计补丁包-*.zip')
chk(len(zps)==1 and CN and os.path.basename(zps[0])==CN,
    'R357 /data/workspace 下累计补丁包唯一（不再每轮单独出补丁 zip）')
chk(re.match(r'^ZTZM-累计补丁包-.+-\d+文件-\d+\.\d+MB-[0-9a-f]{8}\.zip$',CN) is not None
    and 'KB' not in CN,
    'R357 累计包名合规：ZTZM 前缀 / 文件数 / MB 标识 / 8 位 sha')
z=zipfile.ZipFile(WS+'/'+CN); names=z.namelist()
chk('PATCH-INDEX.md' in names and len(names)==int(re.search(r'-(\d+)文件-',CN).group(1)),
    'R357 累计包文件数与命名一致，含 PATCH-INDEX.md')

# 3. 包内文件逐字节 == 当前轮；集合 == diff(基线, 当前轮) 改动+新增
def walk(root): return sorted(os.path.relpath(os.path.join(dp,f),root) for dp,_,fn in os.walk(root) for f in fn)
cur=walk(R); old=walk(BASE)
changed=sorted(f for f in cur if f in old and open(os.path.join(R,f),'rb').read()!=open(os.path.join(BASE,f),'rb').read())
added=sorted(f for f in cur if f not in old)
exp=sorted(changed+added)
got=sorted(x for x in names if x!='PATCH-INDEX.md')
chk(got==exp, 'R357 累计包文件集 == diff(R353,R357) 的改动+新增（%d+%d=%d，不多不少）'%(len(changed),len(added),len(exp)))
chk(all(z.read(f)==open(os.path.join(R,f),'rb').read() for f in got),
    'R357 累计包内每个文件与当前轮逐字节一致（覆盖即等价于逐轮打完补丁）')
chk('累计补丁包' in CONV and '叠加' in CONV and '只传最后一次' in CONV,
    'R357 命名约定补累计补丁类型与叠加规则')

# 4. 索引内容
IDX=z.read('PATCH-INDEX.md').decode('utf-8')
chk('前三个补丁包（R354、R355、R356 累计）尚未提交' in IDX and '已核验台账' in IDX
    and 'R354、R355、R356 共 3 个补丁包未提交' in IDX
    and '只传本次这一个补丁包即可' in IDX
    and '## 删除项' in IDX and '--mark-uploaded' in IDX,
    'R357 PATCH-INDEX.md：核验结果 / 未提交轮次 / 只传一个 / 删除项 / 用法齐')
chk(all(k in IDX for k in changed+added),
    'R357 PATCH-INDEX.md 列全改动与新增清单')

# 5. 出包脚本与文档不变量
chk("'补丁包'" not in PACK.split('label(')[1] if 'label(' in PACK else True,
    'R357 出包脚本不再对每轮单独 label 补丁包')
chk('gen-cumulative-patch.py' in PACK and '累计补丁包' in PACK,
    'R357 出包脚本只调累计补丁生成器')
chk('## R357 · 2026-12-21' in LOG and '| R357 | 现行 |' in LOG
    and '## R357 · 唯一日志（现行）' in LOG and '## 87.' in LOG,
    'R357 唯一日志只改增本轮要点 / 变更历史 / 锚点 87 / 现行节')
chk(len(glob.glob(R+'/*.md'))==4 and '== 66.' in LC
    and len(glob.glob(R+'/scripts/verify-*.sh'))>=37,
    'R357 根目录仍 4 文档 / 自检第 66 项挂载 / 38 复核脚本')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R357 复核通过：台账核验提示 / 累计补丁唯一且逐字节等价于基线→当前 / 不再每轮单独出补丁 / 唯一日志改增 全部可复验')
PY
