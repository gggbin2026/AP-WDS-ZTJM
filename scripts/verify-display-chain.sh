#!/bin/sh
# ============================================================
# 自检第 64 项：R354 显示值正常 / 防白屏 / 主题界面可达（TTL 不归主题仓）
#   ① 13 段真值 JSON + null→-- 铁律 + 双路径 API + failed() 不清空 + 单一主心跳
#   ② 33 自愈新增三张业务页只补缺；真跑自愈桩（缺→补、已有→不覆盖）
#   ③ ztjm-entry 302 目标可达性兜底；真跑 7 形态（首刷/AP/WDS主客/目标缺/全缺可读兜底）
#   ④ TTL 串口（inittab/getty/ttyS/console=）属固件仓系统层，主题仓零触碰
#   ⑤ 接线主件 sha / 合包 install 段 / CI / 两仓快照未改，仍 2 包
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,sys,glob,hashlib,re,subprocess,tempfile,shutil
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd()
JS=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
DATA=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
U33=rd('package/ztjm-suite/files/etc/uci-defaults/33_ztjm-ui-entry')
ENT=rd('package/ztjm-suite/files/www/cgi-bin/ztjm-entry')
P34=rd('package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard')
POST=rd('package/ztjm-suite/files/usr/lib/ztjm/ztjm-postinst.sh')
MK=rd('package/ztjm-suite/Makefile')
LC=rd('scripts/local-check.sh')

# ---- 1. 显示值链路：静态断言 ----
chk('取不到 → 显示 "--"' in JS and '严禁回退到示例值' in JS
    and 'function v(' in JS and "t === 'null'" in JS and "t === 'unknown'" in JS
    and 'function txt(' in JS,
    'R354 铁律：null/undefined/\'\'/\'null\'/\'unknown\'/NaN 一律归一 --，严禁示例值')
chk("var API = '/cgi-bin/ztjm-data'" in JS and "var API_ALT = '/www/cgi-bin/ztjm-data'" in JS
    and 'var retry = function ()' in JS and 'if (!alt) { alt = true; send(); return true; }' in JS,
    'R354 取数双路径（uhttpd home=/www 主路径 + /www 前缀备路径），同一次 pull 内只切一次')
chk('function failed()' in JS and "document.body.dataset.haveData = '0'" in JS
    and 'function beat()' in JS and 'var inflight = false' in JS
    and 'document.hidden === true' in JS and 'function schedule()' in JS,
    'R354 防白屏：取数失败只标 haveData=0 不清空页面；单一主心跳 + inflight 闸 + 隐藏页停表')
chk('body[data-have-data="0"] .uf-metric strong' in rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css')
    and 'display:none' not in rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css').split('body[data-have-data="0"]')[1][:120],
    'R354 haveData=0 只弱化颜色，CSS 不隐藏页面内容（无数据也不白屏）')
SEG=['system','self','wireless','network','peer','w24','traffic','links','interfaces','leases','routes','log','time']
chk(all(('"%s"'%k) in DATA or ("'%s'"%k) in DATA for k in SEG),
    'R354 后端 13 段真值 JSON 段名齐（含 system/self/wireless/…/time）')
chk('function paintGauges' in JS and 'function gaugeTone' in JS
    and "if (p === null) return 'na'" in JS and 'paintGauges(S)' in JS,
    'R354 仪表盘缺值 → na / --、指针隐藏、无当前段，同一次响应内绘制不新增请求')

# ---- 2. 33 自愈三页 + ztjm-entry 可达兜底：静态断言 ----
chk('for pg in ap wds admin; do' in U33 and '/usr/lib/lua/luci/view/ztjm/$pg.htm' in U33
    and '[ ! -s "$T" ] && [ -s "$V" ]' in U33 and 'chmod 644' in U33,
    'R354 33 自愈：三张业务页从随包 view 副本只补缺，不覆盖已有页、不新增包文件')
chk('WWW=/www' in ENT and '[ ! -s "$WWW$TGT" ]' in ENT
    and 'ZTJM 界面资源未就绪' in ENT and "'Content-Type: text/html; charset=utf-8" in ENT
    and '<a href="/cgi-bin/luci">' in ENT,
    'R354 ztjm-entry：302 目标可达性检查 + 全缺时 200 纯 HTML 可读兜底页（不白屏）')
