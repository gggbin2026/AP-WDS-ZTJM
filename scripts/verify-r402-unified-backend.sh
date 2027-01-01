#!/bin/sh
# R402 · 自检第 111 项：系统后台与高级后台合一（单一入口 / 切换模式页签 / 高级设置页签）端到端
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,glob,re,subprocess,tempfile,shutil,hashlib
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
PAGES=[p for base,e in [('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm','.htm'),
        ('package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm','.htm'),
        ('resources-5.4/resources/luci-static/ztjm','.htm'),
        ('resources-6.18/resources/luci-static/ztjm','.ut')]
       for p in glob.glob(base+'/*'+e) if p.split('/')[-1].split('.')[0] in ('ap','wds','admin')]
ADM=[p for p in PAGES if p.split('/')[-1].startswith('admin.')]
AP=[p for p in PAGES if p.split('/')[-1].startswith('ap.')]
WDS=[p for p in PAGES if p.split('/')[-1].startswith('wds.')]
chk(len(PAGES)==12 and len(ADM)==4 and len(AP)==4 and len(WDS)==4,'12 份页面副本（4 目录 × ap/wds/admin）齐')
# ---- 1. 单一入口 ----
chk(all('>高级后台</a>' not in rd(p) and '职责不同，不重复' not in rd(p) for p in PAGES),
    '12 页零并列「高级后台」链接与旧双入口口径（省掉第二个界面）')
chk(all(rd(p).count('href="/luci-static/ztjm/admin.htm"')>=1
        and 'title="系统后台（含切换模式与高级设置，已合并为一个入口）"' in rd(p) for p in AP+WDS),
    '8 份 AP/WDS 页只留一个「系统后台」入口，title 写明 R402 合一口径')
chk(all('/cgi-bin/luci/' not in rd(p) for p in AP+WDS),
    'AP/WDS 页零 /cgi-bin/luci 链接（高级功能不再从前台散出）')
# ---- 2. 切换模式页签 ----
chk(all('data-tab="mode"' in rd(p) and 'data-pane="mode"' in rd(p)
        and all(('data-ztjm-role="%s"'%m) in rd(p) for m in ['ap','master','client'])
        and 'data-ztjm-confirm' in rd(p) for p in ADM),
    '4 份 admin：「切换模式」页签收拢 AP/WDS 主/WDS 客三键与确认连接正常')
# 精确：三键必须落在 mode pane 内，侧栏组已清空
def pane_text(s,name):
    a=s.find('data-pane="%s"'%name); assert a>=0
    b=s.find('</section>',a)
    return s[a:b]
chk(all(pane_text(rd(p),'mode').count('data-ztjm-role=')==3 for p in ADM)
    and all('模式选择（全部切换，仅本页）' not in rd(p) for p in ADM),
    '三键确在 mode 面板内，旧侧栏「模式选择」组已移除（不重复放两套）')
# ---- 3. 高级设置页签 ----
chk(all('data-tab="adv"' in rd(p) and 'data-pane="adv"' in rd(p)
        and '打开高级设置' in rd(p) and 'href="/cgi-bin/luci/"' in rd(p)
        and 'id="ztjmFileTransfer"' in pane_text(rd(p),'adv')
        and '固件仓原生皮' in pane_text(rd(p),'adv') for p in ADM),
    '4 份 admin：「高级设置」页签收拢 LuCI 入口与文件传输，原生皮口径在位')
chk(all('一个后台' in rd(p) and '不再有第二个并列后台入口' in rd(p) for p in ADM),
    '4 份 admin 顶部一行合一说明（回答「是不是重复了」的新口径）')
# ---- 4. 页签/面板配对实桩（通用 tab 接线，零改 JS）----
TABS={'ov','net','wl','sys','cfg','svc','log','mode','adv'}
ok=True; detail=[]
for p in ADM:
    s=rd(p)
    t=set(re.findall(r'data-tab="([^"]+)"',s)); pn=set(re.findall(r'data-pane="([^"]+)"',s))
    if t!=TABS or pn!=TABS or t!=pn: ok=False; detail.append((p,sorted(t^pn)))
chk(ok and not detail,'实桩① 4 份 admin 的 data-tab 与 data-pane 集合一一配对（9 页签全齐）：%s'%detail)
J=[rd(p) for p in ['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
   'resources-5.4/resources/luci-static/ztjm/js/ztjm.js','resources-6.18/resources/luci-static/ztjm/js/ztjm.js']]
chk(all("$$('[data-tab]')" in j and "$$('[data-pane]')" in j and "p.dataset.pane === t" in j for j in J),
    '实桩② 3 份 JS 的 wireTabsAndConfig 仍是通用属性接线，新增两页签自动生效（零改 JS）')
chk(all(j.count('setInterval(beat, 1000)')==1 and 'sigCache' in j for j in J),
    '3 份 JS 唯一 1s 主心跳 / sigCache / inflight 不破（零新增定时器）')
# node 实桩：抽 wireTabsAndConfig 的 tab 回调逻辑，点 mode/adv 验证互斥切换
node=shutil.which('node')
if node:
    funcs=J[0]
    a=funcs.index('  function wireTabsAndConfig() {'); b=funcs.index('    /* 右上角徽标',a)
    body=funcs[a:b].replace('  function wireTabsAndConfig() {','function wireTabsAndConfig() {').strip()
    # 截到右上角徽标段前，函数尚未闭合 → 补一个收尾大括号
    body=body+'\n}'
    stub='''
const els=[];
function mk(pane){return {dataset:{pane},classList:{isOn:false,toggle(c,v){this.isOn=v;}}}}
const tabs=['ov','net','wl','sys','cfg','svc','log','mode','adv'].map(t=>({dataset:{tab:t},classList:{toggle(){}},addEventListener(e,f){this.f=f;}}));
const panes=tabs.map(t=>mk(t.dataset.tab));
function $$(q){return q==='[data-tab]'?tabs:panes}
function cfgEls(){return {badge:null}}
function cfgLoad(){globalThis.__cfg=1}
function gateAllow(){return true}
%s
wireTabsAndConfig();
tabs.find(t=>t.dataset.tab==='mode').f();
console.log('MODE='+panes.filter(p=>p.classList.isOn).map(p=>p.dataset.pane).join(','));
tabs.find(t=>t.dataset.tab==='adv').f();
console.log('ADV='+panes.filter(p=>p.classList.isOn).map(p=>p.dataset.pane).join(',')+' CFG='+(globalThis.__cfg||0));
'''%body
    T=tempfile.mkdtemp(prefix='ztjm-r402-tab-')
    try:
        f=T+'/t.js'; io.open(f,'w').write(stub)
        o=subprocess.run([node,f],capture_output=True,text=True)
        chk(o.returncode==0 and 'MODE=mode' in o.stdout and 'ADV=adv' in o.stdout and 'CFG=0' in o.stdout,
            '实桩③ node 真跑页签回调：点切换模式只亮 mode、点高级设置只亮 adv，互斥且不误触发配置加载')
    finally: shutil.rmtree(T,ignore_errors=True)
# ---- 5. 全仓不变量 ----
MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
chk(hashlib.sha256(open(MAIN,'rb').read()).hexdigest()=='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
    '6.18 主件 sha 未动（两仓文件零改动）')
chk('verify-r402-unified-backend.sh' in rd('scripts/local-check.sh') and '== 111.' in rd('scripts/local-check.sh'),
    '第 111 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R402 复核通过：两后台合一 / 单一入口 / 切换模式与高级设置双页签 / 页签配对三实桩 / 全仓不变量')
PY
