#!/bin/sh
# 第 122 项：R413 逐行逐句核验 —— 刷机后「入口→模式页→系统后台→取数→页签」全链闭环
# 静态语法 + 真跑 CGI + 真渲染三模式 × 登录态，零网络、零 SDK 依赖。
python3 - <<'PY'
import os,sys,io,re,glob,json,subprocess,tempfile,shutil,time,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd(); WS='/data/workspace'
COMMON='package/ztjm-theme-common/files'
PKGS={'ap':'ztjm-theme-ap','wds-master':'ztjm-theme-wds-master','wds-client':'ztjm-theme-wds-client'}
JS=rd(COMMON+'/www/luci-static/ztjm/js/ztjm.js')
CGI=COMMON+'/www/cgi-bin/ztjm-data'
LG=rd('修改日志.md'); RM=rd('README.md'); DOC=rd('docs/三包分模式架构-现行口径.md')
GN=rd('scripts/gen-release-notes.sh'); LED=rd('scripts/patch-ledger.json')

# ===== 1. 逐文件静态核验：Makefile install 源/目标 / 页面引用 / 语法 =====
for tag,pkg in PKGS.items():
    mk=rd('package/'+pkg+'/Makefile')
    srcs=re.findall(r'\$\(INSTALL_(?:DATA|BIN)\) ([^ ]+) ',mk)
    chk(len(srcs)==11,'%s Makefile 装 11 个文件（实测 %d）'%(tag,len(srcs)))
    for s in srcs:
        f=('package/'+s.replace('$(TOPDIR)/package/ztjm/','') if '$(TOPDIR)' in s
           else 'package/'+pkg+'/'+s.lstrip('./'))
        chk(os.path.isfile(f) or os.path.isfile(os.path.join(R,f)),'%s 装机源存在：%s'%(tag,f))
    blk=mk[mk.index('define Package/'+pkg+'/install'):mk.index('endef',mk.index('define Package/'+pkg+'/install'))]
    bad=[l for l in blk.splitlines()[1:] if l.strip() and not l.startswith('\t') and not l.strip().startswith('#')]
    chk(not bad,'%s install 块无顶格无 TAB 行（#59 missing separator 免疫）'%tag)
    for htm in glob.glob('package/'+pkg+'/files/www/luci-static/ztjm/*.htm'):
        h=rd(htm)
        for ref in re.findall(r'(?:href|src)="(/luci-static/ztjm/[^"?]+)',h):
            chk(os.path.isfile(COMMON+'/www'+ref) or os.path.isfile('package/'+pkg+'/files/www'+ref),
                '%s 引用资源随包：%s'%(tag,ref))
    ent='package/'+pkg+'/files/www/cgi-bin/ztjm-entry'
    chk(subprocess.run(['sh','-n',ent]).returncode==0,'%s ztjm-entry sh 语法通过'%tag)
    # 入口 CGI 两种形态真跑：副本的 WWW 指向临时 www 桩（路径等价，产品文件零改动）
    ET='/tmp/ztjm-r413-entry'; shutil.rmtree(ET,ignore_errors=True); os.makedirs(ET+'/www/luci-static/ztjm')
    for f in ['ap.htm','wds.htm','admin.htm']: io.open(ET+'/www/luci-static/ztjm/'+f,'w',encoding='utf-8').write('<html>ok</html>')
    ec=rd(ent).replace('WWW=/www','WWW='+ET+'/www')
    io.open(ET+'/entry','w',encoding='utf-8').write(ec)
    for qs,expect in [('','/luci-static/ztjm/'+('ap.htm' if tag=='ap' else 'wds.htm')),('admin=1','/luci-static/ztjm/admin.htm')]:
        env=dict(os.environ,QUERY_STRING=qs)
        o=subprocess.run(['sh',ET+'/entry'],capture_output=True,text=True,env=env).stdout
        chk('Status: 302 Found' in o and 'Location: '+expect in o,
            '%s 入口 %s → 302 %s'%(tag,qs or '默认',expect))
chk(subprocess.run(['sh','-n',CGI]).returncode==0,'ztjm-data CGI sh 语法通过')
chk(subprocess.run(['node','--check',COMMON+'/www/luci-static/ztjm/js/ztjm.js'],capture_output=True).returncode==0,
    'ztjm.js node --check 语法通过')

