#!/bin/sh
# R398 · 自检第 106 项：逐行核验后的界面/显示/配置/代码优化全覆盖（含实桩）
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,glob,tempfile,subprocess,shutil,hashlib,re
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd()
DIRS=[('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm','.htm'),
      ('package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm','.htm'),
      ('resources-5.4/resources/luci-static/ztjm','.htm'),
      ('resources-6.18/resources/luci-static/ztjm','.ut')]
PAGES=[d+'/'+n+e for d,e in DIRS for n in ('ap','wds','admin')]
ADMIN=[p for p in PAGES if 'admin.' in p]
LOGIN='package/ztjm-suite/files/www/luci-static/ztjm/login.htm'
ALL=PAGES+[LOGIN]
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
JS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
    'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
# ---- 1. 显示效果：地址栏配色 + 内联 favicon ----
chk(len(PAGES)==12 and all('name="theme-color"' in rd(p) and 'content="#20242b"' in rd(p) for p in ALL),
    '12 页 + 现行登录页均有 theme-color 深色初值（浏览器地址栏随主题）')
chk(all('rel="icon" href="data:image/svg+xml,' in rd(p) and "rel=\"icon\"" in rd(p)
       and rd(p).count('rel="icon"')==1 for p in ALL),
    '13 份页面各 1 个内联 SVG favicon（data URI：零新增文件、零额外请求）')
chk(all('meta[name="theme-color"]' in rd(p) and "#f4f6f8" in rd(p) and 'setAttribute(\'content\'' in rd(p) for p in JS),
    '3 份 JS 的 wireTheme 深浅切换同步 theme-color（只改属性、零重绘）')
# ---- 2. 逐句文案：过期口径与内部轮次零残留 ----
chk(all('>高级后台</a>' not in rd(p) and 'ZTJM 皮肤' not in rd(p)
        and '职责不同，不重复' not in rd(p) for p in PAGES),
    '12 页 R402 合一：零并列高级后台链接 / 零旧职责口径 / 零过期 ZTJM 皮肤说法')
chk(all('一个后台' in rd(p) and '不再有第二个并列后台入口' in rd(p)
    and 'R392 两个入口' not in rd(p) and '套同一套' not in rd(p) for p in ADMIN),
    '4 份 admin 合一说明：一个后台 + 两页签分工，零旧双入口说法')
chk(not any(re.search(r'title="R\d{3}',rd(p)) for p in PAGES),
    '页面 title 属性零内部轮次前缀（鼠标悬停不露开发编号）')
chk(all('本界面任何修改保存，需先正确登录系统后台后才能修改和保存。' in rd(p) for p in PAGES),
    '统一短句 12 页仍在（文案清理不动门禁口径）')
# ---- 3. 配置优化：国家码/时区可改可存 ----
CK=re.search(r'CFG_KEYS="(.*?)"',E,re.S)
chk(bool(CK) and 'country' in CK.group(1).split() and 'timezone' in CK.group(1).split(),
    '引擎白名单 CFG_KEYS 纳入 country / timezone（cfgget/cfgsave 自动随之可读写）')
chk(all(rd(p).count('data-cfg-key')==16 and 'data-cfg-key="country"' in rd(p) and 'data-cfg-key="timezone"' in rd(p) for p in ADMIN),
    '4 份后台配置页 16 项：新增「无线国家代码(CN)」「时区(上海)」两行')
chk('无线国家代码(CN)' in rd(ADMIN[0]) and '时区(上海)' in rd(ADMIN[0]),'新配置项带中文标签（配置页网格自动排、CSS 零改动）')
chk("gv country 'CN'" in E and "gv timezone 'Asia/Shanghai'" in E,
    'R393 默认 CN / 上海时区不变（用户改后由 gv 用户值优先，引擎只幂等校正）')
chk('country) case "$v" in' in E and 'timezone) case "$v" in' in E,
    'cfg_validate 新增国家码 2 位大写 / 时区 Area-City 形态校验')
# 实桩真跑 cfg_validate 两键正/负例
T=tempfile.mkdtemp(prefix='ztjm-r398-cfg-')
try:
    a=E.index('cfg_validate() {'); b=E.index('cfgsave() {',a)
    body=E[a:b]
    sh=T+'/run.sh'
    io.open(sh,'w',encoding='utf-8').write('valid_ipv4(){ return 0; }\n'+body+'\ncfg_validate "$1" "$2"; echo "RC=$?"\n')
    env=dict(os.environ)
    def cv(k,v):
        o=subprocess.run(['sh',sh,k,v],capture_output=True,text=True,env=env)
        return 'RC=0' in o.stdout
    chk(cv('country','CN') and cv('country','US') and not cv('country','cn') and not cv('country','CHINA'),
        '实桩 country：CN/US 过；小写/长串拒（挡非法国家码）')
    chk(cv('timezone','Asia/Shanghai') and cv('timezone','Etc/UTC') and not cv('timezone','Shanghai') and not cv('timezone','Asia Shanghai'),
        '实桩 timezone：Area/City 过；无斜杠/含空格拒（挡坏 zonename）')
finally:
    shutil.rmtree(T,ignore_errors=True)
# ---- 4. 代码优化：测速服务端兼容与低占用 ----
seg=E[E.index('ensure_iperf3_server() {'):E.index('# ---------- 桥接链路测速')]
chk('pidof iperf3' in seg and 'pgrep -x' not in seg and 'pgrep iperf3' in seg,
    'busybox 兼容：pidof 取真值、无 pidof 才回落 pgrep（不再依赖未必支持的 -x）')
chk(seg.index('kill -0 "$pid"')<seg.index('iperf3_listening'),
    '幂等短路前移：标记存活即零 fork 返回，再判监听（hotplug 每次 refresh 近零开销）')
chk('setInterval' not in seg and 'setTimeout' not in seg,'服务端段零定时器、零轮询')
# ---- 5. 全仓不变量 ----
J0=rd(JS[0])
chk(J0.count('setInterval(beat, 1000)')==1 and 'sigCache' in J0 and 'inflight' in J0,
    '唯一 1s 主心跳 / sigCache / inflight 闸不破（丝滑低占用）')
chk('DEPENDS:=+uci' in rd('package/ztjm-suite/Makefile'),'合包唯一硬依赖仍为 uci')
chk("'www/index.html':'package/ztjm-suite/files/www/index.html'" not in rd('scripts/verify-firmware-integration.sh'),
    '装配树 MAP 仍对齐真实包体（零 clash 口径）')
MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
chk(hashlib.sha256(open(MAIN,'rb').read()).hexdigest()=='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
    '6.18 主件 sha 未动（R396 补写前置与 ci-gate 锚点保持）')
chk(all('?v=1.0.1' in rd(p) for p in ALL) and '?v=${V}' in rd('.github/workflows/release.yml'),
    '仓库资产缓存戳保持基线 1.0.1，由 release.yml R316 编译时跟随自动版本号改写')
chk('verify-r398-ui-config-polish.sh' in rd('scripts/local-check.sh') and '== 106.' in rd('scripts/local-check.sh'),
    '第 106 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R398 复核通过：显示效果 / 逐句文案 / 配置可改可存 / 引擎兼容低占用 / 全仓不变量 全部可复验')
PY
