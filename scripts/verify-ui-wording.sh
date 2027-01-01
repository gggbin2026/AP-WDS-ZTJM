#!/bin/sh
# ============================================================
# R358 · 自检第 67 项：界面叫法统一 / 错别字 / 去重防回归硬护栏
#   ① 12 页零「带宽」/零「噪声声」/零「频宽 + freq_mhz」错绑标签；
#      无线信道宽度统一「频宽」、中心频率统一「频点」、配置页标「频宽模式」
#   ② 三处 CSS / 三处 JS 注释统一且逐字节一致；4 套同页副本逐字节一致
#   ③ 连续重复汉字扫描（错别字）、data-k / uf-note 零重复、2 表 / 3 工具 / 1 提示框不回归
#   ④ README 与唯一日志过期口径已清、唯一日志 R358、接线补丁 5 条目与主件 sha 不变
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
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd()
PG=sorted(set(glob.glob(R+'/package/luci-theme-ap-wds-ztjm/files/**/*.htm',recursive=True)
  +glob.glob(R+'/resources-5.4/resources/luci-static/ztjm/*.htm')
  +glob.glob(R+'/resources-6.18/resources/luci-static/ztjm/*.ut')))
PG=[f for f in PG if 'data-gauge="' in rd(f)]
CSS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
     'resources-5.4/resources/luci-static/ztjm/css/cascade.css',
     'resources-6.18/resources/luci-static/ztjm/css/cascade.css']
JS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
    'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
chk(len(PG)==12,'12 份界面页纳入叫法核验（4 套 × 3 页）')
# ---- 1. 叫法统一与错别字 ----
bad_bw=[f for f in PG if '带宽' in rd(f)]
chk(not bad_bw,'12 页零「带宽」：无线信道宽度一律叫「频宽」'+str([os.path.relpath(x,R) for x in bad_bw[:3]]))
bad_typo=[f for f in PG if '噪声声' in rd(f)]
chk(not bad_typo,'12 页零「噪声声」错别字（噪声）')
bad_bind=[f for f in PG if re.search(r'<span>频宽[^<]*<b data-k="[^"]*freq_mhz"',rd(f))]
chk(not bad_bind,'零「频宽 + freq_mhz」错绑标签（freq_mhz 是频点 5180 MHz，不是频宽）')
chk(all('<span>频点</span>' in rd(f) or '频点 <b' in rd(f) or '>频点<' in rd(f)
        for f in PG if ('freq_mhz' in rd(f))),'含 freq_mhz 的页面都标「频点」，数值 5180 与 160 不再混淆')
chk(all('<span>频宽</span>' in rd(f) for f in PG if 'ht_mhz' in rd(f) or 'data-lk-ht' in rd(f)),
    '显示 ht_mhz / data-lk-ht 的页面标签统一「频宽」')
AD=[f for f in PG if os.path.basename(f).split('.')[0]=='admin']
chk(len(AD)==4 and all(('5G 频宽模式' in rd(f) and '2.4G 频宽模式' in rd(f)
      and '界面「频宽」显示其中的数字' in rd(f)) for f in AD),
    '4 套后台配置页「5G/2.4G 频宽模式」+ 与界面「频宽」关系说明齐')
WD=[f for f in PG if os.path.basename(f).split('.')[0]=='wds']
chk(len(WD)==4 and all('频宽取 uci htmode 表述里的数字' in rd(f) for f in WD),
    '4 套 WDS 页说明改为「频宽取 htmode 表述里的数字」（HE160/HT160/VHT160 均 160 MHz）')
# ---- 2. 副本一致与注释统一 ----
chk(len(set(h(p) for p in CSS))==1,'R358 三处 CSS 逐字节一致')
chk(len(set(h(p) for p in JS))==1,'R358 三处 JS 逐字节一致')
chk(all('状态/频段/频宽/菲涅尔' in rd(p) for p in CSS),'三处 CSS 注释统一「频宽」')
chk(all('频段/信道/频宽/发射' in rd(p) for p in JS),'三处 JS 注释统一「频宽」')
groups={}
for f in PG:
    groups.setdefault(os.path.basename(f).split('.')[0],set()).add(
        tuple(sorted(set(re.findall(r'<span>([^<]{1,24})</span>',rd(f))))))
