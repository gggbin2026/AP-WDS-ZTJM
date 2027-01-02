#!/bin/sh
# R436 · 界面互通与主题可用性总护栏（真后台套皮 / 双向菜单 / 登录闸 / 深浅色）
#   静态契约 + menu.d 合并真值 + 根入口 CGI 真桩 + 浏览器真渲染（深浅色切换 / 登录表单 / 侧栏闸）。
python3 - <<'PY'
import os,re,sys,json,subprocess,tempfile,shutil,glob,hashlib,io,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
GATE='/cgi-bin/ztjm-entry?admin=1'; LUCI='/cgi-bin/luci/'; LOGIN='/luci-static/ztjm/login.htm'
CMN='package/ztjm-theme-common/files'; SUI='package/ztjm-suite/files'
MENUS=[CMN+'/usr/share/luci/menu.d/ztjm-mode-link.json', SUI+'/usr/share/luci/menu.d/ztjm-mode-link.json']
VIEWS=[CMN+'/www/luci-static/resources/view/ztjm/mode.js', SUI+'/www/luci-static/resources/view/ztjm/mode.js']
CSS=[CMN+'/www/luci-static/ztjm/css/cascade.css',
     'package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
     'resources-5.4/resources/luci-static/ztjm/css/cascade.css',
     'resources-6.18/resources/luci-static/ztjm/css/cascade.css']
JS=CMN+'/www/luci-static/ztjm/js/ztjm.js'
PAGES=sorted(set(glob.glob('package/**/luci-static/ztjm/*.htm',recursive=True)
               +glob.glob('package/**/luci-static/ztjm/*.ut',recursive=True)
               +glob.glob('package/**/view/ztjm/*.htm',recursive=True)
               +glob.glob('resources-*/**/luci-static/ztjm/*.htm',recursive=True)
               +glob.glob('resources-*/**/luci-static/ztjm/*.ut',recursive=True)))
side=[p for p in PAGES if '/ap.' in p or '/wds.' in p]

# ---- 1. 真后台 → 模式界面：menu.d 菜单 + 零接口重定向视图 ----
for p in MENUS:
    try: j=json.load(open(p,encoding='utf-8'))
    except Exception as e: chk(False, p+' 不是合法 menu.d JSON: '+str(e)); continue
    chk('admin/ztjm/mode' in j and j['admin/ztjm/mode']['action']=={'type':'view','path':'ztjm/mode'}
        and 'admin/ztjm' in j and j['admin/ztjm']['action']['type']=='firstchild'
        and '返回仿 UBNT 模式界面' in j['admin/ztjm/mode']['title'],
        os.path.basename(os.path.dirname(os.path.dirname(p)))+'/menu.d：真后台菜单「返回仿 UBNT 模式界面」挂在 admin 树')
chk(len(set(hashlib.sha256(open(p,'rb').read()).hexdigest() for p in MENUS))==1,'两份 menu.d 菜单定义逐字节一致')
for p in VIEWS:
    t=rd(p)
    chk("location.replace('/cgi-bin/ztjm-entry')" in t and "'require view'" in t
        and 'data-tab' not in t and 'data-cfg-' not in t and '/cgi-bin/ztjm-role?' not in t,
        os.path.basename(os.path.dirname(os.path.dirname(p)))+'/mode.js：只重定向回根入口，零面板/接口/按钮')
chk(len(set(hashlib.sha256(open(p,'rb').read()).hexdigest() for p in VIEWS))==1,'两份重定向视图逐字节一致')
for p in ['package/ztjm-suite/Makefile']+glob.glob('package/ztjm-theme-*/Makefile'):
    t=rd(p)
    chk('ztjm-mode-link.json' in t and 'resources/view/ztjm/mode.js' in t,
        p.split('/')[1]+' Makefile：菜单与视图均进包')
chk('ztjm-mode-view.js' in rd('package/ztjm-suite/Makefile')
    and 'ztjm-mode-view.js' in rd(SUI+'/etc/uci-defaults/33_ztjm-ui-entry'),
    '合包带自愈副本 + 33 只补缺（半包也不空菜单）')

# ---- 2. 模式界面 → 真后台（经登录闸）零回归 ----
chk(len(side)>=8 and all('href="'+GATE+'"' in rd(p) for p in side),
    '%d 份仿 UBNT 模式界面侧栏「系统后台」全部走登录闸'%len(side))
chk(not [p for p in side if 'admin.htm' in rd(p)],'模式界面零独立面板残留')
chk(not [f for f in glob.glob('package/**',recursive=True) if os.path.isfile(f) and 'admin.htm' in rd(f)],
    'package/ 下无文件引用 admin.htm')