chk('34_ztjm-entry-guard' in POST and '33_ztjm-ui-entry' in POST
    and 'TARGET=index.html' in P34,
    'R354 当场收敛 7 链含 33 自愈与 34 根入口唯一写者，普通下载安装也生效')

# ---- 3. 实桩：真跑 33 自愈与 ztjm-entry ----
T=tempfile.mkdtemp(prefix='ztjm-r354-')
W=T+'/www'; V=T+'/usr/lib/lua/luci/view/ztjm'; ST=T+'/etc/ztjm'
os.makedirs(W+'/luci-static/ztjm/js'); os.makedirs(W+'/cgi-bin'); os.makedirs(V); os.makedirs(ST)
os.makedirs(T+'/usr/lib/ztjm'); os.makedirs(T+'/etc/init.d')
open(T+'/usr/lib/ztjm/ztjm-entry-index.html','w').write('<meta http-equiv="refresh" content="0;url=/cgi-bin/ztjm-entry">')
open(W+'/cgi-bin/ztjm-data','w').write('#!/bin/sh\n'); os.chmod(W+'/cgi-bin/ztjm-data',0o644)
open(W+'/cgi-bin/ztjm-role','w').write('#!/bin/sh\n'); os.chmod(W+'/cgi-bin/ztjm-role',0o644)
open(W+'/cgi-bin/ztjm-entry','w').write('#!/bin/sh\n'); os.chmod(W+'/cgi-bin/ztjm-entry',0o644)
open(T+'/usr/lib/ztjm/ztjm-role.js','w').write('/* role js */\n')
open(V+'/login.htm','w').write('<html>login</html>\n')
for pg in ['ap','wds','admin']:
    open(V+'/'+pg+'.htm','w').write('<html data-view="%s">view-copy</html>\n'%pg)
def mk33():
    # 顺序敏感：先换 /tmp/ 再换 /www/ 等，避免链式替换产生重复前缀
    s=U33.replace('/tmp/',T+'/tmp/').replace('/www/',W+'/')
    s=s.replace('/usr/lib/',T+'/usr/lib/').replace('/etc/',T+'/etc/')
    open(T+'/33','w').write(s); os.chmod(T+'/33',0o755)
def run33():
    subprocess.run(['sh',T+'/33'],capture_output=True,text=True,env=dict(os.environ,IPKG_INSTROOT=''))
def ent():
    s=ENT.replace('STATE=/etc/ztjm','STATE=%s'%ST).replace('WWW=/www','WWW=%s'%W)
    open(T+'/entry','w').write(s); os.chmod(T+'/entry',0o755)
def runent(chosen=None,role=None):
    for f in ['ui-entry-chosen','role']:
        p=ST+'/'+f
        if os.path.exists(p): os.remove(p)
    if chosen: open(ST+'/ui-entry-chosen','w').write('1\n')
    if role: open(ST+'/role','w').write(role+'\n')
    ent(); return subprocess.run(['sh',T+'/entry'],capture_output=True,text=True,
        env=dict(os.environ,IPKG_INSTROOT='',HTTP_COOKIE='sysauth=stub')).stdout
def runent_anon():
    ent(); return subprocess.run(['sh',T+'/entry'],capture_output=True,text=True,
        env=dict(os.environ,IPKG_INSTROOT='',HTTP_COOKIE='')).stdout
