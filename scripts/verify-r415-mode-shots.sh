#!/bin/sh
# 第 125 项：R415 三模式效果图 —— 现行源码真渲染 / 装机包零改动 / 清单与 README 消歧
python3 - <<'PYEOF'
import os,sys,io,re,glob,hashlib,shutil,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
R=os.getcwd()
OUT='docs/screenshots'
SH=['R415-AP界面-深色.png','R415-WDS主界面-深色.png','R415-WDS客界面-深色.png']
RM=rd('README.md'); SR=rd(OUT+'/README.md'); LG=rd('修改日志.md')
TOT=rd('docs/三包分模式架构-现行口径.md'); LED=rd('scripts/patch-ledger.json')
LC=rd('scripts/local-check.sh'); GN=rd('scripts/gen-release-notes.sh')

# ---- 1. 三张效果图有效（1440 宽全页、非空白、<1MB）----
try:
    from PIL import Image
    for f in SH:
        p=OUT+'/'+f
        ok=os.path.exists(p)
        if ok:
            im=Image.open(p); w,h=im.size
            cs=im.convert('RGB').getcolors(maxcolors=1000000)
            ok=(w==1440 and h>2000 and cs is not None and len(cs)>1000
                and os.path.getsize(p)<1024*1024)
        chk(ok,'效果图 %s 1440 宽全页 / 非空白 / <1MB'%f)
except ImportError:
    for f in SH: chk(os.path.getsize(OUT+'/'+f)>50000,'效果图 %s 非空'%f)

# ---- 2. 装机包 11 文件 + 共享源码基线（R414 → R415 基线；R424 同步 _if 口径；R428 同步 switch_ports_rows 只读真值源；R429 同步 radio_dev 双内核映射与 admin 设置能力分诊；R430 真值审计（空 band 不猜 / 缓存频段校验 / radio_count 段类型 / _if 真 netdev），其余 13 文件不变；R432 界面与文案精简后同步基线）----
BASE="""package/ztjm-theme-common/files/www/cgi-bin/ztjm-data 439ac3e0776c224c
package/ztjm-theme-common/files/www/luci-static/ztjm/css/cascade.css f92c53502bd1d5c2
package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js 27fc3282826ee4bc
package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm c162f4569636f408
package/ztjm-theme-common/files/www/ztjm.html 1bc3c4b468d350c4
package/ztjm-theme-ap/files/www/cgi-bin/ztjm-entry 2160d0120346d6bb
package/ztjm-theme-ap/files/www/luci-static/ztjm/admin.htm 399b784fe139ca7a
package/ztjm-theme-ap/files/www/luci-static/ztjm/ap.htm ed3f14dc55d5d1e0
package/ztjm-theme-common/files/www/cgi-bin/ztjm-data 439ac3e0776c224c
package/ztjm-theme-common/files/www/luci-static/ztjm/css/cascade.css f92c53502bd1d5c2
package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js 27fc3282826ee4bc
package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm c162f4569636f408
package/ztjm-theme-common/files/www/ztjm.html 1bc3c4b468d350c4
package/ztjm-theme-wds-client/files/www/cgi-bin/ztjm-entry 8201d2b6fa4e68c6
package/ztjm-theme-wds-client/files/www/luci-static/ztjm/admin.htm cf195e77aacc0f75
package/ztjm-theme-wds-client/files/www/luci-static/ztjm/wds.htm 803f0747593c0c65
package/ztjm-theme-wds-master/files/www/cgi-bin/ztjm-entry 13c4d3d60d8a92f0
package/ztjm-theme-wds-master/files/www/luci-static/ztjm/admin.htm 7f708511614d5a0a
package/ztjm-theme-wds-master/files/www/luci-static/ztjm/wds.htm 9ed865c5354aa16a
"""
B={}
for l in BASE.strip().splitlines():
    k,v=l.split(); B[k]=v
cur={f:hashlib.sha256(open(f,'rb').read()).hexdigest()[:16] for f in B}
bad=[k for k in B if cur[k]!=B[k]]
chk(not bad,'R428 装机源码 14 文件逐字节等价于现行基线（唯一变更：CGI 的 R428 只读真值源段；%s）'%(bad or '零改动'))
chk(len([f for f in glob.glob('package/ztjm-theme-common/files/**/*',recursive=True) if os.path.isfile(f)])==12,
    '共享包 12 文件（R437 增系统更新视图+图标 CSS 2 文件）')
