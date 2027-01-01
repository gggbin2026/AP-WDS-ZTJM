#!/bin/sh
# 第 122 项：R413 参考仓库机理对照 / focus 即时重读 / 五条保证逐条验收
python3 - <<'PY'
import os,sys,io,re,glob,shutil,time,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
R=os.getcwd()
JS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')
OP=rd('docs/R413-参考仓库机理对照与五条保证.md')
LG=rd('修改日志.md'); RM=rd('README.md'); DOC=rd('docs/三包分模式架构-现行口径.md')
GN=rd('scripts/gen-release-notes.sh'); LED=rd('scripts/patch-ledger.json')

# ---- 1. 机理对照材料：六个参考 + 五条保证 + 不改什么 ----
for k in ['CleanX','UniWRT Portal','UnTangled','netui','luci-app-network-modes','luci-app-wifimanager',
          '安装逻辑与安装模式','运行 / 显示 / 工作模式','PKGARCH:=all','--allow-untrusted',
          'uci-defaults','SHA256SUMS','netmap_interval','UCI never cached','five','五条保证']:
    if k=='five': continue
    chk(k in OP,'机理对照材料含要点：%s'%k)
chk('## 四、五条保证逐条验收' in OP and '普通系统安装成功' in OP and '拿进固件编译成功' in OP
    and '点什么都响应' in OP and '丝滑不卡顿' in OP,'五条保证逐条成节')
HIST=rd('docs/更新日志-完整历史.md')
chk('R412' in OP and '保留挂起' in OP and '不改两固件仓任何文件' in OP,
    '材料写明 R412 问题保留挂起、不扩大改造')
chk('[citation:35]' in OP and '[citation:38]' in OP and '[citation:44]' in OP and '[citation:48]' in OP,
    '材料带一手来源引用（README/官方 Wiki/论坛）')
chk('GitHub 网页直读被内容安全策略挡下' in OP and '未实机复刷' in OP,'边界如实')

# ---- 2. focus 即时重读：静态口径 ----
a=JS.index("safeStep('visibility'"); b=JS.index("safeStep('tabs'",a)
seg=JS[a:b]
chk("window.addEventListener('focus'" in seg and 'pull();' in seg,
    'focus 监听挂在 visibility safeStep 内并走既有 pull()')
chk('document.hidden || stopped' in seg,'focus 先查 hidden/stopped')
chk('setInterval' not in seg and 'setTimeout' not in seg,
    'focus 分支零新增定时器（复用 pull/schedule 的 inflight 与唯一 timerPoll）')
chk('R413 · 取经 netui' in seg,'注释标明取经来源')
chk(JS.count('setInterval(')==1 and JS.count('setInterval(beat, 1000)')==1,
    '全页唯一 1s 主心跳不破')
chk('inflight' in JS and 'document.hidden === true' in JS and 'sigCache' in JS
    and 'setTimeout(pull, pollMs)' in JS and 'x.timeout = 4000' in JS,
    'inflight / 隐藏页停表 / 签名缓存 / 链式 setTimeout / 4s 超时不破')
chk('fireFileTransfer();' in JS and 'x.timeout = 1200;' in JS,
    'R411 探测让首屏不破')
chk("safeStep('tabs', wireTabsAndConfig)" in JS and JS.count('safeStep(')>=10,
    'R395/R410 单一页签接线与分段容错不破')

# ---- 3. 真渲染实桩：focus 后 +1 不堆积、六页签 6/6 ----
try:
    from playwright.sync_api import sync_playwright
    W='/tmp/ztjm-r413-guard'; shutil.rmtree(W,ignore_errors=True)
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
    srv=http.server.HTTPServer(('127.0.0.1',8852),functools.partial(H,directory=www))
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as p:
        br=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        ctx=br.new_context(viewport={'width':1440,'height':900})
        ctx.add_cookies([{'name':'sysauth_http','value':'demo','domain':'127.0.0.1','path':'/'}])
        ctx.add_init_script('window.__iv=0; var _si=window.setInterval; window.setInterval=function(){window.__iv++;return _si.apply(window,arguments)};')
        pg=ctx.new_page(); errs=[]; gets=[]
        pg.on('pageerror',lambda e: errs.append(str(e)))
        pg.on('request',lambda r: gets.append(r.url) if 'ztjm-data' in r.url else None)
        pg.goto('http://127.0.0.1:8852/luci-static/ztjm/admin.htm',wait_until='domcontentloaded')
        pg.wait_for_function("document.body.dataset.haveData==='1'",timeout=15000)
        before=len(gets); pg.evaluate("window.dispatchEvent(new Event('focus'))"); pg.wait_for_timeout(350)
        after=len(gets); pg.wait_for_timeout(6000)
        iv=pg.evaluate('window.__iv'); ok=0
        for t in ['ov','net','wl','sys','log','adv']:
            e=pg.query_selector('[data-tab="%s"]'%t)
            if e: e.click(); ok+=1
        br.close()
    srv.shutdown(); shutil.rmtree(W,ignore_errors=True)
    print('  [focus 实桩] 前=%d 后瞬时=%d 6.4s 总=%d setInterval=%s 页签=%d/6'%(
        before,after,len(gets),iv,ok))
    chk(before==1 and after==2,'focus 只即时重读一次（不堆积、不抢首屏：首拉先完成）')
    chk(len(gets)<=5,'6.4s 内取数 %d 次，链式 setTimeout 无请求堆叠'%len(gets))
    chk(iv==1 and not errs,'setInterval=1 / pageerror=无')
    chk(ok==6,'六页签 6/6 正常切换')
except Exception as e:
    chk(False,'focus 真渲染实桩可用（异常：%s）'%e)

# ---- 4. 全仓消歧与挂载 ----
chk('## R413' in LG or 'R413 补记' in LG,'唯一日志含 R413 补记')
chk('R413' in HIST and 'R413' in DOC and 'R413' in HIST and 'R413' in LED,
    '完整历轮 / 现行总纲 / 台账同步 R413 口径')
lc=rd('scripts/local-check.sh')
chk('verify-r413-reference-mechanism.sh' in lc and '== 122.' in lc,'第 122 项已挂 local-check')
for bad in ['UBOOT','-SYS.bin','.ubi','六段式','18 份','18 直链','<大小标识>','-factory.ubi']:
    chk(bad not in GN,'下载页生成器不含固件镜像命名词 %s'%bad)
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R413 复核通过：参考机理一手来源 / focus 即时重读实桩 / 不变量与五条保证 / 全仓消歧')
PY