# ===== 2. CGI 真跑：13 段 JSON 合法 / 权威 authed / 网络页签真值 =====
for f in ['/tmp/ztjm-data.cache','/tmp/ztjm-data.ts']:
    try: os.remove(f)
    except OSError: pass
shutil.rmtree('/tmp/ztjm-data.lock',ignore_errors=True)
out=subprocess.run(['sh',CGI],capture_output=True,text=True,
                   env=dict(os.environ,HTTP_COOKIE='sysauth_http=demo')).stdout
try:
    d=json.loads(out[out.index('{'):])
    chk(len(d)==13,'CGI 真跑输出 13 段：%s'%','.join(sorted(d.keys())))
    chk(d['system']['authed'] is True,'HTTP_COOKIE 含 HttpOnly sysauth_http → authed=true（权威真值）')
    chk(isinstance(d['interfaces'],list) and isinstance(d['routes'],list),
        'interfaces / routes 为数组（R413 不再恒空；真跑 %d 接口 / %d 路由）'%(len(d['interfaces']),len(d['routes'])))
    chk(all(set(('name','proto','ip','mac','rx','tx'))<=set(x) for x in d['interfaces']),
        '接口行字段齐（name/proto/ip/mac/rx/tx）')
    chk(all(set(('dst','gw','dev','metric'))<=set(x) for x in d['routes']),
        '路由行字段齐（dst/gw/dev/metric）')
except Exception as e:
    chk(False,'CGI 真跑输出合法 JSON（%s）'%e)
    d=None