# ---- 3. 6.18 登录闸与真后台落点不破 ----
CGI=rd(SUI+'/www/cgi-bin/ztjm-entry')
chk('if [ -s "$WWW$LOGIN" ]; then redir "$LOGIN"; else redir "$LUCI"; fi' in CGI
    and 'ADMIN=/cgi-bin/luci/' in CGI and ': > "$STATE/login-pending"' in CGI,
    '入口 CGI：未登录必弹主题登录页 / 缺页回退 LuCI 原生登录 / 登录后落真后台')
for p in [CMN+'/www/luci-static/ztjm/login.htm', SUI+'/www/luci-static/ztjm/login.htm']:
    t=rd(p)
    chk("sessionStorage.getItem('ztjm-authed')==='1'" in t
        and 'value="/cgi-bin/luci/"' in t and "location.replace('/cgi-bin/luci/')" in t
        and '没有独立静态面板' in t and 'href="/cgi-bin/luci/"' in t,
        os.path.basename(os.path.dirname(os.path.dirname(p)))+'/login.htm：登录界面/回流放行/真后台落点/已有会话直链齐')
chk(len(set(hashlib.sha256(open(p,'rb').read()).hexdigest()
    for p in [CMN+'/www/luci-static/ztjm/login.htm',SUI+'/www/luci-static/ztjm/login.htm']))==1,
    '两份登录页逐字节一致')

# ---- 4. 主题可用性：版本戳 / 深浅色 / 切换 JS / 登录页样式 ----
chk(all('.lg-direct{' in rd(p) for p in CSS),'4 处 CSS 均有「已有会话直链」样式（深浅色共用变量）')
chk('html[data-theme="light"]' in rd(CSS[0]) and 'color-scheme' in rd(CSS[0]),
    'cascade.css 亮/暗双主题与 color-scheme 在位')
chk('function wireTheme()' in rd(JS) and "safeStep('theme', wireTheme)" in rd(JS)
    and "localStorage.setItem('ztjm-theme', t)" in rd(JS),
    'ztjm.js 深浅色切换接线在 boot 链上（未被精简误删）')
chk(len([p for p in PAGES if 'cascade.css?v=1.0.1' in rd(p)])>=15,
    '15 份页面 CSS 版本戳在位（升级后强刷一次即生效）')
chk(len(set(hashlib.sha256(open(p,'rb').read()).hexdigest()
    for p in [JS,'package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
              'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
              'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']))==1,
    'R434 四份 ztjm.js 仍统一为一份源码')
# 34 单写者：最小模板不强套皮，真后台沿用固件 UBNT 皮（不破坏菜单/插件）
G34=rd(SUI+'/etc/uci-defaults/34_ztjm-entry-guard')
chk('ZTJM_LUCI_FULL_TEMPLATE' in G34 and 'mediaurlbase' in G34,
    '34 唯一写者：只在完整模板真值下归一 mediaurlbase，真后台固件 UBNT 皮不被空壳接管')
# 固件仓真后台导航（本地联检可找到时才断言）
FW=['/data/workspace/OPENWRT6.18NSS-RAX3000Q-VS010/nwrt/files/usr/lib/lua/luci/view/admin_nwrt/overview.htm',
    '/data/workspace/OPNWRT5.4-WDS-AP-RAX3000Q-VS010/vs010-custom/sourcebuild/files/usr/lib/lua/luci/view/admin_vs010/overview.htm']
hit=[p for p in FW if os.path.isfile(p) and 'nw-nav-back' in rd(p) and 'href="/"' in rd(p)]
chk(len(hit)==2,'两固件仓真后台 UBNT 导航条均有「↩ 返回运行界面」（href=/ → 根入口 → 模式界面）')

# ---- 5. menu.d 合并 + 根入口 CGI 真桩：双向链路闭环 ----
tree={}
for p in MENUS+[SUI+'/usr/share/luci/menu.d/ztjm-zh-cn.json']:
    tree.update(json.load(open(p,encoding='utf-8')))
chk(set(['admin/ztjm','admin/ztjm/mode','admin/ztjm/role']).issubset(tree),
    'menu.d 合并树含真后台菜单节点（uhttpd/LuCI 实际读取口径）')
