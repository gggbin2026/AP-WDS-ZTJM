#!/bin/sh
# ============================================================
# R327 · 自检第 45 项：职责边界 / 单页去重 / 真实工具 / 上下铺开
# 只读断言 + node 桩，不改仓库、不联网。
#  ① 职责边界：主题仓全权（配置/脚本/界面/接线补丁/工具实现），固件仓只出精简
#     固件 + 少量开机脚本 + 一行接入；两仓红线快照逐字节未改；
#  ② 12 页：删存储仪表盘 + 去重「剩余内存」表 → 2 表（cpu/mem），
#     剩余内存 MB 并入 gauge-meta；data-k / uf-note / 工具结构零重复；
#  ③ 工具：4 个 UBNT 专有假按钮全清，只 3 个真实可点（survey/ping/speed）；
#     JS 接线：survey 滚动扫描入口、ping 滚动+聚焦输入框、speed 真实单次测速；
#  ④ 上下铺开：CSS flex-direction:column、无 flex-wrap、按钮 100% 宽；
#  ⑤ 不变量：三处 CSS/JS 一致、13 段 JSON、CI 单包、R326 出厂配置口径未动。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,hashlib,subprocess,collections
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd()
PAGES=sorted(
  [os.path.relpath(f,R) for f in glob.glob(R+'/package/luci-theme-ap-wds-ztjm/files/**/*.htm',recursive=True)]
  +[os.path.relpath(f,R) for f in glob.glob(R+'/resources-5.4/resources/luci-static/ztjm/*.htm')]
  +[os.path.relpath(f,R) for f in glob.glob(R+'/resources-6.18/resources/luci-static/ztjm/*.ut')])
PAGES=[f for f in PAGES if 'data-gauge="' in rd(f)]
CSS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
     'resources-5.4/resources/luci-static/ztjm/css/cascade.css',
     'resources-6.18/resources/luci-static/ztjm/css/cascade.css']
JS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
    'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
CS=rd(CSS[0]); Z=rd(JS[0])
OWN=rd('firmware-integration/职责边界-R327.md')
RM=rd('firmware-integration/README.md')
FD=rd('firmware-integration/出厂配置口径-R326.md')
MAIN=rd('双固件仓接入核验与模式状态保持.md')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
LC=rd('scripts/local-check.sh')

# ---- 1. 职责边界 ----
chk('配置都在你仓库里了' in OWN and '精简满速稳定不死机固件' in OWN
    and '主题仓 = 全部主题 / 界面 / 配置 / 脚本的唯一真源' in OWN
    and '少量开机脚本' in OWN and '一行接入' in OWN
    and all(k in OWN for k in ['/etc/config/ztjm','ztjm-install-suite.sh','30_ztjm-role','33_ztjm-ui-entry',
                               '站点扫描','Ping','测速','install-ztjm-pkgs.sh','harden-ztjm-ui.sh']),
    '职责边界文档：主题仓全权（配置/脚本/界面/接线补丁/工具），固件仓最小开机职责')
chk('R327 职责边界' in RM and 'build.yml` 只加一行调用' in RM and '不再维护' in RM
    and 'R327 收口' in FD and 'R327 职责边界收口' in MAIN,
    '接线 README / 出厂口径 / 主报告同步 R327 职责边界')
chk('LED 绿灯' in OWN and '5.4 QSDK' in OWN and 'LuCI 系统页' in OWN
    and '硬件/系统层' in OWN and '不伪造真值' in OWN,
    '三条硬件/系统边界如实保留（HE160 驱动 / LED GPIO / 系统页时间格式）')
chk('== 45.' in LC and 'verify-ownership-and-dedup.sh' in LC,'自检第 45 项调用本复核脚本')

# ---- 2. 12 页去重 ----
chk(len(PAGES)==12,'12 份界面页（4 套 × 3 页）纳入核验')
bad=[]
for f in PAGES:
    s=rd(f)
    gs=re.findall(r'data-gauge="([^"]+)"',s)
    ks=re.findall(r'data-k="([^"]+)"',s)
    ns=[x.strip() for x in re.findall(r'<p class="uf-note">(.*?)</p>',s,re.S)]
    if (gs!=['cpu','mem'] or len(ks)!=len(set(ks)) or len(ns)!=len(set(ns))
        or 'data-k="system.mem_avail_mb"' not in s or '存储仪表盘与「剩余内存」仪表盘已按同页去重删除' not in s
        or 'data-gauge="disk"' in s or 'data-gauge="avail"' in s):
        bad.append(f)
chk(not bad,'12 页：仅 2 表（cpu/mem）+ 剩余内存并入 gauge-meta + data-k/uf-note 零重复'+(str(bad[:3]) if bad else ''))
meta=set()
for f in PAGES:
    s=rd(f)
    m=re.search(r'<div class="gauge-meta">.*?</div>',s,re.S)
    meta.add(bool(m and 'system.mem_avail_mb' in m.group(0)))
chk(meta=={True},'gauge-meta 12 页统一带剩余内存真值（去重后唯一显示位）')
# 工具结构 12 页一致
TOOLS=set(); HINT=set()
for f in PAGES:
    s=rd(f); TOOLS.add(tuple(re.findall(r'data-tool="([^"]+)"',s)))
    m=re.search(r'<div class="uf-hint" data-tool-out>(.*?)</div>',s); HINT.add(m.group(1) if m else '')
