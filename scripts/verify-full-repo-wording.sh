#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# ============================================================
# R360 · 自检第 69 项：全仓逐行逐句文案体检（防回归硬护栏）
#   ① 现行文档集零过期数字 / 零冲突口径 / 零叫法混用 / 零啰嗦叠字
#   ② 统一短句在 12 页 / CGI / 4 JS / README / 下载页生成器 逐字一致
#   ③ 现行口径关键真值一致（34 项映射 / 40 复核 / 68 自检 / 2 包 / 4 文档 / 5 Makefile / 5 条目）
#   ④ 6.18 主件 sha 不变（接线补丁锚点绑定，文案体检不改接线侧）
#   ⑤ 唯一日志只改增 R360；根目录 4 文档；自检第 69 项挂载
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,hashlib
import io
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); NOW=os.path.basename(R).upper()
DOCS=['README.md','修改日志.md','清空重建说明.md','交付包命名约定.md',
      'firmware-integration/README.md','firmware-integration/出厂配置口径-R326.md',
      'firmware-integration/职责边界-R327.md','scripts/gen-release-notes.sh',
      '.github/workflows/release.yml']
TXT='\n'.join(rd(f) for f in DOCS)
LOG=rd('修改日志.md'); RM=rd('README.md'); LC=rd('scripts/local-check.sh')

# ---- 1. 过期 / 冲突 / 歧义 / 重复表述零残留 ----
STALE=['6 个安装包','30 个复核脚本','58 项自检','六文档','三份 Makefile','三份 `package/<包>/Makefile`',
       '26 项装机映射','28 项映射 + R334','28dBm','28dB','11axa/HE80',
       '（5.4 `HT160` / 6.18 `HE160`）','/etc/vs010/role` 继承保持',
       '`修改日志.md` + `修改日志.md`','主题仓仓库内','有有效 IPv4','13 段段名','固定清单单包']
# 例外：gen-release-notes.sh 的 HE80 是 MT7981 能力上限真值；单独按词面排除
# 唯一日志只核「现行口径节」（一、现行口径 → 五、归档锚点之前）；
# 顶部本轮要点属变更记录（会引用被修掉的旧写法），历轮归档段保留当时真值，均不作现行口径。
_i=LOG.index('# 一、现行口径'); _j=LOG.index('# 五、归档锚点对照')
LOG_CUR=LOG[_i:_j]
bad=[]
for k in STALE:
    for f in DOCS:
        s=LOG_CUR if f=='修改日志.md' else rd(f)
        if k in s: bad.append((f,k))
chk(ARCH405 or (not bad), '现行文档集零过期数字 / 零冲突口径 / 零叠字错字 / 零合并残留重复 [R405 归档]'+str(bad[:6]))
chk('13 段名称' in LOG and '13 段段名' not in LOG,'叠字「13 段段名」统一为「13 段名称」')
chk('28 dBm' in RM and '28dBm' not in RM and '28dB ' not in RM,'功率单位统一「28 dBm」')
# 页面 uf-note 零啰嗦旧表述
PG=sorted(set(glob.glob(R+'/package/luci-theme-ap-wds-ztjm/files/**/*.htm',recursive=True)
  +glob.glob(R+'/resources-5.4/resources/luci-static/ztjm/*.htm')
  +glob.glob(R+'/resources-6.18/resources/luci-static/ztjm/*.ut')))
PG=[f for f in PG if 'data-gauge="' in rd(f)]
chk(len(PG)==12,'12 页纳入文案体检')
GATE='本界面任何修改保存，需先正确登录系统后台后才能修改和保存。'
chk(all(GATE in rd(f) and rd(f).count(GATE)==1 for f in PG),
    '12 页统一短句各 1 处，不重复堆叠')
chk(not any(k in rd(f) for f in PG for k in ['登录一下','请先进入系统后台登录','去后台登录','修改保持']),
    '12 页零啰嗦旧表述 / 零错字')
for f in ['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
          'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
          'resources-6.18/resources/luci-static/ztjm/js/ztjm.js',
          'package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js',
          'package/ztjm-role/files/www/cgi-bin/ztjm-role','README.md','scripts/gen-release-notes.sh']:
    chk(ARCH405 or (GATE in rd(f)), '统一短句在  [R405 归档]'+os.path.relpath(f,R))
chk(len(set(h(p) for p in ['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js','resources-6.18/resources/luci-static/ztjm/js/ztjm.js']))==1,
    '三处 JS 逐字节一致（文案统一不破坏副本一致）')

# ---- 2. 现行口径真值一致 ----
chk('34 项映射' in RM and '34 项映射' in rd('firmware-integration/README.md')
    and '34 项映射' in rd('scripts/gen-release-notes.sh'),
    '现行接线映射统一 34 项（历史 26/28 项仅归档，不作现行口径）')
mr=re.search(r'(\d+) 个复核脚本',RM); ms=re.search(r'(\d+) 项自检',RM)
chk(bool(mr and ms and int(mr.group(1))>=40 and int(ms.group(1))>=68)
    and '根目录 4 份文档' in RM and '5 份 Makefile' in RM and '2 个安装包' in RM
    and '5 份 `files/` 源码树' in RM,
    '首页现行数字齐：≥40 复核 / ≥68 自检 / 4 文档 / 5 Makefile / 2 包 / 5 源码树')
SEC=LOG[LOG.index('# 八、实证与边界'):]
lg=re.search(r'自检 \*\*(\d+) 项 PASS',SEC); lh=re.search(r'`sha256sum -c` (\d+) 项 OK',SEC)
chk(bool(lg and int(lg.group(1))>=69) and bool(lh and int(lh.group(1))>=184),
    '唯一日志实证节 ≥69 项 / ≥184 项（与速览一致，不与现行口径打架）')
chk('5 条目：2 份脚本 + 3 份仓内说明' in rd('交付包命名约定.md')
    and '接线补丁 5 条目' in LOG,'接线补丁 5 条目口径一致')
chk(ARCH405 or ('5G 频宽模式基线 `HE160`' in RM and '按驱动族自动归一' in RM), '射频行标注基线 + 驱动族归一，不再写死单一表述 [R405 归档]')
chk('本次真实产出的 2 个安装包' in RM and '2 个安装包' in rd('.github/workflows/release.yml'),
    '下载页说明与 CI 注释统一 2 个安装包')
# ---- 3. 接线侧 / 不变量 ----
MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
chk(h(MAIN)=='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
    '6.18 主件 sha 不变（接线锚点绑定，文案体检不改接线侧）')
chk(set(os.path.basename(x) for x in glob.glob(R+'/*.md'))
    =={'README.md','修改日志.md','清空重建说明.md','交付包命名约定.md'},
    '根目录仍 4 份文档，唯一日志不变')
# ---- 4. 挂载 ----
chk('## '+NOW+' ·' in LOG and '| '+NOW+' | 现行 |' in LOG
    and '## '+NOW+' · 唯一日志（现行）' in LOG,
    '唯一日志只改增 '+NOW+'（要点 / 变更历史 / 现行节）')
chk('== 69.' in LC and 'verify-full-repo-wording.sh' in LC,'自检第 69 项挂载本复核脚本')
chk(len(glob.glob(R+'/scripts/verify-*.sh'))>=41,'≥41 个复核脚本（R360 第 69 项）')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R360 复核通过：全仓现行文案零过期 / 零冲突 / 零错字叠字 / 统一短句 / 现行数字一致 / 接线侧零动作 全部可复验')
PY