T=tempfile.mkdtemp(prefix='ztjm-r436-')
try:
    ST=T+'/state'; os.makedirs(ST); W=T+'/www'; os.makedirs(W+'/luci-static/ztjm')
    for pg in ['ap','wds']: io.open(W+'/luci-static/ztjm/'+pg+'.htm','w').write('<html>ztjm</html>')
    io.open(W+LOGIN,'w').write('<html>login</html>')
    cp=T+'/entry'
    io.open(cp,'w',encoding='utf-8').write(CGI.replace('STATE=/etc/ztjm','STATE='+ST).replace('WWW=/www','WWW='+W))
    os.chmod(cp,0o755)
    def go(cookie='',qs='',role='ap'):
        io.open(ST+'/role','w').write(role+'\n')
        r=subprocess.run(['sh',cp],capture_output=True,text=True,
            env=dict(os.environ,HTTP_COOKIE=cookie,QUERY_STRING=qs))
        m=re.search(r'Location: (\S+)',r.stdout); return m.group(1) if m else ''
    chk(go('') == '/luci-static/ztjm/ap.htm','真桩① 刷机后输 IP（role=ap）→ AP 模式界面，免登录')
    chk(go('',role='master') == '/luci-static/ztjm/wds.htm','真桩② role=master → WDS 模式界面（该模式界面）')
    chk(go('',qs='admin=1') == LOGIN,'真桩③ 模式界面点「系统后台」未登录 → 必弹登录界面')
    chk(go('sysauth=stub',qs='admin=1') == LUCI,'真桩④ 已登录 → 真系统后台')
    chk(re.search(r"location\.replace\('(/cgi-bin/ztjm-entry)'\)",rd(VIEWS[0])).group(1) in ['/cgi-bin/ztjm-entry'],
        '真桩⑤ 真后台菜单视图重定向回根入口（闭环回到模式界面）')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 6. 浏览器真渲染：模式界面深浅色 + 侧栏闸 + 登录页 ----
try:
    from playwright.sync_api import sync_playwright
    SIM='/data/workspace/.r405sim/ap.json'
    W2=tempfile.mkdtemp(prefix='ztjm-r436-render-')
    def merge(src,www):
        for dp,_,fs in os.walk(src):
            rel=os.path.relpath(dp,src); td=www if rel=='.' else os.path.join(www,rel)
            os.makedirs(td,exist_ok=True)
            for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
    merge(CMN+'/www',W2); merge('package/ztjm-theme-ap/files/www',W2)
    data=io.open(SIM,encoding='utf-8').read()
    class H(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            if self.path.split('?')[0]=='/cgi-bin/ztjm-data':
                b=data.encode(); self.send_response(200); self.send_header('Content-Type','application/json')
                self.send_header('Content-Length',str(len(b))); self.end_headers(); self.wfile.write(b); return
            return super().do_GET()
        def log_message(self,*a): pass
    class S(http.server.HTTPServer): allow_reuse_address=True
    srv=S(('127.0.0.1',8897),functools.partial(H,directory=W2))
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as p:
        br=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        pg=br.new_page(viewport={'width':1440,'height':900})
        errs=[]; pg.on('pageerror',lambda e: errs.append(str(e)))
        pg.goto('http://127.0.0.1:8897/luci-static/ztjm/ap.htm',wait_until='load')
        pg.wait_for_timeout(1200)
        r=pg.evaluate('''() => ({theme:document.documentElement.getAttribute('data-theme'),
          gate:document.querySelectorAll('a[href="/cgi-bin/ztjm-entry?admin=1"]').length,
          admin:document.querySelectorAll('a[href*="admin.htm"]').length,
          cards:document.querySelectorAll('.port-card').length,
          data:document.body.dataset.haveData, toggle:!!document.querySelector('[data-theme-toggle]')})''')
        chk(r['data']=='1' and r['cards']==4 and not errs,'真渲染 A：AP 模式界面 13 段真值出数 / 4 网口卡 / 无 JS 报错')
        chk(r['gate']>=1 and r['admin']==0 and r['toggle'],'真渲染 A：侧栏登录闸在位 / 零独立面板 / 深浅色按钮在位')
        t0=pg.evaluate("document.documentElement.getAttribute('data-theme')")
        pg.click('[data-theme-toggle]'); pg.wait_for_timeout(200)
        t2=pg.evaluate("[document.documentElement.getAttribute('data-theme'),localStorage.getItem('ztjm-theme')]")
        chk(t2[0]!=t0 and t2[0]==t2[1] and t2[0] in ('light','dark'),
            '真渲染 B：点切换真的换深浅色并记忆（主题可用性，%s→%s）'%(t0,t2[0]))
        pg2=br.new_page(viewport={'width':1440,'height':900})
        pg2.goto('http://127.0.0.1:8897/luci-static/ztjm/login.htm',wait_until='load')
        pg2.wait_for_timeout(300)
        r2=pg2.evaluate('''() => ({form:!!document.querySelector('#ztjm-login-form'),
          direct:(document.querySelector('.lg-direct')||{}).getAttribute?.('href'),
          mark:sessionStorage.getItem('ztjm-authed')})''')
        chk(r2['form'] and r2['direct']==LUCI and r2['mark'] is None,
            '真渲染 C（未登录）：登录界面必显示 + 已有会话直链指真后台')
        br.close()
    srv.shutdown(); shutil.rmtree(W2,ignore_errors=True)
except Exception as e:
    chk(False,'真渲染实桩执行异常：'+str(e)[:160])

chk('verify-r436-theme-interop.sh' in rd('scripts/local-check.sh') and '== 145.' in rd('scripts/local-check.sh'),
    '自检第 145 项已挂本护栏')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R436 复核通过：双向菜单 / 登录闸 / 深浅色主题 / 真后台 UBNT 皮 / 根入口闭环 / 浏览器真渲染')
PY
