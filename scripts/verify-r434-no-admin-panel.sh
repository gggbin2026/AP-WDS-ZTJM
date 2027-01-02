#!/bin/sh
# R434 · 零独立后台面板 / 真 LuCI 后台 + 仿 UBNT 主题界面 现行总护栏
#   静态契约（装机树零 admin / 真 LuCI 入口 / JS 零面板接口）
#   + 入口 CGI 六形态真桩 + ap.htm 浏览器真渲染（4 网口卡 / 无独立后台徽标）。
python3 - <<'PY'
import os,re,sys,subprocess,tempfile,shutil,glob,hashlib,io,json,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd()
P='package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm'
V='package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm'
CGI='package/ztjm-suite/files/www/cgi-bin/ztjm-entry'
CTRL='package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/controller/ztjm.lua'
JS=[P+'/js/ztjm.js',
    'package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
    'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
PAGES=sorted(set(glob.glob('package/**/luci-static/ztjm/*.htm',recursive=True)
               +glob.glob('package/**/luci-static/ztjm/*.ut',recursive=True)
               +glob.glob('package/**/view/ztjm/*.htm',recursive=True)
               +glob.glob('resources-*/**/luci-static/ztjm/*.htm',recursive=True)
               +glob.glob('resources-*/**/luci-static/ztjm/*.ut',recursive=True)))

# ---- 1. 装机树零独立后台面板 ----
admins=[p for p in PAGES if re.search(r'/(admin\.(htm|ut))$',p)]
chk(not admins,'装机树无 admin.htm/admin.ut 独立后台面板（实得 %d）'%len(admins))
chk(not [p for p in glob.glob('package/**',recursive=True) if os.path.isfile(p) and 'admin.htm' in rd(p)],
    'package/ 下无文件再引用 admin.htm（含 Makefile / CGI / JS / 注释）')
chk('template("ztjm/admin")' not in rd(CTRL) and 'entry({"ztjm", "admin"}' not in rd(CTRL),
    'LuCI 控制器不再注册 admin 模板入口')

# ---- 2. 仿 UBNT 主题界面：侧栏「系统后台」直达真 LuCI ----
side=[p for p in PAGES if '/ap.' in p or '/wds.' in p]
chk(len(side)>=8,'仿 UBNT 主题界面页在位（ap/wds 共 %d 份）'%len(side))
bad=[p for p in side if 'href="/cgi-bin/ztjm-entry?admin=1"' not in rd(p)]
chk(not bad,'每份模式页侧栏都走 R435 显式登录闸 ?admin=1（缺 %d）'%len(bad))
chk(not [p for p in side if 'admin.htm' in rd(p)],'模式页零 admin.htm 残留链接')
mainpages=[P+'/ap.htm',P+'/wds.htm',V+'/ap.htm',V+'/wds.htm']
chk(all('data-cfg-dirty' not in rd(p) for p in mainpages),
    '主包 4 页无独立面板「未保存 N 条」徽标（未保存提示归真 LuCI）')
chk(all('data-pwd-go' not in rd(p) and 'href="/cgi-bin/ztjm-entry?admin=1">去系统后台修改' in rd(p) for p in mainpages),
    '默认密码提示「去修改」改为真后台静态链接（无 JS 接口）')
chk('value="/cgi-bin/luci/"' in rd('package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm')
    and "location.replace('/cgi-bin/luci/')" in rd('package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm')
    and "sessionStorage.getItem('ztjm-authed')==='1'" in rd('package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm'),
    '登录页 redir / 跳转指向真 LuCI 后台；R435 已登录回流不闪登录界面')

# ---- 3. JS 零面板接口、四态与心跳仍在 ----
for j in JS:
    t=rd(j); nm=os.path.basename(os.path.dirname(os.path.dirname(j)))
    dead=['cfgSave','pwdSave','gateAllow','GATE_MSG','authGate','wireTabsAndConfig','requireLogin','markAdmin','/luci-static/ztjm/admin.htm']
    chk(not [k for k in dead if k in t], nm+'/ztjm.js：面板配置/密码/门禁接口全部退役')
    live=["rows.forEach(function (r)","r.operstate === 'down'","'未连接'","sp < 1000","'已连接'",
          "var API = '/cgi-bin/ztjm-data'",'function beat()','portIconSvg','PORT_SOCKET','PORT_PLUG']
    chk(all(k in t for k in live), nm+'/ztjm.js：13 段取数 / 网口四态 / 唯一心跳 / 两态 SVG 全在')
chk(len(set(hashlib.sha256(open(p,'rb').read()).hexdigest() for p in JS))==1,
    'R434 四份 ztjm.js 统一为一份源码（两个内核同款界面逻辑）')
chk('setInterval(' in rd(JS[0]) and rd(JS[0]).count('setInterval(')==1,'唯一 1s 主心跳未拆')

# ---- 4. 入口 / 收敛链：后台意图直达真 LuCI ----
c=rd(CGI)
chk('ADMIN=/cgi-bin/luci/' in c and 'LUCI=/cgi-bin/luci/' in c
    and 'LOGIN=/luci-static/ztjm/login.htm' in c
    and 'redir "$LOGIN"' in c and '/cgi-bin/*) : ;;' in c,
    '主入口 CGI：显式后台意图 → 未登录弹登录页 / 已登录落真后台；CGI 目标不做静态页判定')
for p in glob.glob('package/ztjm-theme-*/files/www/cgi-bin/ztjm-entry'):
    chk('ADMIN=/cgi-bin/luci/' in rd(p) and 'TGT="$LOGIN"' in rd(p),'%s 入口 CGI 同口径'%p.split('/')[1])
chk('for pg in ap wds; do' in rd('package/ztjm-suite/files/etc/uci-defaults/33_ztjm-ui-entry'),
    '33 自愈只补 ap/wds 两页，不再补后台面板')
chk('admin.htm' not in rd('package/ztjm-suite/files/usr/sbin/ztjm-fix-ui'),
    'ztjm-fix-ui 检查清单不再要求 admin 页')
chk(all('admin.htm' not in rd(p) for p in glob.glob('package/ztjm-theme-*/Makefile')),
    '三套模式包 Makefile 不再装机 admin.htm')

# ---- 5. 入口 CGI 六形态真桩 ----
T=tempfile.mkdtemp(prefix='ztjm-r434-')
try:
    ST=T+'/state'; os.makedirs(ST); W=T+'/www'; os.makedirs(W+'/luci-static/ztjm')
    for pg in ['ap','wds']: io.open(W+'/luci-static/ztjm/'+pg+'.htm','w').write('<html>ztjm</html>')
    io.open(W+'/luci-static/ztjm/login.htm','w').write('<html>login</html>')
    cp=T+'/entry'
    io.open(cp,'w',encoding='utf-8').write(c.replace('STATE=/etc/ztjm','STATE='+ST).replace('WWW=/www','WWW='+W))
    os.chmod(cp,0o755)
    def go(cookie='',qs='',role='ap',referer=''):
        io.open(ST+'/role','w').write(role+'\n')
        r=subprocess.run(['sh',cp],capture_output=True,text=True,
            env=dict(os.environ,HTTP_COOKIE=cookie,QUERY_STRING=qs,HTTP_REFERER=referer))
        m=re.search(r'Location: (\S+)',r.stdout); return (m.group(1) if m else ''),r.stdout
    chk(go('')[0]=='/luci-static/ztjm/ap.htm','真桩① 裸根 IP 未登录 → 默认 AP 界面（免登录）')
    chk(go('',role='master')[0]=='/luci-static/ztjm/wds.htm','真桩② 角色 master → WDS 界面')
    chk(go('',qs='admin=1')[0]=='/luci-static/ztjm/login.htm' and os.path.isfile(ST+'/login-pending'),
        '真桩③ ?admin=1 未登录 → 一次 302 到主题登录页（必弹登录界面）+ login-pending')
    chk(go('sysauth_http=stub')[0]=='/cgi-bin/luci/' and not os.path.isfile(ST+'/login-pending'),
        '真桩④ 已登录（HttpOnly cookie）→ 真系统后台，标记消费无回环')
    chk(go('sysauth_http=stub',qs='admin=1')[0]=='/cgi-bin/luci/','真桩⑤ 已登录 + 显式后台 → 真系统后台')
    chk(go('',referer='http://x/cgi-bin/luci')[0]=='/luci-static/ztjm/login.htm','真桩⑥ 登录回流 referer 但无会话 → 仍弹登录界面（R435 免登录凭据收紧）')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 6. ap.htm 浏览器真渲染（4 网口卡 / 无独立后台徽标 / 真后台入口）----
try:
    from playwright.sync_api import sync_playwright
    SIM='/data/workspace/.r405sim/ap.json'
    W2=tempfile.mkdtemp(prefix='ztjm-r434-render-')
    def merge(src,www):
        for dp,_,fs in os.walk(src):
            rel=os.path.relpath(dp,src); td=www if rel=='.' else os.path.join(www,rel)
            os.makedirs(td,exist_ok=True)
            for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
    merge('package/ztjm-theme-common/files/www',W2)
    merge('package/luci-theme-ap-wds-ztjm/files/www',W2)
    data=io.open(SIM,encoding='utf-8').read()
    class H(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            if self.path.split('?')[0]=='/cgi-bin/ztjm-data':
                b=data.encode(); self.send_response(200)
                self.send_header('Content-Type','application/json'); self.send_header('Content-Length',str(len(b)))
                self.end_headers(); self.wfile.write(b); return
            return super().do_GET()
        def log_message(self,*a): pass
    class S(http.server.HTTPServer): allow_reuse_address=True
    srv=S(('127.0.0.1',8899),functools.partial(H,directory=W2))
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as p:
        br=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        pg=br.new_page(viewport={'width':1440,'height':1000})
        errs=[]; pg.on('pageerror',lambda e: errs.append(str(e)))
        pg.goto('http://127.0.0.1:8899/luci-static/ztjm/ap.htm',wait_until='load')
        pg.wait_for_timeout(1600)
        r=pg.evaluate('''() => ({
          cards: document.querySelectorAll('.port-card').length,
          states: Array.from(document.querySelectorAll('.port-state')).map(x=>x.textContent),
          lows: document.querySelectorAll('.port-speed[data-low="1"]').length,
          badge: document.querySelectorAll('[data-cfg-dirty]').length,
          luci: document.querySelectorAll('a[href="/cgi-bin/ztjm-entry?admin=1"]').length,
          admin: document.querySelectorAll('a[href*="admin.htm"]').length,
          iv: window.setInterval.toString().length
        })''')
        chk(r['cards']==4 and r['states'].count('已连接')>=1,'真渲染：4 张网口卡（含已连接/未连接四态）')
        chk(r['luci']>=1 and r['admin']==0,'真渲染：侧栏登录闸入口在位、零 admin.htm 链接')
        chk(r['badge']==0 and not errs,'真渲染：无独立后台未保存徽标 / 无 JS 报错 %s'%(errs[:2]))
        br.close()
    srv.shutdown()
except Exception as e:
    chk(False,'真渲染实桩执行异常：'+str(e)[:160])

chk('verify-r434-no-admin-panel.sh' in rd('scripts/local-check.sh') and '== 143.' in rd('scripts/local-check.sh'),
    '自检第 143 项已挂本护栏')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R434 复核通过：零独立后台面板 / 真 LuCI 入口 / JS 零面板接口 / CGI 六形态真桩 / 界面真渲染')
PY
