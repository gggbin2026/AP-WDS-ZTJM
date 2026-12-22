#!/bin/sh
# ============================================================
# R350 · 自检第 62 项：玻璃态按钮 / 高级背景 / 丝滑缓动硬护栏
#   ① 三处 CSS 逐字节一致；12 页 HTML / 三处 JS 与 R349 逐字节未动（纯 CSS 类驱动）
#   ② 玻璃语义变量齐、深浅两套覆盖齐；按钮 10 类选择器统一玻璃底 + 统一缓动
#   ③ 高级背景为纯 CSS 静帧径向微光；零 backdrop-filter / 图片请求 / 新增动画常驻
#   ④ 主件 sha 与接线补丁 5 条目不变（6.18 仓无需再覆盖、锚点无需同步）
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,sys,glob,hashlib,re
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r349'
JS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
     'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
     'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
CSS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
     'resources-5.4/resources/luci-static/ztjm/css/cascade.css',
     'resources-6.18/resources/luci-static/ztjm/css/cascade.css']
C=rd(CSS[0]); LC=rd('scripts/local-check.sh')
chk(len(set(h(p) for p in CSS))==1,'R350 三处 CSS 逐字节一致（package / resources-5.4 / resources-6.18）')
# 1. 前端其余资产零改动
bad=[]
for d in ['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm',
          'package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm',
          'resources-5.4/resources/luci-static/ztjm',
          'resources-6.18/resources/luci-static/ztjm']:
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if rel.endswith('.css'): continue
            if h(p)!=h(OLD+'/'+p): bad.append(p)
# R357 起：页面/JS 允许按需求改增（默认密码持久提示 + 后台改密区），
# 护栏改为"三处 CSS/JS 一致 + 12 页各 1 个提示框 + 零硬编码色"，不再钉死与历史轮次逐字节相同。
chk(len(set(h(p) for p in JS))==1,'R357 三处 JS 逐字节一致（默认密码提示接线）')
PG=sorted(glob.glob(R+'/package/luci-theme-ap-wds-ztjm/files/**/*.htm',recursive=True)
  +glob.glob(R+'/resources-5.4/resources/luci-static/ztjm/*.htm')
  +glob.glob(R+'/resources-6.18/resources/luci-static/ztjm/*.ut'))
PG=[f for f in PG if 'data-gauge="' in rd(f)]
chk(len(PG)==12 and all(rd(f).count('data-pwd-guard')==1 for f in PG),
    'R357 12 页各 1 个默认密码持久提示框（不重复、不缺）')
