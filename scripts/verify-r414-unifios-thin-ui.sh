#!/bin/sh
# 第 123 项：R414 UniFiOS 轻薄优化 / 后台说明条根修 / 四界面效果图 / 不变量与全仓消歧
python3 - <<'PY'
import os,sys,io,re,glob,json,shutil,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
R=os.getcwd()
CSS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/css/cascade.css')
JS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')
CGI=rd('package/ztjm-theme-common/files/www/cgi-bin/ztjm-data')
ADM={p:rd('package/%s/files/www/luci-static/ztjm/admin.htm'%p) for p in
     ['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']}
LG=rd('修改日志.md'); RM=rd('README.md'); TOT=rd('docs/三包分模式架构-现行口径.md')
GN=rd('scripts/gen-release-notes.sh'); LED=rd('scripts/patch-ledger.json')
SR=rd('docs/screenshots/README.md'); LC=rd('scripts/local-check.sh')
DOC=rd('docs/R414-UniFiOS轻薄优化与四界面效果图.md')
LAYER=CSS[CSS.index('R414 · UniFiOS 风轻薄层'):]

# ---- 1. 轻薄层：纯色底 / 细边 / 少重绘 / 零外部资源 ----
chk('R414 · UniFiOS 风轻薄层' in CSS and ':root{' in LAYER and 'html[data-theme="light"]{' in LAYER,
    'R414 层在现行 CSS 末尾，深浅两套 --ui-* 变量齐')
chk('body{background:var(--ui-bg);background-image:none}' in LAYER,
    '撤掉 R350 两层大径向微光：纯色底，滚动不重绘大面积渐变')
for k in ['.uf-top{height:52px','.uf-card{padding:12px}','--ui-shadow','--ui-accent-soft',
          'contain:layout paint','transform:none','--ui-ease:160ms']:
    chk(k in LAYER,'轻薄层含 %s'%k)
chk('url(' not in LAYER and '@import' not in LAYER and 'backdrop-filter' not in LAYER
    and 'filter:blur' not in LAYER and '@keyframes' not in LAYER and 'animation:' not in LAYER,
    'R414 层零图片/字体/CDN/模糊/新增动画（UniWRT/CleanX 同款薄资源）')
chk('@media (prefers-reduced-motion:reduce)' in LAYER,'尊重系统减少动效仍在')
chk('--uf-tx:#f2f5f9' in CSS and '--uf-label:#e2e9f1' in CSS and '--uf-tx:#1f2733' in CSS,
    '文字/标签色变量一字未动（≥4.5:1 对比度口径不破）')
chk(len(CSS.encode('utf-8'))<60000,'现行 CSS 仍 <60KB（%d 字节）'%len(CSS.encode('utf-8')))
chk('url(' not in CSS and '@import' not in CSS,'现行 CSS 全文零外部资源')

# ---- 2. 后台说明条根修：顶栏不再被长文撑爆 ----
for p,s in ADM.items():
    top=s[s.index('<div class="uf-top-r">'):s.index('</header>')]
    chk('uf-note' not in top and '<div class="uf-clock">' in top,
        '%s 顶栏只留 logo/开关/角色/时钟，无长说明'%p)
    chk(s.count('class="uf-notice"')==1 and s.index('uf-notice')>s.index('<main class="uf-main">'),
        '%s 说明条移入主内容区顶部信息条'%p)
    chk('本页就是唯一的系统后台' in s and '没有第二个后台' in s and 'R410 消歧' in s,
        '%s 消歧文案与注释保留（可见性由真渲染验）'%p)
    tabs=re.findall(r'data-tab="([^"]+)"',s); panes=re.findall(r'data-pane="([^"]+)"',s)
    chk(set(tabs)==set(panes)=={'ov','net','wl','sys','log','adv'} and len(tabs)==6,
        '%s 六页签配对不破'%p)
    chk(not re.search(r'setInterval\s*\(',s) and s.count('<script')==3,
        '%s 无内联定时器、尾部脚本仍 3 个'%p)
chk('uf-notice' in DOC and 'uf-top-r' in DOC,'文档记录说明条根修')

# ---- 3. 运行链不变量：零依赖 / 11 文件 / 13 段 / 唯一心跳 / focus ----
for p in ADM:
    mk=rd('package/%s/Makefile'%p)
    chk('DEPENDS:=' not in mk and 'PKG_ARCH:=all' in mk,'%s 零运行期包依赖 / noarch'%p)
    n=len([f for f in glob.glob('package/%s/files/**/*'%p,recursive=True) if os.path.isfile(f)])
    chk(n==3,'%s 包内 3 个模式文件（入口 CGI + 模式页 + 后台页）'%p)
chk(len([f for f in glob.glob('package/ztjm-theme-common/files/**/*',recursive=True) if os.path.isfile(f)])==8,
    '共享包 8 个文件（合计 11 文件口径）')
chk(JS.count('setInterval(')==1 and 'inflight' in JS and 'sigCache' in JS
    and "window.addEventListener('focus'" in JS and 'setTimeout(pull, pollMs)' in JS,
    '唯一 1s 心跳 / inflight / sigCache / focus 重读 / 链式取数全不破')