HIST=rd('docs/更新日志-完整历史.md')
chk('R414 · UniFiOS 风轻薄层' in rd('package/ztjm-theme-common/files/www/luci-static/ztjm/css/cascade.css'),
    '现行 CSS 仍是 R414 薄壳层（R416 只加图标布局两行）')
chk(rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js').count('setInterval(')==1,
    '唯一 1s 心跳不破')

# ---- 3. 真渲染三模式 smoke：纯色底 / 13 段真值 / 唯一心跳 / 无报错 ----
try:
    from playwright.sync_api import sync_playwright
    SIM='/data/workspace/.r405sim'; W='/tmp/ztjm-r415-guard'; PORT=8860
    cases=[('ztjm-theme-ap','ap.htm','ap.json',7),
           ('ztjm-theme-wds-master','wds.htm','wds-master.json',8),
           ('ztjm-theme-wds-client','wds.htm','wds-client.json',8)]
    class S(http.server.HTTPServer): allow_reuse_address=True
    with sync_playwright() as pw:
        br=pw.chromium.launch(executable_path='/usr/local/bin/chromium',
                              args=['--no-sandbox','--disable-dev-shm-usage'])
        for pkg,page,jf,cards in cases:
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
            bg=pg.evaluate("getComputedStyle(document.body).backgroundImage")
            nc=pg.evaluate("document.querySelectorAll('.uf-card').length")
            iv=pg.evaluate('window.__iv')
            side=pg.evaluate("document.querySelectorAll('.uf-side>a').length")
            pill=pg.evaluate("document.querySelectorAll('[data-mode-pill],[data-dev-cap]').length")
            print('  [真渲染 %s] body-bg=%s / 卡片=%d / 侧栏入口=%d / 模式胶囊=%d / setInterval=%d / pageerror=%s'%(
                pkg,bg,nc,side,pill,iv,errs or '无'))
            chk(bg=='none' and nc==cards and iv==1 and not errs and side==2,
                '%s 真渲染：纯色底 / %d 卡 / 侧栏 2 入口 / 唯一心跳 / 无 JS 报错'%(pkg,cards))
            chk(pill>=1,'%s 顶栏只读模式胶囊在位（无切换按钮）'%pkg)
            ctx.close(); srv.shutdown(); srv.server_close()
        br.close()
    shutil.rmtree(W,ignore_errors=True)
except Exception as e:
    chk(False,'真渲染三模式 smoke 可用（异常：%s）'%e)

# ---- 4. 全仓消歧：README / 清单 / 日志 / 总纲 / 台账 / 脚本 ----
imgs=set(re.findall(r'!\[[^\]]*\]\((docs/screenshots/[^)]+)\)',RM))
shots=set('docs/screenshots/'+x for x in os.listdir(OUT) if x.endswith('.png'))
chk(imgs==shots,'README 引用与 docs/screenshots 一一对应（%d 张，无孤儿图/失效引用）'%len(shots))
chk('R416-AP界面-深色.png' in SR and 'R416 现行' in SR,'截图清单列 R416 三模式并标现行')
chk(all(f in SR for f in SH) and 'R415 出图' in SR,'截图清单保留 R415 三模式段（上一版）')
chk('R416 三模式' in RM and 'R416-AP界面-深色.png' in RM,
    'README 效果图章节为 R416 三模式现行（R415 段作上一版）')
chk('R416' in LG and 'R416' in TOT and 'R416' in LED and 'R416' in HIST,
    '唯一日志 / 现行总纲 / 台账 / 完整历轮同步 R416 口径')
chk('render-r415-mode-screenshots.py' in SR and os.path.isfile('scripts/render-r415-mode-screenshots.py'),
    '可复现渲染脚本在仓且清单指向')
chk('verify-r415-mode-shots.sh' in LC and '== 125.' in LC,'第 125 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R415/R416 三模式效果图复核通过：真渲染 / 装机源码基线 / 三图有效 / 全仓消歧')
PYEOF