# ===== 3. 前端真渲染：三模式 × 模式页/后台 × HttpOnly 登录态 =====
try:
    from playwright.sync_api import sync_playwright
    W='/tmp/ztjm-r413-e2e'; shutil.rmtree(W,ignore_errors=True)
    AUTH={'v':True}
    def build(tag):
        www=W+'/'+tag+'/www'
        for src in [R+'/'+COMMON+'/www',R+'/package/'+PKGS[tag]+'/files/www']:
            for dp,_,fs in os.walk(src):
                rel=os.path.relpath(dp,src); td=www if rel=='.' else os.path.join(www,rel)
                os.makedirs(td,exist_ok=True)
                for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
        return www
    class H(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            p=self.path.split('?')[0]
            if p=='/cgi-bin/ztjm-data':
                x=json.loads(json.dumps(d or {})); x['system']['authed']=AUTH['v']
                b=json.dumps(x,ensure_ascii=False).encode(); self.send_response(200)
                self.send_header('Content-Type','application/json'); self.send_header('Content-Length',str(len(b)))
                self.end_headers(); self.wfile.write(b); return
            if p.startswith('/cgi-bin/luci/admin/'):
                self.send_response(404); self.send_header('Content-Length','0'); self.end_headers(); return
            return super().do_GET()
        def log_message(self,*a): pass
    def run(tag,page,authed,port):
        AUTH['v']=authed
        srv=http.server.ThreadingHTTPServer(('127.0.0.1',port),functools.partial(H,directory=build(tag)))
        threading.Thread(target=srv.serve_forever,daemon=True).start()
        with sync_playwright() as p:
            br=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
            ctx=br.new_context(viewport={'width':1440,'height':900})
            ctx.add_init_script('window.__iv=0,window.__req=0; var _si=window.setInterval;'
                'window.setInterval=function(){window.__iv++;return _si.apply(window,arguments)};'
                'var _x=window.XMLHttpRequest; window.XMLHttpRequest=function(){window.__req++;return new _x()};')
            pg=ctx.new_page(); errs=[]; pg.on('pageerror',lambda e:errs.append(str(e)))
            pg.goto('http://127.0.0.1:%d/luci-static/ztjm/%s'%(port,page),wait_until='domcontentloaded')
            pg.wait_for_timeout(1200 if not authed else 6800)
            landed=pg.url.split('/')[-1].split('?')[0]
            res={'landed':landed,'have':pg.evaluate("document.body.dataset.haveData"),
                 'iv':pg.evaluate('window.__iv'),'req':pg.evaluate('window.__req'),
                 'errs':errs,'undef':pg.evaluate("document.body.innerHTML.indexOf('undefined')>=0"),
                 'tabs':0,'panes':pg.evaluate("document.querySelectorAll('[data-pane]').length")}
            if landed==page:
                tabs=pg.evaluate("Array.prototype.slice.call(document.querySelectorAll('[data-tab]'))")
                res['tabs']=len(tabs)
                # 逐点页签，核 is-on 互斥
                ok=True
                for i in range(len(tabs)):
                    pg.evaluate("(i)=>document.querySelectorAll('[data-tab]')[i].click()",i)
                    st=pg.evaluate("()=>({on:document.querySelectorAll('[data-tab].is-on').length,"
                                   "pane:document.querySelectorAll('[data-pane].is-on').length})")
                    if st['on']!=1 or st['pane']!=1: ok=False
                res['tabok']=ok
                res['filled']=pg.evaluate("()=>Array.prototype.slice.call(document.querySelectorAll('[data-k]')).filter(function(e){return e.textContent!=='--'}).length")
            br.close()
        srv.shutdown(); return res
    port=8860
    for tag in PKGS:
        mode='ap.htm' if tag=='ap' else 'wds.htm'
        a=run(tag,mode,True,port); port+=1
        chk(a['landed']==mode and a['have']=='1' and not a['errs'] and not a['undef'] and a['iv']==1,
            '%s 模式页：落地=%s / 真值=%s / 定时器=%s / 无 JS 报错与 undefined'%(tag,a['landed'],a['have'],a['iv']))
        chk(a['filled']>0 and a['req']<=10,
            '%s 模式页 data-k 填充 %s 项 / 6.8s 请求 %s 次无堆积'%(tag,a['filled'],a['req']))
        b=run(tag,'admin.htm',True,port); port+=1
        chk(b['landed']=='admin.htm' and b['have']=='1' and not b['errs'] and not b['undef'] and b['iv']==1,
            '%s 后台(HttpOnly 已登录)：落地=%s / 真值=%s / 定时器=%s / 无报错'%(tag,b['landed'],b['have'],b['iv']))
        chk(b['tabs']==6 and b['panes']==6 and b.get('tabok'),'%s 后台六页签 %s/6 逐点互斥切换'%(tag,b['tabs']))
        u=run(tag,'admin.htm',False,port); port+=1
        chk(u['landed']=='login.htm','%s 真未登录 → 被挡到登录页（门禁未失效）'%tag)
    shutil.rmtree(W,ignore_errors=True)
except Exception as e:
    chk(False,'真渲染全链可用（异常：%s）'%e)

# ===== 4. 现行不变量与分工口径 =====
chk(JS.count('setInterval(')==1 and 'setInterval(beat, 1000)' in JS,'唯一 1s 主心跳')
chk('function authGate(d)' in JS and 'authGate(d);' in JS and 'S.authed === true || S.authed === false' in JS,
    'R413 门禁由首拉权威 system.authed 判定（HttpOnly 不误弹）')
chk('inflight' in JS and 'sigCache' in JS and 'fireFileTransfer();' in JS and 'x.timeout = 1200;' in JS,
    'inflight / sigCache / R411 探测让首屏 / 1200ms 超时不破')
chk('需固件仓提供测速能力' in JS and 'R397：WDS 主/客两端' not in JS,
    'R412 测速分工口径不破')
chk(all('首次取数收尾后一次串行能力探测' in rd(p) for p in glob.glob('package/ztjm-theme-*/files/www/luci-static/ztjm/admin.htm')),
    '三份后台页探测触发文案与 R411 现行一致')
chk('## R413' in LG or 'R413 补记' in LG,'唯一日志含 R413 逐行核验补记')
HIST=rd('docs/更新日志-完整历史.md')
chk('R413' in HIST and 'R413' in DOC and 'R413' in HIST and 'R413' in LED,
    '完整历轮 / 现行总纲 / 台账同步 R413')
lc=rd('scripts/local-check.sh')
chk('verify-r413-boot-e2e.sh' in lc and '== 122.' in lc,'第 122 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R413 逐行核验通过：三包装机源/语法 / CGI 13 段真值 / 登录门禁正反 / 三模式×后台真渲染 / 不变量与全仓口径')
PY