chk('uci -q show wireless 2>/dev/null > "$UCI_DUMP"' in CGI and '"wireless":{' in CGI,
    '13 段只读取数 CGI 未改（一次 uci show 快照）')

# ---- 4. 四张效果图：真渲染产物、非空白、现行清单 ----
SH=['R414-AP界面-深色.png','R414-WDS主界面-深色.png','R414-WDS客界面-深色.png','R414-系统后台-深色.png']
try:
    from PIL import Image
    for f in SH:
        p='docs/screenshots/'+f
        ok=os.path.exists(p)
        if ok:
            im=Image.open(p); w,h=im.size
            cs=im.convert('RGB').getcolors(maxcolors=1000000)
            ok=(w==1440 and h>800 and cs is not None and len(cs)>1000)
        chk(ok,'效果图 %s 存在且 1440 宽全页非空白'%f)
except ImportError:
    for f in SH: chk(os.path.getsize('docs/screenshots/'+f)>50000,'效果图 %s 非空'%f)
chk(all(f in SR for f in SH) and 'UniFiOS 风轻薄层' in SR and 'R405-AP界面-深色.png' in SR,
    '截图清单含 R414 四界面段 + 旧图标为历史（标题可跟随最新出图轮次）')
chk('render-r414-screenshots.py' in DOC,'文档指向可复现渲染脚本')

# ---- 5. 真渲染 smoke：纯色底 / 信息条可见 / 顶栏 52 / 六页签 / 零报错 ----
try:
    from playwright.sync_api import sync_playwright
    W='/tmp/ztjm-r414-guard'; shutil.rmtree(W,ignore_errors=True)
    www=W+'/www'; os.makedirs(www,exist_ok=True)
    for src in ['package/ztjm-theme-common/files/www','package/ztjm-theme-wds-master/files/www']:
        for dp,_,fs in os.walk(src):
            rel=os.path.relpath(dp,src); td=www if rel=='.' else os.path.join(www,rel)
            os.makedirs(td,exist_ok=True)
            for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
    data=io.open('/data/workspace/.r405sim/wds-master.json',encoding='utf-8').read()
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
    class S(http.server.HTTPServer): allow_reuse_address=True
    srv=S(('127.0.0.1',8857),functools.partial(H,directory=www))
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as p:
        br=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        ctx=br.new_context(viewport={'width':1440,'height':900},color_scheme='dark')
        ctx.add_init_script("try{localStorage.setItem('ztjm-theme','dark')}catch(e){};window.__iv=0;var _si=window.setInterval;window.setInterval=function(){window.__iv++;return _si.apply(window,arguments)};")
        ctx.add_cookies([{'name':'sysauth_http','value':'demo','domain':'127.0.0.1','path':'/'}])
        pg=ctx.new_page(); errs=[]
        pg.on('pageerror',lambda e: errs.append(str(e)))
        pg.goto('http://127.0.0.1:8857/luci-static/ztjm/admin.htm',wait_until='domcontentloaded')
        pg.wait_for_function("document.body.dataset.haveData==='1'",timeout=15000)
        bg=pg.evaluate("getComputedStyle(document.body).backgroundImage")
        th=pg.evaluate("document.querySelector('.uf-top').getBoundingClientRect().height")
        vis=pg.evaluate("!!document.querySelector('.uf-notice') && document.querySelector('.uf-notice').getBoundingClientRect().height>0")
        txt='本页就是唯一的系统后台' in pg.locator('body').inner_text()
        ok=0
        for t in ['ov','net','wl','sys','log','adv']:
            e=pg.query_selector('[data-tab="%s"]'%t)
            if e: e.click(); ok+=1
        iv=pg.evaluate('window.__iv'); br.close()
    srv.shutdown(); srv.server_close(); shutil.rmtree(W,ignore_errors=True)
    print('  [R414 真渲染] body-bg=%s / 顶栏=%spx / 信息条可见=%s / 消歧文案=%s / 页签=%d/6 / setInterval=%s / pageerror=%s'%(
        bg,th,vis,txt,ok,iv,errs or '无'))
    chk(bg=='none','真渲染：纯色底生效（撤掉两层径向渐变）')
    chk(th<=53,'真渲染：顶栏 52px 不再被说明条撑高')
    chk(vis and txt,'真渲染：信息条可见、消歧文案在页面可见')
    chk(ok==6 and iv==1 and not errs,'真渲染：六页签 6/6、setInterval=1、无 JS 报错')
except Exception as e:
    chk(False,'R414 真渲染 smoke 可用（异常：%s）'%e)

# ---- 6. 全仓消歧与挂载 ----
chk('## R414 补记' in LG,'唯一日志含 R414 补记')
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('现行总纲',TOT),('完整历轮',HIST),('台账',rd('scripts/patch-ledger.json'))]:
    chk('R414' in s,'%s 同步 R414 口径'%nm)
chk('verify-r414-unifios-thin-ui.sh' in LC and '== 123.' in LC,'第 123 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R414 复核通过：UniFiOS 轻薄层 / 顶栏说明条根修 / 四效果图 / 不变量 / 真渲染 / 全仓消歧')
PY
