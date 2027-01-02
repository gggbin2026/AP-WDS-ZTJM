#!/bin/sh
# 第 126 项：R416 有线网口两态内联 SVG 图标 —— 真渲染 / 状态真值 / 零越界 / 全仓消歧
python3 - <<'PYEOF'
import os,re,sys,io,re,glob,json,shutil,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
R=os.getcwd(); OUT='docs/screenshots'
JS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')
CSS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/css/cascade.css')
RM=rd('README.md'); SR=rd(OUT+'/README.md'); LG=rd('修改日志.md')
TOT=rd('docs/三包分模式架构-现行口径.md'); LED=rd('scripts/patch-ledger.json')
LC=rd('scripts/local-check.sh'); GN=rd('scripts/gen-release-notes.sh')

# ---- 1. 静态：两态 SVG 常量、零外部资源、不变量 ----
for k in ['PORT_SOCKET','PORT_PLUG','function portIconSvg','portIconSvg(st)','ic.className = \'port-icon\'']:
    chk(k in JS,'共享 JS 含两态图标实现：%s'%k)
chk('M11.5 12v6' in JS and 'M6 25h9v3' in JS,'网口座造型：8 针脚 + 阶梯卡扣（参考 RJ45 线描）')
chk('M24 45v10' in JS and 'x="15" y="31"' in JS,'插线态造型：水晶头插入 + 网线引出')
chk(JS.count('<svg')>=1 and '<image' not in JS and 'http' not in JS.split('PORT_SOCKET')[1].split('function portIconSvg')[0],
    'SVG 内联、无 image 外链、无远程资源')
# R439：允许内联 data:image/svg+xml（彩色图标零请求），仍禁 http(s) 外链 / 相对路径图片 / @import
urls=re.findall(r'url\(\s*["\']?([^"\')]+)',CSS)
chk(all(u.startswith('data:image/svg+xml') for u in urls) and '@import' not in CSS,
    'CSS 仅内联 data: SVG（外链图片口径不破）（内联 SVG 允许，外链图片禁止）')
chk('.port-icon{width:44px' in CSS and '.port-icon[data-state="up"]{color:var(--uf-good)}' in CSS,
    'CSS 图标尺寸与 up 绿 / 默认灰两态配色')
chk(JS.count('setInterval(')==1 and 'inflight' in JS and 'sigCache' in JS,'唯一心跳 / inflight / sigCache 不破')
chk('sigOf(rows)' in JS,'网口卡仍以整行真值签名（operstate 变化照常重绘）')
for pkg in ['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']:
    mk=rd('package/%s/Makefile'%pkg)
    chk('DEPENDS:=' not in mk and 'PKG_ARCH:=all' in mk,'%s 零运行期包依赖 / noarch'%pkg)
chk(len([f for f in glob.glob('package/ztjm-theme-common/files/**/*',recursive=True) if os.path.isfile(f)])==12,
    '共享包 12 文件（R437 增系统更新视图+图标 CSS 2 文件）')
chk(all('内联网口图标' in rd(p) for p in glob.glob('package/ztjm-theme-*/files/www/luci-static/ztjm/*.htm') if 'portGrid' in rd(p)),
    '3 份模式页网口说明补「按 operstate 真值显示内联网口图标」消歧')
for f in ['R416-AP界面-深色.png','R416-WDS主界面-深色.png','R416-WDS客界面-深色.png']:
    chk(os.path.getsize(OUT+'/'+f)>50000,'R416 效果图 %s 有效'%f)