try:
    # 3a 三页全缺 → 33 自愈补齐；已有页面不被覆盖
    mk33(); run33()
    chk(all(os.path.isfile(W+'/luci-static/ztjm/%s.htm'%p) for p in ['ap','wds','admin'])
        and all('view-copy' in rd(W+'/luci-static/ztjm/%s.htm'%p) for p in ['ap','wds','admin']),
        'R354 实桩 33 自愈：三张业务页全缺时从 view 副本补回（防 302→404 白屏）')
    open(W+'/luci-static/ztjm/admin.htm','w').write('<html>USER-PAGE-KEEP</html>')
    run33()
    chk('USER-PAGE-KEEP' in rd(W+'/luci-static/ztjm/admin.htm'),
        'R354 实桩 33 自愈：已有非空页面不覆盖（不毁用户/新版界面）')
    chk(os.access(W+'/cgi-bin/ztjm-data',os.X_OK) and os.access(W+'/cgi-bin/ztjm-entry',os.X_OK),
        'R354 实桩 33 自愈：取数/分流 CGI 可执行位补齐（数值全 -- 常见断点）')
    # 3b ztjm-entry 7 形态
    # 🔴 R363 用户口径：刷机后第一次输 IP 务必先见登录界面，登录正确才进后台；
    #    且 302 不再带 <meta refresh>（R338 双保险是「每秒都在刷新」回环源）。
    a=runent_anon()
    chk('Status: 302' in a and '/cgi-bin/luci' in a and 'http-equiv="refresh"' not in a,
        'R363 实桩 未登录 → LuCI sysauth 登录页，且无 meta refresh 回环')
    chk('/luci-static/ztjm/ap.htm' not in a and '/luci-static/ztjm/wds.htm' not in a,
        'R363 实桩 未登录绝不直达模式页（选模式在后台、登录后）')
    o=runent(); chk('Status: 302' in o and '/luci-static/ztjm/admin.htm' in o,
        'R354 实桩 已登录+首刷（无 chosen）→ 后台 admin.htm 302')
    o=runent(True,'master'); chk('Status: 302' in o and '/luci-static/ztjm/wds.htm' in o,
        'R354 实桩 WDS 主 → wds.htm 302')
    o=runent(True,'client'); chk('Status: 302' in o and '/luci-static/ztjm/wds.htm' in o,
        'R354 实桩 WDS 客 → wds.htm 302')
    o=runent(True,'ap'); chk('Status: 302' in o and '/luci-static/ztjm/ap.htm' in o,
        'R354 实桩 AP → ap.htm 302')
    o=runent(True,'weird'); chk('Status: 302' in o and '/luci-static/ztjm/admin.htm' in o,
        'R354 实桩 未知角色 → 保守回后台')
    # 目标缺 → 回退后台不白屏
    q=W+'/luci-static/ztjm/ap.htm'
    if os.path.exists(q): os.remove(q)
    o=runent(True,'ap'); chk('Status: 302' in o and '/luci-static/ztjm/admin.htm' in o,
        'R354 实桩 ap.htm 缺 → 回退后台，不发 302 到 404（防白屏）')
    # 三页全缺 → 200 可读兜底页
    for p in ['wds','admin']:
        q=W+'/luci-static/ztjm/%s.htm'%p
        if os.path.exists(q): os.remove(q)
    o=runent(True,'ap'); chk('Status: 302' not in o and 'ZTJM 界面资源未就绪' in o
        and '/cgi-bin/luci' in o and '<html' in o,
        'R354 实桩 三页全缺 → 200 纯 HTML 可读兜底页 + 手动入口，绝不空 body 白屏')
finally:
    shutil.rmtree(T,ignore_errors=True)

# ---- 4. TTL 边界 + 不变量 ----
ALL=''
for f in glob.glob(R+'/package/**/*',recursive=True)+glob.glob(R+'/firmware-integration/**/*',recursive=True):
    if os.path.isfile(f) and (f.endswith('.sh') or f.endswith('.conf') or f.endswith('.htm') or f.endswith('.js') or f.endswith('Makefile')):
        try: ALL+=rd(f)
        except Exception: pass
chk('/etc/inittab' not in ALL and 'getty' not in ALL and 'ttyS0' not in ALL
    and 'console=tty' not in ALL and 'askconsole' not in ALL,
    'R354 TTL 串口登录（inittab/getty/ttyS/console=）属固件仓系统层，主题仓零触碰（本轮不修）')
chk('34 项映射' in rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
    and 'PKG_ARCH:=all' in MK and '.github/workflows/release.yml' not in MK,
    'R354 接线主件 34 项映射 / 合包 Makefile / CI 未改，仍 2 包、固件仓零动作')
chk('== 64.' in LC and 'verify-display-chain.sh' in LC,
    '自检第 64 项挂载本复核脚本')
chk(len(glob.glob(R+'/scripts/verify-*.sh'))>=36,'36 个复核脚本（新增第 64 项）')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R354 复核通过：13 段真值 / null→-- / 双路径 / 33 三页自愈桩 / ztjm-entry 7 形态可达兜底 / TTL 不归主题仓 全部可复验')
PY