chk(all(len(v)==1 for v in groups.values()) and len(groups)==3,
    '4 套界面副本按 ap / wds / admin 各自的中文标签集合一致（历史副本有行差，不要求逐字节）')
# ---- 3. 去重与结构不回归 ----
dup=re.compile(r'([\u4e00-\u9fa5])\1')
typos=[(os.path.relpath(f,R),m.group()) for f in PG for m in dup.finditer(rd(f))]
chk(not typos,'12 页连续重复汉字扫描零命中（错别字防回归）'+str(typos[:3]))
bad=[]
for f in PG:
    s=rd(f); ks=re.findall(r'data-k="([^"]+)"',s)
    ns=[x.strip() for x in re.findall(r'<p class="uf-note">(.*?)</p>',s,re.S)]
    gs=re.findall(r'data-gauge="([^"]+)"',s)
    tl=re.findall(r'data-tool="([^"]+)"',s)
    if (len(ks)!=len(set(ks)) or len(ns)!=len(set(ns)) or gs!=['cpu','mem']
        or tl!=['survey','ping','speed'] or s.count('data-pwd-guard')!=1): bad.append(os.path.relpath(f,R))
chk(not bad,'去重叠加不回归：data-k / uf-note 零重复、2 表、3 工具、每页 1 提示框'+str(bad[:3]))
Z=rd(JS[0])
chk(len(re.findall(r'setInterval\(',Z))<=1,'唯一 1s 主心跳不变（setInterval( ≤1，零新增定时器）')
chk(all(rd(f).count('data-cfg-key=')==(16 if os.path.basename(f).split('.')[0]=='admin' else 0) for f in PG),
    'cfg-key 仍 16 项且只在后台配置页（R398 国家码/时区可改可存）')
# ---- 4. 文档口径与接线侧 ----
RM=rd('README.md'); LOG=rd('修改日志.md')
chk('5.4 QSDK 11axa/HE80' not in RM and 'HT160`/`HT40`' in RM,
    'README 过期口径「11axa/HE80」已更正为 QSDK HT160/HT40 + 11axa')
LINES=[x for x in LOG.splitlines() if x.startswith('| 频宽归一 |') or x.startswith('| 两个安装包 |')]
chk(len(LINES)==2 and 'radio 真值（能力上限）> 版本系+驱动族(htfam)' in LINES[0]
    and 'ADB 容器' in LINES[1] and 'gzip-tar 容器' in LINES[1]
    and all('radio 真值 > 内核矩阵 > 基线' not in x and '（gzip-tar）；`noarch`' not in x for x in LINES),
    '唯一日志速览：归一优先序 / 两包容器形态两行过期口径已按行更正（历史正文不改）')
NOW=os.path.basename(R).upper()
chk('## R358 ·' in LOG and '| R358 | 现行 |' in LOG and '## '+NOW+' ·' in LOG
    and '| '+NOW+' | 现行 |' in LOG and '## '+NOW+' · 唯一日志（现行）' in LOG,
    '唯一日志只改增当前轮（顶部要点 / 变更历史 / 现行节标题），R358 归档仍在')
chk(set(os.path.basename(x) for x in glob.glob(R+'/*.md'))
    =={'README.md','修改日志.md','清空重建说明.md','交付包命名约定.md'},
    '根目录仍 4 份文档，没有再新建第二份日志/清单')
MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
chk(h(MAIN)=='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
    'R358 6.18 主件 sha 不变（R348 A/B/C 现行版）：固件仓无需覆盖、锚点无需同步')
RI=rd('firmware-integration/README.md')
m=re.search(r'## 接线补丁文件清单（唯一真值 · R349）.*?```text\n(.*?)\n```',RI,re.S)
chk(m and len([x for x in m.group(1).splitlines() if x.strip()])==5,
    'R358 接线补丁仍 5 条目唯一真值，落点不变')
LC=rd('scripts/local-check.sh')
chk('== 67.' in LC and 'verify-ui-wording.sh' in LC,'自检第 67 项挂载本复核脚本')
chk(len(glob.glob(R+'/scripts/verify-*.sh'))>=39,'≥39 个复核脚本（R358 第 67 项）')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R358 复核通过：叫法统一 / 错绑修复 / 错别字清理 / 副本一致 / 去重不回归 / 文档口径与接线侧零动作 全部可复验')
PY
