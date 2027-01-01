#!/bin/sh
# 第 120 项：R411 卡顿归因 —— 主题仓侧探测让首屏 / 慢 LuCI CGI 对比实证 / 给固件仓意见
python3 - <<'PY'
import os,sys,io,re,glob,subprocess,tempfile,shutil,time,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
R=os.getcwd()
JS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')
LG=rd('修改日志.md'); RM=rd('README.md'); DOC=rd('docs/三包分模式架构-现行口径.md')
GN=rd('scripts/gen-release-notes.sh'); OP=rd('firmware-integration/R411-卡顿归因与固件仓意见.md')

# ---- 1. 主题仓侧：R410 双定时器/双接线已修、R411 探测让首屏 ----
chk(JS.count('setInterval(')==1 and 'timerClock = setInterval(beat, 1000);' in JS
    and 'function mirrorClock()' in JS,
    '现行共享 JS：唯一 1s 主心跳 / 第二时钟镜像并入 beat（R410 已修叠加）')
chk('inflight' in JS and 'document.hidden === true' in JS and 'x.timeout = 4000' in JS,
    'inflight 闸 / 隐藏页停表 / 4s 超时不破（5s 链式 pull 无堆积）')
chk('var fileTransferDone = false;' in JS and 'function fireFileTransfer()' in JS
    and 'if (fileTransferDone) return;' in JS,
    'R411 能力探测触发幂等标记（整页只跑一次）')
chk('fireFileTransfer();' in JS and JS.index('fireFileTransfer();')>JS.index('function pull()'),
    'R411 探测由 pull() 的 finish() 在首拉收尾后触发')
seg=JS[JS.index('function pull()'):JS.index('function applyPoll(')]
chk('fireFileTransfer();' in seg and 'done = true; inflight = false; schedule();' in seg,
    'finish() 成功/失败/超时/备用端点皆触发，首拉不被探测抢连接')
chk("document.addEventListener('DOMContentLoaded', function () { safeStep('filetransfer'" not in JS,
    '现行 JS 不再在 DOMContentLoaded 立即发能力探测')
chk('x.timeout = 1200;' in JS and "x.timeout = 2500;" not in JS,
    '单条探测超时 2500→1200ms（慢 LuCI CGI 下最坏 4×1.2s 而非 10s）')
chk(JS.count("'/cgi-bin/luci/admin")==4
    and "'/cgi-bin/luci/admin/system/package-manager'" in JS,
    '4 候选与末尾 package-manager 保持（R403 口径不破）')
# node 桩：抽取探测函数，200/404 两形态计数不变
a=JS.index('var ZTJM_FILETRANSFER_PATHS'); b=JS.index('/* R411：能力探测让首屏',a)
fn=JS[a:b]
T=tempfile.mkdtemp(prefix='ztjm-r411-ft-')
for status,expect,hits in [('200',True,1),('404',False,4)]:
    stub='''var b={ href:'/orig', style:{display:'none'} };
var document={ getElementById:function(){ return b; } };
function XMLHttpRequest(){ this.readyState=0;this.status=0;this.open=function(){};
  this.send=function(){ GETS++; this.readyState=4; this.status=%s; this.onreadystatechange(); }; }
var GETS=0;
'''%status+fn+'''
bindFileTransfer();
console.log(JSON.stringify({shown:b.style.display==='',GETS:GETS}));
'''
    f=T+'/t.js'; io.open(f,'w',encoding='utf-8').write(stub)
    o=subprocess.run(['node',f],capture_output=True,text=True)
    import json; d=json.loads(o.stdout.strip().splitlines()[-1])
    chk(d['shown']==expect and d['GETS']==hits,
        'node 桩 status=%s：显示=%s / 请求=%d（R411 调度不改命中即停与全失败计数）'%(status,expect,hits))
chk('setInterval' not in fn and 'setTimeout' not in fn,
    '能力探测仍零定时器 / 零轮询 / 零常驻')
shutil.rmtree(T,ignore_errors=True)

