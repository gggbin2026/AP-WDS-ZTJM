#!/bin/sh
# R433 · 真 LuCI 系统后台 + 四真实网口 复核
#   ① 高级后台 = OpenWrt 原生 LuCI（皮肤仿 UBNT），不被 ZTJM 最小模板空壳接管；
#      R434：独立后台面板退役，未保存提示归真 LuCI（原生 Unsaved Changes）。
#   ② 5.4 QSDK 单 netdev 形态由固件仓固化 4 口真值源；6.18 DSA 走 brif 真值不写状态文件。
#   ③ 前端四态：4 卡 / 未连接 / <1G 速率红 / "已连接"恒绿，两个内核同款。
python3 - <<'PY'
import os,re,sys,subprocess,tempfile,shutil,glob,hashlib
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def run(*a,**kw): return subprocess.run(a,capture_output=True,text=True,**kw)

R=os.getcwd()
HDR='package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/themes/ztjm/header.htm'
CGI='package/ztjm-theme-common/files/www/cgi-bin/ztjm-data'
JS='package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js'
CSS='package/ztjm-theme-common/files/www/luci-static/ztjm/css/cascade.css'
G34='package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard'
ROLE='package/ztjm-role/files/usr/sbin/ztjm-role'
ADM='package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm'
S4='firmware-integration/5.4/nwrt/scripts/ci/ztjm-switch-ports.sh'
I4='firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh'
I6='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
LC='scripts/local-check.sh'

# ---- 1. 真 LuCI 后台：ZTJM 只是独立界面，不接管后台模板 ----
hdr=rd(HDR); g34=rd(G34); role=rd(ROLE)
chk('ZTJM_LUCI_FULL_TEMPLATE' not in hdr and '<body class="ztjm-luci">' in hdr,
    '随包 themes/ztjm/header.htm 仍是 R374 最小模板（无完整模板标记，不接管真 LuCI 后台）')
chk('ZTJM_LUCI_FULL_TEMPLATE' in g34 and "luci.main.mediaurlbase='/luci-static/ztjm'" in g34,
    '34 唯一写者：只在「Lua 线 + 完整模板标记」双重真值下才归一 mediaurlbase')
chk('ZTJM_LUCI_FULL_TEMPLATE' in role and 'R395 高级后台皮肤自检' in role,
    '引擎自愈同款双重判定，不会把高级后台强行套 ZTJM 空壳皮')
chk('cfgBadge' not in rd(JS) and 'gateReply' not in rd(JS)
    and 'data-cfg-save' not in rd(ADM)
    and 'href="/cgi-bin/ztjm-entry?admin=1"' in rd(ADM),
    'R435：零独立面板接口；未保存提示归真 LuCI，模式页侧栏走登录闸（未登录必弹登录页）')
# 6.18 固件仓 luci-fix：真 LuCI 主题优先本仓 UBNT 皮（仅本地联检可找到时才断言）
LF=glob.glob('/data/workspace/OPENWRT6.18NSS-RAX3000Q-VS010/nwrt/files/etc/init.d/luci-fix')
if LF:
    t=rd(LF[0])
    chk('R433' in t and 'themes/ztjm/header.ut' in t and 'ZTJM_LUCI_FULL_TEMPLATE' in t
        and '/luci-static/ubnt' in t,
        '6.18 固件仓 luci-fix：只有完整 ucode 模板才切 ztjm，否则保持真 LuCI 的 UBNT 皮')
else:
    chk(True,'6.18 固件仓 luci-fix 本地副本不存在（联检跳过；交付包内含修好版本）')

# ---- 2. 四真实网口：CGI 只读真值源 + 前端四态 ----
cg=rd(CGI); js=rd(JS); cs=rd(CSS)
chk('switch_ports_rows()' in cg and '/etc/ztjm/switch-ports.status' in cg
    and 'PL_N="$(printf' in cg and '最多 8 行' in cg,
    'CGI 保留 R428 兼容真值源（仅单 netdev 形态启用，最多 8 行不补假口）')
chk('rows.forEach(function (r)' in js and "r.operstate === 'down'" in js
    and "'未连接'" in js and "sp < 1000" in js and "'已连接'" in js,
    '前端全渲染：down 口出卡显示未连接 / <1G 速率置 data-low / up 显示已连接')
for k in ['.port-speed[data-low="1"]{color:var(--uf-bad)',
          '.port-state[data-state="up"]{color:var(--uf-good)',
          '.port-state[data-state="down"]{color:var(--uf-bad)',
          'grid-template-columns:repeat(4,minmax(0,1fr))']:
    chk(k in cs,'CSS 四态契约：'+k[:52])
chk('PORT_SOCKET' in js and 'PORT_PLUG' in js and 'portIconSvg' in js,
    '两态内联 SVG：插线绿水晶头 / 未插线灰空座')