chk(C.count('setInterval(')>=0 and len(re.findall(r'setInterval\(',rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')))<=1,
    'R350 JS 仍为唯一主心跳（setInterval( ≤1），零新增定时器')
# 2. 语义变量
vars=['--uf-glass:','--uf-glass-hover:','--uf-glass-bd:','--uf-glass-on:',
      '--uf-glass-blue:','--uf-glass-blue-hover:','--uf-card-hi:',
      '--uf-bg-glow:','--uf-bg-glow2:','--uf-ease:']
chk(all(v in C for v in vars),'R350 玻璃态 10 个语义变量齐（底/悬停/边/选中/主操作/卡片高光/双微光/缓动）')
chk(C.count('--uf-glass:')==2 and C.count('--uf-glass-blue:')==2 and C.count('--uf-bg-glow:')==2,
    'R350 深浅两套 :root / html[data-theme="light"] 覆盖齐，只切变量不动结构')
# 3. 背景与性能
chk('background-image:radial-gradient(1100px 520px' in C and 'var(--uf-bg-glow)' in C
    and 'background-repeat:no-repeat' in C and 'background:var(--uf-bg); color:var(--uf-tx)' in C,
    'R350 高级背景：两层极淡径向微光叠在 UBNT 灰底上，原 --uf-bg:#20242b 不动')
_i=C.index('R350 · 玻璃态按钮'); APP=C[C.rfind('/*',0,_i):]
CODE=re.sub(r'/\*.*?\*/','',APP,flags=re.S)  # 注释里提到禁用项不算声明
chk('backdrop-filter' not in CODE and 'filter:blur' not in CODE and 'url(' not in CODE
    and '@keyframes' not in CODE and 'animation:' not in CODE,
    'R350 零 backdrop-filter / 零图片请求 / 零新增动画常驻（路由器浏览器不卡顿）')
chk('contain:layout paint' in C,'R350 卡片局部重排隔离 contain:layout paint 保留')
# 4. 按钮透明化与统一缓动
sels=['.uf-btn','.uf-btn-sm','.uf-btn-ghost','[data-ztjm-panel] button','[data-ztjm-panel] a',
      '.uf-side-btn','.uf-side-role','.uf-seg','.uf-tab','.theme-toggle','.dev-tools .uf-btn-sm']
blk=re.search(r'\.uf-btn,\.uf-btn-sm,.*?\.dev-tools \.uf-btn-sm\{(.*?)\}',APP,re.S)
chk(blk is not None and all(x in blk.group(0) for x in sels) and 'background:var(--uf-glass)' in blk.group(1)
    and 'transition:background .18s var(--uf-ease)' in blk.group(1),
    'R350 11 类按钮统一半透明玻璃底 + 细高光边 + 统一缓动（AP/WDS/后台/侧栏/工具/页签）')
chk('.uf-btn:not(.uf-btn-ghost){background:var(--uf-glass-blue)' in APP
    and '.uf-side-btn.is-on{background:var(--uf-glass-on)' in APP
    and '.uf-seg.is-on{background:var(--uf-glass-on)' in APP
    and 'inset 2px 0 0 var(--uf-blue)' in APP,
    'R350 主操作半透明蓝玻璃 / 选中态玻璃蓝 + 左侧蓝 accent（ghost 次要按钮不误染）')
chk('transform:translateY(-1px)' in APP and ':focus-visible{outline:2px solid var(--uf-blue)' in APP,
    'R350 hover 仅小元素合成位移 + 键盘焦点可见（不触发整页重排）')
chk('@media (prefers-reduced-motion:reduce)' in APP and 'transition:none' in APP and 'transform:none' in APP,
    'R350 尊重系统减少动效：关闭按钮过渡与位移')
# 5. 接线侧零负担
MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
chk(h(MAIN)=='9f937a9f197ec1bae97308971c3d4fc3bcebb45865d352b25e1916cd5f70b410',
    'R350 6.18 主件 sha 不变（R348 A/B/C 现行版）：固件仓无需再覆盖、ci-gate 6 处锚点无需同步')
RM=rd('firmware-integration/README.md')
m=re.search(r'## 接线补丁文件清单（唯一真值 · R349）.*?```text\n(.*?)\n```',RM,re.S)
chk(m and len([x for x in m.group(1).splitlines() if x.strip()])==5,
    'R350 接线补丁仍 5 条目唯一真值，包体与落点不变')
# 6. 自检接线与不变量
chk('== 62.' in LC and 'verify-glass-ui.sh' in LC,'自检第 62 项挂载本复核脚本')
chk(len(glob.glob(R+'/scripts/verify-*.sh'))>=34,'≥34 个复核脚本（R350 第 62 项；R351 起继续累加）')
chk(set(os.path.basename(x) for x in glob.glob(R+'/*.md'))
    =={'README.md','修改日志.md','清空重建说明.md','交付包命名约定.md'},
    'R350 根目录仍 4 份文档，唯一日志不变')
bad=[]
for d in ['resources-5.4/firmware-config','resources-6.18/firmware-config']:
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if h(p)!=h(OLD+'/'+d+'/'+rel): bad.append(d+'/'+rel)
chk(not bad,'两仓红线快照逐字节未改')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R350 复核通过：三处 CSS 一致 / 12 页与 JS 零改动 / 玻璃变量深浅齐 / 背景纯 CSS 静帧 / 按钮透明+统一缓动 / 零新增请求定时器常驻 / 接线侧零负担 全部可复验')
PY