# ---- 2. 真渲染三模式：up 插头+网线 / down 空座 / 唯一心跳 / 无报错 ----
try:
    from playwright.sync_api import sync_playwright
    SIM='/data/workspace/.r405sim'; W='/tmp/ztjm-r416-guard'; PORT=8862
    cases=[('ztjm-theme-ap','ap.htm','ap.json'),
           ('ztjm-theme-wds-master','wds.htm','wds-master.json'),
           ('ztjm-theme-wds-client','wds.htm','wds-client.json')]
    class S(http.server.HTTPServer): allow_reuse_address=True
    with sync_playwright() as pw:
        br=pw.chromium.launch(executable_path='/usr/local/bin/chromium',
                              args=['--no-sandbox','--disable-dev-shm-usage'])
        for pkg,page,jf in cases:
            shutil.rmtree(W,ignore_errors=True); www=W+'/www'; os.makedirs(www,exist_ok=True)
            for d in ['package/ztjm-theme-common/files/www','package/'+pkg+'/files/www']:
                for dp,_,fs in os.walk(d):
                    rel=os.path.relpath(dp,d); td=www if rel=='.' else os.path.join(www,rel)
                    os.makedirs(td,exist_ok=True)
                    for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
            data=io.open(os.path.join(SIM,jf),encoding='utf-8').read()
            class H(http.server.SimpleHTTPRequestHandler):
                def do_GET(self):
                    p=self.path.split('?')[0]
                    if p=='/cgi-bin/ztjm-data':
                        b=data.encode(); self.send_response(200); self.send_header('Content-Type','application/json')
                        self.send_header('Content-Length',str(len(b))); self.end_headers(); self.wfile.write(b); return
                    if p.startswith('/cgi-bin/luci/admin/'):
                        self.send_response(404); self.send_header('Content-Length','0'); self.end_headers(); return
                    if p=='/cgi-bin/ztjm-role':
                        b=b'{"ok":false}'; self.send_response(200); self.send_header('Content-Length',str(len(b)))
                        self.end_headers(); self.wfile.write(b); return
                    return super().do_GET()
                def log_message(self,*a): pass
            srv=S(('127.0.0.1',PORT),functools.partial(H,directory=www))
            threading.Thread(target=srv.serve_forever,daemon=True).start()
            ctx=br.new_context(viewport={'width':1440,'height':900},color_scheme='dark')
            ctx.add_init_script("try{localStorage.setItem('ztjm-theme','dark')}catch(e){};window.__iv=0;var _si=window.setInterval;window.setInterval=function(){window.__iv++;return _si.apply(window,arguments)};")
            ctx.add_cookies([{'name':'sysauth_http','value':'demo','domain':'127.0.0.1','path':'/'}])
            pg=ctx.new_page(); errs=[]
            pg.on('pageerror',lambda e: errs.append(str(e)))
            pg.goto('http://127.0.0.1:%d/luci-static/ztjm/%s'%(PORT,page),wait_until='domcontentloaded')
            pg.wait_for_function("document.body.dataset.haveData==='1'",timeout=15000)
            res=pg.evaluate("""(function(){
              var out=[]; document.querySelectorAll('.port-card').forEach(function(c){
                var i=c.querySelector('.port-icon'), s=i&&i.querySelector('svg.port-svg');
                out.push({st:i?i.getAttribute('data-state'):null,
                  color:i?getComputedStyle(i).color:null,
                  rects:s?s.querySelectorAll('rect').length:0,
                  plug:s?s.innerHTML.indexOf('M24 45v10')>=0:false,
                  pins:s?s.innerHTML.indexOf('M11.5 12v6')>=0:false,
                  ext:s?(s.innerHTML.indexOf('http')>=0||s.innerHTML.indexOf('<image')>=0):true});
              });
              return {ports:out,iv:window.__iv,bg:getComputedStyle(document.body).backgroundImage,
                      k:document.querySelectorAll('[data-k]').length};
            })()""")
            ups=[x for x in res['ports'] if x['st']=='up']; downs=[x for x in res['ports'] if x['st']=='down']
            print('  [真渲染 %s] up=%d down=%d / up-rects=%s / down-rects=%s / 心跳=%d / data-k=%d / pageerror=%s'%(
                pkg,len(ups),len(downs),[x['rects'] for x in ups],[x['rects'] for x in downs],res['iv'],res['k'],errs or '无'))
            chk(len(res['ports'])==4 and len(ups)==3 and len(downs)==1,'%s 4 个网口、3 up / 1 down 与模拟真值一致'%pkg)
            chk(all(x['rects']==2 and x['plug'] and x['pins'] and not x['ext'] for x in ups),
                '%s up 态：网口座+水晶头两 rect、网线引出、8 针脚、零外链'%pkg)
            chk(all(x['rects']==1 and not x['plug'] and x['pins'] and not x['ext'] for x in downs),
                '%s down 态：仅空网口座一 rect、无插头、零外链'%pkg)
            chk(all(x['color']!=downs[0]['color'] for x in ups),'%s up 绿 / down 灰 配色可区分'%pkg)
            chk(res['iv']==1 and res['bg']=='none' and not errs and res['k']>0,
                '%s 唯一心跳 / 纯色底 / 无 JS 报错 / 13 段 data-k 在位'%pkg)
            ctx.close(); srv.shutdown(); srv.server_close()
        # 状态切换实桩：同页把 lan4 也改 up，验证按真值重绘（sigCache 不挡）
        d=json.loads(io.open(os.path.join(SIM,'ap.json'),encoding='utf-8').read())
        for x in d['network']['ports']: x['operstate']='up'
        io.open('/tmp/ztjm-r416-allup.json','w',encoding='utf-8').write(json.dumps(d,ensure_ascii=False))
        shutil.rmtree(W,ignore_errors=True); www=W+'/www'; os.makedirs(www,exist_ok=True)
        for base in ['package/ztjm-theme-common/files/www','package/ztjm-theme-ap/files/www']:
            for dp,_,fs in os.walk(base):
                rel=os.path.relpath(dp,base); td=www if rel=='.' else os.path.join(www,rel)
                os.makedirs(td,exist_ok=True)
                for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
        data=io.open('/tmp/ztjm-r416-allup.json',encoding='utf-8').read()
        class H2(http.server.SimpleHTTPRequestHandler):
            def do_GET(self):
                p=self.path.split('?')[0]
                if p=='/cgi-bin/ztjm-data':
                    b=data.encode(); self.send_response(200); self.send_header('Content-Type','application/json')
                    self.send_header('Content-Length',str(len(b))); self.end_headers(); self.wfile.write(b); return
                if p.startswith('/cgi-bin/luci/admin/'):
                    self.send_response(404); self.send_header('Content-Length','0'); self.end_headers(); return
                if p=='/cgi-bin/ztjm-role':
                    b=b'{"ok":false}'; self.send_response(200); self.send_header('Content-Length',str(len(b)))
                    self.end_headers(); self.wfile.write(b); return
                return super().do_GET()
            def log_message(self,*a): pass
        srv=S(('127.0.0.1',PORT),functools.partial(H2,directory=www))
        threading.Thread(target=srv.serve_forever,daemon=True).start()
        ctx=br.new_context(viewport={'width':1440,'height':900},color_scheme='dark')
        ctx.add_cookies([{'name':'sysauth_http','value':'demo','domain':'127.0.0.1','path':'/'}])
        pg=ctx.new_page(); pg.goto('http://127.0.0.1:%d/luci-static/ztjm/ap.htm'%PORT,wait_until='domcontentloaded')
        pg.wait_for_function("document.body.dataset.haveData==='1'",timeout=15000)
        n=pg.evaluate("document.querySelectorAll('.port-icon[data-state=up]').length")
        plugs=pg.evaluate("Array.prototype.slice.call(document.querySelectorAll('.port-svg')).filter(function(s){return s.innerHTML.indexOf('M24 45v10')>=0}).length")
        chk(n==4 and plugs==4,'状态切换实桩：4 口全 up → 4 个插线态图标（按 operstate 真值，不写死）')
        ctx.close(); srv.shutdown(); srv.server_close(); br.close()
    shutil.rmtree(W,ignore_errors=True); os.remove('/tmp/ztjm-r416-allup.json')
