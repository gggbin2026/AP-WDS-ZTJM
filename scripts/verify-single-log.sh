#!/bin/sh
# ============================================================
# R341 · 自检第 59 项：唯一日志硬护栏（41 份 → 1 份，以后只在此改增）
#   ① 根目录 md 白名单恰好 4 份；无散落的历轮清单/摘要/报告/原则/标准/记录/口径
#   ② 修改日志.md 含唯一日志规则、现行口径、现行配置清单、变更历史、归档锚点、防改错
#   ③ 首页/下载页/清空重建说明/命名约定都指向 修改日志.md，不再指向已合并文件
#   ④ gen-release-notes.sh 仍从 修改日志.md 顶部抽本轮要点；出包脚本不含旧文档名
#   ⑤ 历轮锚点索引齐（R283~R341 / ## 1..70 / 五之一..四十八）；两仓红线快照未改
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,hashlib
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd(); OLD='/data/workspace/r340'
KEEP={'README.md','修改日志.md','清空重建说明.md','交付包命名约定.md'}
md=set(os.path.basename(p) for p in glob.glob(R+'/*.md'))
chk(md==KEEP,'根目录 md 白名单恰好 4 份（唯一日志 + 首页 + 刷仓说明 + 命名约定）：%s'%sorted(md))
# 散落日志类文件名用正则构造，避免护栏自身出现旧名
bad=[f for f in md if re.match(r'^R\d+-(配置清单|变更摘要|修改日志)\.md$',f)
     or f in {'核验报告.md','界面更新记录.md','修改原则.md','交付标准说明.md'}
     or re.match(r'^现行口径-',f) or re.match(r'^三仓交叉核验与确定答案-',f)
     or re.match(r'^核验报告-R',f) or re.match(r'^删除清单-R',f)]
chk(not bad,'根目录无散落的历轮清单/摘要/报告/原则/标准/记录/口径 '+str(bad))
L=rd('修改日志.md')
chk('唯一日志' in L and '只在本文件上修改 + 增加' in L and '禁止再新建' in L,
    '修改日志.md 写明唯一日志与"以后只在此改增"规则')
chk('# 一、现行口径' in L and '主题包全责' in L and '根入口' in L and '唯一 1s 主心跳' in L
    and 'magic_actual' in L and '四层硬隔离' in L,
    '唯一日志含现行口径真源（主题包全责/分流/互访/性能/发布侧包体真值）')
chk('# 二、现行配置清单' in L and '172.10.10.254' in L and '第一次写死' in L
    and '可改可存' in L and 'HT160' in L and '关闭类' in L,
    '唯一日志含现行配置清单（NTP .254/关闭类/出厂写死可改可存/频宽归一）')
chk('# 四、变更历史' in L and '# 五、归档锚点对照' in L and '# 六、防改错硬规则' in L
    and '## R341 ·' in L,'唯一日志结构：本轮要点 / 变更历史 / 归档锚点 / 防改错齐')
chk(all(('R%d'%n) in L for n in range(283,342))
    and all(('## %d.'%n) in L for n in range(1,71))
    and '五之四十八' in L and '## 71.' in L,
    '历轮锚点索引齐（R283~R341 / ## 1..71 / 五之系列）')
RM=rd('README.md'); GN=rd('scripts/gen-release-notes.sh'); DOC=rd('清空重建说明.md'); CONV=rd('交付包命名约定.md')
chk(all('修改日志.md' in x for x in [RM,GN,DOC,CONV]),
    '首页/下载页/刷仓说明/命名约定统一指向唯一日志')
chk("LOG=rd(os.path.join(ROOT,'修改日志.md'))" in GN,
    '下载页仍从 修改日志.md 顶部抽本轮要点')
for p in ['/data/workspace/pack341.py','/data/workspace/check341.py','scripts/rebuild-from-package.sh',
          'scripts/cleanup-logs.sh','scripts/local-check.sh']:
    s=rd(p)
    chk(not re.search(r'R\d+-(配置清单|变更摘要)\.md',s),
        p.split('/')[-1]+' 不再引用已合并的历轮清单/摘要')
chk('== 59.' in rd('scripts/local-check.sh') and len(glob.glob(R+'/scripts/verify-*.sh'))>=31,
    '自检第 59 项已挂载；31 个复核脚本')
# 两仓红线快照逐字节未改
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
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
print('R341 复核通过：唯一日志 / 根目录 4 文档白名单 / 现行口径与清单齐 / 锚点索引可查 / 页面与脚本统一指向 / 禁止再堆日志 全部可复验')
PY