# ---- 2. 慢 LuCI CGI 对比实桩：现行 R411 vs R410 形态 ----
try:
    from playwright.sync_api import sync_playwright
    W='/tmp/ztjm-r411-guard'; shutil.rmtree(W,ignore_errors=True)
    OLD=JS.replace("      fireFileTransfer();   /* R411：首拉收尾后才发能力探测，不抢首屏连接 */\n","")
    OLD=OLD.replace("function fireFileTransfer() {","document.addEventListener('DOMContentLoaded', fireFileTransfer);\nfunction fireFileTransfer() {",1)
    data=io.open('/data/workspace/.r405sim/wds-master.json',encoding='utf-8').read()
    class H(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            p=self.path.split('?')[0]
            if p=='/cgi-bin/ztjm-data':
                time.sleep(0.10); b=data.encode(); self.send_response(200)
                self.send_header('Content-Type','application/json'); self.send_header('Content-Length',str(len(b)))
                self.end_headers(); self.wfile.write(b); return
            if p.startswith('/cgi-bin/luci/admin/'):
                time.sleep(1.50); self.send_response(404); self.send_header('Content-Length','0'); self.end_headers(); return
            if p=='/cgi-bin/ztjm-role':
                b=b'{"ok":false}'; self.send_response(200); self.send_header('Content-Length',str(len(b)))
                self.end_headers(); self.wfile.write(b); return
            return super().do_GET()
        def log_message(self,*a): pass
    def build(js,tag):
        www=W+'/'+tag+'/www'; os.makedirs(www,exist_ok=True)
        for src in ['package/ztjm-theme-common/files/www','package/ztjm-theme-wds-master/files/www']:
            for dp,_,fs in os.walk(src):
                rel=os.path.relpath(dp,src); td=www if rel=='.' else os.path.join(www,rel)
                os.makedirs(td,exist_ok=True)
                for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
        io.open(www+'/luci-static/ztjm/js/ztjm.js','w',encoding='utf-8').write(js)
        return www
    def run(tag,js,port):
        h=functools.partial(H,directory=build(js,tag))
        srv=http.server.HTTPServer(('127.0.0.1',port),h)
        threading.Thread(target=srv.serve_forever,daemon=True).start()
        with sync_playwright() as p:
            b=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
            ctx=b.new_context(viewport={'width':1440,'height':900})
            ctx.add_cookies([{'name':'sysauth_http','value':'demo','domain':'127.0.0.1','path':'/'}])
            ctx.add_init_script('window.__iv=0; var _si=window.setInterval; window.setInterval=function(){window.__iv++;return _si.apply(window,arguments)};')
            pg=ctx.new_page(); errs=[]; pg.on('pageerror',lambda e: errs.append(str(e)))
            t0=time.time(); pg.goto('http://127.0.0.1:%d/luci-static/ztjm/admin.htm'%port,wait_until='domcontentloaded')
            pg.wait_for_function("document.body.dataset.haveData==='1'",timeout=20000)
            t=(time.time()-t0)*1000; pg.wait_for_timeout(7000)
            iv=pg.evaluate('window.__iv'); b.close()
        srv.shutdown(); return t,iv,errs
    new,ivn,en=run('R411',JS,8841); old,ivo,eo=run('R410',OLD,8842)
    print('  [慢 CGI 桩] R411 首屏 %0.f ms / R410 首屏 %0.f ms / 提升 %0.f ms'%(new,old,old-new))
    chk(not en and not eo and ivn==1 and ivo==1,
        '对比实桩两形态均无 pageerror / 均唯一 setInterval（R410 叠加已修）')
    chk(old-new>800,'同一慢 LuCI CGI 桩下，R411 探测让首屏使真值出场快 %0.f ms（>800ms 判据）'%(old-new))
    shutil.rmtree(W,ignore_errors=True)
except Exception as e:
    chk(False,'慢 CGI 对比实桩可用（异常：%s）'%e)

# ---- 3. 归因材料与全仓消歧 ----
chk('## R411' in LG or 'R411 补记' in LG,'唯一日志含 R411 补记')
HIST=rd('docs/更新日志-完整历史.md')
chk('R411' in OP and 'ztjm-data' in OP and 'uhttpd' in OP and 'F12' in OP,
    '固件仓意见单含 CGI 耗时 / uhttpd / F12 判定分界')
chk('R411' in HIST and 'R411' in DOC and 'R411' in HIST,
    '完整历轮 / 现行总纲同步 R411 口径')
lc=rd('scripts/local-check.sh')
chk('verify-r411-perf-attribution.sh' in lc and '== 120.' in lc,'第 120 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R411 复核通过：主题仓探测让首屏 / 慢 CGI 对比实证 / 双定时器与 inflight 不破 / 固件仓意见与全仓消歧')
PY