chk(TOOLS=={('survey','ping','speed')} and len(HINT)==1
    and '三项均可点击使用' not in list(HINT)[0] and '站点扫描 / Ping / 测速' not in list(HINT)[0],
    '工具区 12 页同构：3 个真实工具 + 1 个短提示框（R339 去重，不再罗列按钮名）')
chk(not any(k in ''.join(rd(f) for f in PAGES) for k in
    ['data-tool="align"','data-tool="discovery"','data-tool="traceroute"','data-tool="airview"']),
    '4 个 UBNT 专有/无实现假按钮（天线对准/发现/路由追踪/频谱）全清')

# ---- 3. 真实工具接线 ----
chk(all(k in Z for k in ["survey: '站点扫描","ping: 'Ping：已打开","speed: '测速：桥接后"])
    and not any(('data-tool="'+k+'"') in Z for k in ['align','discovery','traceroute','airview'])
    and not any((k+": '") in Z for k in ['align','discovery','traceroute','airview']),
    'JS msg 仅 3 项、4 个假按钮说明一并删除')
chk("var pw = $('#pgWin'); if (pw && pw.scrollIntoView) pw.scrollIntoView();" in Z
    and "var ipEl = $('[data-ping-ip]'); if (ipEl && ipEl.focus) ipEl.focus();" in Z
    and "if (k === 'speed') { speedOnce(); return; }" in Z
    and "var sc = $('.ztjm-scan') || $('[data-ztjm-scan]');" in Z
    and 'function speedOnce()' in Z and "ztjm', 'speed'" in Z and "ztjm', 'ping'" in Z
    and 'R327：真值兜底，任何字段缺失都不显示 undefined' in Z and 'var tip = d.ip ||' in Z,
    '三工具真接线：Ping 滚动+聚焦输入框 / 测速 speedOnce(ubus+CGI) / 扫描滚动入口')
chk('function pingStart()' in Z and 'function pingTick()' in Z and '[data-ping-start]' in Z
    and '[data-ping-out]' in Z and sum('id="pgWin"' in rd(f) for f in PAGES)>=8,
    'Ping 窗口开始/停止/输出真值链在（点开就能用）')

# ---- 4. 上下铺开 ----
chk('.dev-tools{display:flex;flex-direction:column;align-items:stretch;gap:6px;' in CS
    and 'flex-wrap:wrap' not in CS.split('.dev-tools{')[1].split('}')[0]
    and '.dev-tools .uf-btn-sm{display:flex;width:100%;justify-content:flex-start;' in CS
    and 'repeat(auto-fit,minmax(200px,1fr))' in CS,
    'CSS：工具区上下铺开（column 无 wrap、按钮 100% 宽）+ 2 表网格放宽')

# ---- 5. 不变量 ----
chk(len(set(h(f) for f in CSS))==1 and len(set(h(f) for f in JS))==1,
    '三处 CSS / 三处 JS 仍逐字节一致')
D=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
chk(all(k in D for k in ['"wireless":{','"w24":{','"system":{','"time":{','"links":'])
    and 'mem_avail_mb' in D and 'disk_pct' in D,
    '13 段 JSON 契约与 system 真值字段未动（剩余内存显示位复用既有字段）')
WF=rd('.github/workflows/release.yml')
chk('SUITE_PKG' in WF and 'build_pkg' in WF and 'CNT=' in WF,'CI 单包编译/自动版本口径未动')
C=rd('package/ztjm-role/files/etc/config/ztjm'); E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
chk(all(k in C for k in ["option ssid_5g 'WDS_AP'","option ntp '172.10.10.254'","option htmode_5g 'HE160'","option ntp_mode 'client'"])
    and 'apply "$r" 0 0 1' in E and 'apply_radio_defaults()' in E,
    'R326 出厂配置口径与 boot force 回灌未动')
OLD='/data/workspace/r326'
S5=[os.path.relpath(os.path.join(dp,f),'resources-5.4/firmware-config') for dp,_,fn in os.walk('resources-5.4/firmware-config') for f in fn]
S6=[os.path.relpath(os.path.join(dp,f),'resources-6.18/firmware-config') for dp,_,fn in os.walk('resources-6.18/firmware-config') for f in fn]
bad=[p for p in S5 if h('resources-5.4/firmware-config/'+p)!=h(OLD+'/resources-5.4/firmware-config/'+p)]
bad+=[p for p in S6 if h('resources-6.18/firmware-config/'+p)!=h(OLD+'/resources-6.18/firmware-config/'+p)]
chk(not bad,'两固件仓红线快照逐字节未改（5.4 %d / 6.18 %d 文件）'%(len(S5),len(S6)))
chk(all(k in I5 and k in I6 for k in ['ztjm-latest-fetch','ZTJM_STRICT','option ssid_5g \'WDS_AP\'']),
    '接线补丁主件仍为单包固定清单 + 4 条 R326 硬断言')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R327 复核通过：职责边界收口 / 12 页去重 2 表 / 3 真实工具 / 上下铺开 / 不变量 全部可复验')
PY