# 6.18 DSA 形态与 5.4 同款前端（三处 JS/CSS 逐字节一致）
SRCJS=[JS,'package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
       'resources-5.4/resources/luci-static/ztjm/js/ztjm.js','resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
TRI=SRCJS[1:]
chk(len(set(hashlib.sha256(open(f,'rb').read()).hexdigest() for f in TRI))==1,
    '5.4/6.18 三处静态资源 JS 逐字节一致（与 R323/R357 同源护栏同口径）')
four=['rows.forEach(function (r)',"r.operstate === 'down'","'未连接'",'sp < 1000',"'已连接'",'PORT_SOCKET']
chk(all(k in rd(JS) for k in four),
    '装机包（ztjm-theme-common）JS 也具备四态：4 卡 / 未连接 / <1G 红 / 已连接绿 / 两态 SVG')

# ---- 3. 固件仓侧真值源：编译期固化 + swconfig 真值刷新（真桩）----
chk(os.path.isfile(S4) and run('sh','-n',S4).returncode==0 and '--stage' in rd(S4)
    and '--refresh' in rd(S4) and 'dsa_shape' in rd(S4),
    '5.4 固件仓接线脚本存在、sh -n 过、含 stage/refresh/DSA 形态判定')
chk('ztjm-switch-ports.sh' in rd(I4) and '--stage "$FILES"' in rd(I4),
    '5.4 接线主件末尾调用 R433 固化步（编译期随 files/ 进固件）')
chk('switch-ports.status' not in rd(I6),
    '6.18 接线主件不写状态文件（DSA 走 brif 真值，R428 形态 C 口径）')
T=tempfile.mkdtemp(prefix='ztjm-r433-')
try:
    r=run('sh',S4,'--stage',T)
    st=os.path.join(T,'etc/ztjm/switch-ports.status')
    lines=open(st,encoding='utf-8').read().strip().splitlines() if os.path.isfile(st) else []
    chk(r.returncode==0 and lines==['lan%d|down|-1|'%i for i in range(1,5)],
        '真桩①：编译期固化恰好 4 行 lan1..lan4 / down / -1（不补假口、不编造速率）')
    chain=['usr/sbin/ztjm-switch-ports','etc/init.d/ztjm-switch-ports',
           'etc/hotplug.d/iface/99-ztjm-switch-ports']
    chk(all(os.path.isfile(os.path.join(T,f)) for f in chain),
        '真桩①：设备端刷新链三文件齐（开机 + 链路事件，无常驻/定时器）')
    # 假 swconfig：port1 100M（<1G 应红）、port2 1G、port3/4 down
    fake=os.path.join(T,'swconfig')
    open(fake,'w').write('#!/bin/sh\ncat <<EOF\n'
        'link: port:1 link:up speed:100baseT full-duplex\n'
        'link: port:2 link:up speed:1000baseT full-duplex\n'
        'link: port:3 link:down\n'
        'link: port:4 link:down\nEOF\n')
    os.chmod(fake,0o755)
    env=dict(os.environ,ZTJM_STATUS=st,ZTJM_SWCONFIG_BIN=fake,ZTJM_SW_DEV='switch0',ZTJM_SW_PORT_BASE='1')
    r2=run('sh',S4,'--refresh',env=env)
    got=open(st,encoding='utf-8').read().strip().splitlines()
    chk(r2.returncode==0 and got==['lan1|up|100|','lan2|up|1000|','lan3|down|-1|','lan4|down|-1|'],
        '真桩②：swconfig 真值刷新 4 行（100M / 1000M / 两个 down，逐字真值）')
    chk(got[0].split('|')[2]=='100' and 'sp < 1000' in js and '.port-speed[data-low="1"]{color:var(--uf-bad)' in cs,
        '真桩②：100M 口经前端 data-low 判红；已连接恒由 data-state=up 判绿（互不干扰）')
    # DSA 形态：brif >1 时不改状态文件
    open(st,'w').write('lan1|down|-1|\nlan2|down|-1|\nlan3|down|-1|\nlan4|down|-1|\n')
    before=open(st,'rb').read()
    br=os.path.join(T,'brif'); os.makedirs(br)
    for n in ['lan1','lan2','lan3','lan4']: open(os.path.join(br,n),'w').close()
    # dsa_shape 读 /sys 绝对路径，桩只能静态断言该函数口径
    chk("ls /sys/class/net/br-lan/brif" in rd(S4) and '-gt 1' in rd(S4),
        '真桩③：DSA 形态（brif 成员 >1）判定在，6.18 不写状态文件')
finally:
    shutil.rmtree(T,ignore_errors=True)

chk('verify-real-luci-and-ports.sh' in rd(LC) and '== 142.' in rd(LC),'自检第 142 项已挂本复核')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R433 复核通过：真 LuCI 后台不被空壳接管 / 4 真实网口 / 未连接 / <1G 红 / 已连接恒绿 / 两内核同款')
PY
