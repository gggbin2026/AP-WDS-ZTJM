#!/bin/sh
# R435 · 6.18 进系统后台必弹登录界面 / 已登录回流不反复重登 / 零独立面板回归
#   静态契约 + 入口 CGI 七形态真桩 + 登录页浏览器真渲染（含 R423 会话标记双形态）。
python3 - <<'PY'
import os,re,sys,subprocess,tempfile,shutil,glob,io,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
GATE='/cgi-bin/ztjm-entry?admin=1'; LUCI='/cgi-bin/luci/'; LOGIN='/luci-static/ztjm/login.htm'
CGI='package/ztjm-suite/files/www/cgi-bin/ztjm-entry'
LG=['package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm',
    'package/ztjm-suite/files/www/luci-static/ztjm/login.htm']
PAGES=sorted(set(glob.glob('package/**/luci-static/ztjm/*.htm',recursive=True)
               +glob.glob('package/**/luci-static/ztjm/*.ut',recursive=True)
               +glob.glob('package/**/view/ztjm/*.htm',recursive=True)
               +glob.glob('resources-*/**/luci-static/ztjm/*.htm',recursive=True)
               +glob.glob('resources-*/**/luci-static/ztjm/*.ut',recursive=True)))
side=[p for p in PAGES if '/ap.' in p or '/wds.' in p]

# ---- 1. 侧栏统一走登录闸，零裸跳 / 零独立面板 ----
chk(len(side)>=8,'仿 UBNT 主题界面页在位（ap/wds 共 %d 份）'%len(side))
bad=[p for p in side if 'href="'+GATE+'"' not in rd(p)]
chk(not bad,'每份模式页「系统后台」都走显式登录闸 ?admin=1（缺 %d）'%len(bad))
chk(not [p for p in side if 'href="/cgi-bin/luci/"' in rd(p)],'无模式页再裸跳 /cgi-bin/luci/（6.18 ucode 不弹主题登录页的根因）')
chk(not [p for p in side if 'admin.htm' in rd(p)],'零 admin.htm 独立面板残留')
main=[p for p in side if 'luci-theme-ap-wds-ztjm' in p]
chk(all('href="'+GATE+'">去系统后台修改' in rd(p) for p in main[:4]),
    '默认密码提示「去修改」同样走登录闸')

# ---- 2. 入口 CGI：未登录必弹登录页 + 缺页回退 + 5.4 快速放行 ----
c=rd(CGI)
chk('LOGIN=/luci-static/ztjm/login.htm' in c and 'ADMIN=/cgi-bin/luci/' in c,
    '入口 CGI 同时定义登录页与真后台目标')
chk('if [ -s "$WWW$LOGIN" ]; then redir "$LOGIN"; else redir "$LUCI"; fi' in c,
    '未登录 → 主题登录页；登录页缺 → 回退 LuCI 原生 sysauth 登录页（防 302→404 白屏）')
chk(': > "$STATE/login-pending"' in c and 'rm -f "$STATE/login-pending"' in c and 'TGT=$ADMIN' in c,
    'login-pending 写/消费闭环，登录后落真后台')
chk('*sysauth=*|*sysauth_http=*)' in c and '/cgi-bin/*) : ;;' in c,
    '5.4 sysauth(path=/) 已登录直接放行；6.18 cookie path 收不到由登录页标记补位')
for p in glob.glob('package/ztjm-theme-*/files/www/cgi-bin/ztjm-entry'):
    t=rd(p); chk('LOGIN=/luci-static/ztjm/login.htm' in t and 'TGT="$LOGIN"' in t,
        '%s 独立包入口 admin=1 → 登录页'%p.split('/')[1])

# ---- 3. 登录页：未登录必显示 / 已登录回流不闪 / 口令仍归 LuCI ----
for p in LG:
    t=rd(p); nm=os.path.basename(os.path.dirname(os.path.dirname(p)))
    chk("sessionStorage.getItem('ztjm-authed')==='1'" in t
        and t.index("sessionStorage.getItem('ztjm-authed')==='1'") < t.index('</head>'),
        nm+'/login.htm：head 内已登录回流判定（不闪登录界面）')
    chk('value="/cgi-bin/luci/"' in t and "encodeURIComponent('/cgi-bin/luci/')" in t
        and "location.replace('/cgi-bin/luci/')" in t,
        nm+'/login.htm：hidden redir / fetch 提交 / 成功跳转三处统一真后台')
    chk('sessionStorage.setItem(\'ztjm-authed\',\'1\')' in t and 'function fail(reason)' in t
        and "removeItem('ztjm-authed')" in t,
        nm+'/login.htm：R423 标记只在成功分支写、失败分支清')
    chk('method="post" action="/cgi-bin/luci"' in t and 'luci_username' in t and 'luci_password' in t
        and '不保存任何口令' in t,
        nm+'/login.htm：口令校验仍归 LuCI 标准 sysauth，主题仓不存不写不鉴权')
    chk('R435' in t and '没有独立静态面板' in t, nm+'/login.htm：R435 口径文案在位')