except Exception as e:
    chk(False,'两态图标真渲染可用（异常：%s）'%e)

# ---- 3. 全仓消歧 ----
imgs=set(re.findall(r'!\[[^\]]*\]\((docs/screenshots/[^)]+)\)',RM))
shots=set('docs/screenshots/'+x for x in os.listdir(OUT) if x.endswith('.png'))
chk(imgs==shots,'README 引用与 docs/screenshots 一一对应（%d 张）'%len(shots))
for f in ['R416-AP界面-深色.png','R416-WDS主界面-深色.png','R416-WDS客界面-深色.png']:
    chk(f in SR and f in RM,'%s 清单与 README 双处现行'%f)
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('唯一日志',LG),('现行总纲',TOT),('台账',LED),('完整历轮',HIST),('截图清单',SR)]:
    chk('R416' in s,'%s 同步 R416 口径'%nm)
chk('render-r416-mode-screenshots.py' in SR and os.path.isfile('scripts/render-r416-mode-screenshots.py'),
    '可复现 R416 渲染脚本在仓且清单指向')
chk('verify-r416-port-icons.sh' in LC and '== 126.' in LC,'第 126 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R416 两态网口图标复核通过：真渲染 / 状态真值 / 零外部资源 / 不变量 / 全仓消歧')
PYEOF