# ---- 4. 入口 CGI 七形态真桩 ----
T=tempfile.mkdtemp(prefix='ztjm-r435-')
try:
    ST=T+'/state'; os.makedirs(ST); W=T+'/www'; os.makedirs(W+'/luci-static/ztjm')
    for pg in ['ap','wds']: io.open(W+'/luci-static/ztjm/'+pg+'.htm','w').write('<html>ztjm</html>')
    LP=W+LOGIN
    cp=T+'/entry'
    io.open(cp,'w',encoding='utf-8').write(c.replace('STATE=/etc/ztjm','STATE='+ST).replace('WWW=/www','WWW='+W))
    os.chmod(cp,0o755)
    def go(cookie='',qs='',role='ap',referer='',have_login=True):
        io.open(ST+'/role','w').write(role+'\n')
        if have_login:
            if not os.path.isfile(LP): io.open(LP,'w').write('<html>login</html>')
        else:
            if os.path.isfile(LP): os.remove(LP)
        r=subprocess.run(['sh',cp],capture_output=True,text=True,
            env=dict(os.environ,HTTP_COOKIE=cookie,QUERY_STRING=qs,HTTP_REFERER=referer))
        m=re.search(r'Location: (\S+)',r.stdout); return (m.group(1) if m else ''),r.stdout
    chk(go('')[0]=='/luci-static/ztjm/ap.htm','真桩① 裸根 IP → 默认 AP 界面（免登录，不受登录闸影响）')
    chk(go('',qs='admin=1')[0]==LOGIN and os.path.isfile(ST+'/login-pending'),
        '真桩② 6.18 点「系统后台」未登录 → 302 主题登录页（必弹登录界面）+ login-pending')
    chk(go('',qs='admin=1',have_login=False)[0]=='/cgi-bin/luci/',
        '真桩③ 登录页资源缺失 → 回退 LuCI 原生登录页，不发 302 到 404')
    io.open(LP,'w').write('<html>login</html>')
    chk(go('sysauth=stub')[0]=='/cgi-bin/luci/' and not os.path.isfile(ST+'/login-pending'),
        '真桩④ 5.4 sysauth(path=/) 已登录 → 直达真后台，标记消费无回环')
    chk(go('sysauth=stub',qs='admin=1')[0]=='/cgi-bin/luci/',
        '真桩⑤ 5.4 已登录 + 显式后台 → 直达真后台（不再输密码）')
    chk(go('sysauth_http=stub',qs='admin=1')[0]=='/cgi-bin/luci/',
        '真桩⑥ 6.18 会话 cookie 到达 CGI 时同样直达真后台')
    chk(go('',referer='http://x/cgi-bin/luci')[0]==LOGIN,
        '真桩⑦ 登录回流 referer 但无会话 → 仍弹登录界面（referer 不作免登录凭据）')
    chk(go('sysauth_http=stub',referer='http://x/cgi-bin/luci')[0]=='/cgi-bin/luci/',
        '真桩⑧ 登录回流 referer + 已签会话 → 真后台（不被弹回模式页）')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 5. 登录页浏览器真渲染：未登录显示表单 / 已登录回流直落后台 ----
try:
    from playwright.sync_api import sync_playwright
    W2=tempfile.mkdtemp(prefix='ztjm-r435-render-')
    def merge(src,www):
        for dp,_,fs in os.walk(src):
            rel=os.path.relpath(dp,src); td=www if rel=='.' else os.path.join(www,rel)
            os.makedirs(td,exist_ok=True)
            for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
    merge('package/ztjm-theme-common/files/www',W2)
    class H(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            if self.path.startswith('/cgi-bin/luci/'):
                b=b'<html><body>LUCI-BACKEND-STUB</body></html>'; self.send_response(200)
                self.send_header('Content-Length',str(len(b))); self.end_headers(); self.wfile.write(b); return
            return super().do_GET()
        def log_message(self,*a): pass
    class S(http.server.HTTPServer): allow_reuse_address=True
    srv=S(('127.0.0.1',8898),functools.partial(H,directory=W2))
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as p:
        br=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        pg=br.new_page(viewport={'width':1440,'height':1000})
        errs=[]; pg.on('pageerror',lambda e: errs.append(str(e)))
        pg.goto('http://127.0.0.1:8898/luci-static/ztjm/login.htm',wait_until='load')
        pg.wait_for_timeout(300)
        r=pg.evaluate('''() => ({
          form: !!document.querySelector('#ztjm-login-form'),
          user: (document.querySelector('[name="luci_username"]')||{}).value,
          pwd: !!document.querySelector('[name="luci_password"]'),
          visible: !!document.querySelector('.ztjm-login') && getComputedStyle(document.querySelector('.ztjm-login')).display!=='none',
          redir: (document.querySelector('[name="redir"]')||{}).value,
          mark: sessionStorage.getItem('ztjm-authed')
        })''')
        chk(r['form'] and r['visible'] and r['pwd'] and r['user']=='root' and r['redir']=='/cgi-bin/luci/' and r['mark'] is None,
            '真渲染 A（未登录）：登录界面真的显示，含账号/密码/登录按钮，redir=真后台')
        chk(not errs,'真渲染 A 无 JS 报错 %s'%(errs[:2]))
        pg2=br.new_page(viewport={'width':1440,'height':1000})
        pg2.add_init_script("try{sessionStorage.setItem('ztjm-authed','1')}catch(e){}")
        pg2.goto('http://127.0.0.1:8898/luci-static/ztjm/login.htm',wait_until='load')
        pg2.wait_for_timeout(600)
        chk('cgi-bin/luci/' in pg2.url and 'LUCI-BACKEND-STUB' in pg2.content(),
            '真渲染 B（R423 已登录回流）：不闪登录界面，直接进真 LuCI 后台（不反复重登）')
        br.close()
    srv.shutdown()
except Exception as e:
    chk(False,'真渲染实桩执行异常：'+str(e)[:160])

chk('verify-r435-login-gate.sh' in rd('scripts/local-check.sh') and '== 144.' in rd('scripts/local-check.sh'),
    '自检第 144 项已挂本护栏')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R435 复核通过：侧栏登录闸 / 未登录必弹登录界面 / 缺页回退 / 已登录不重登 / 浏览器双形态真渲染')
PY
