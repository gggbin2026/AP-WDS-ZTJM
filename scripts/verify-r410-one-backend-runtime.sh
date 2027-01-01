#!/bin/sh
# 第 118 项：R410 唯一仿 UBNT OpenWrt 高级后台 / 运行链核验 / F12 Console 等效实证
# 回应 5.4 WDS-Z 实机意见：内联页签脚本与 boot() 竞争、applyMode 覆写 is-on、
#   第二时钟镜像 1s setInterval 叠加、5s 链式 pull 堆积、[ZTJM] step ... skipped 报错行。
python3 - <<'PY'
import os,sys,io,re,shutil,json,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
PKGS=['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']
ADM={p:rd('package/%s/files/www/luci-static/ztjm/admin.htm'%p) for p in PKGS}
JS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')
LOGIN=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm')
LG=rd('修改日志.md'); RM=rd('README.md'); DOC=rd('docs/三包分模式架构-现行口径.md')
GN=rd('scripts/gen-release-notes.sh'); OP=rd('firmware-integration/R409-5.4WDS主实机意见.md')
INST=rd('docs/R408-普通系统一次性安装口径.md')

# ---- 1. 唯一后台口径：三包 + 登录页都无第二后台入口 ----
for p,s in ADM.items():
    chk('href="/cgi-bin/luci/"' not in s and '打开高级设置' not in s,
        '%s 无 /cgi-bin/luci/ 第二后台直链、无「打开高级设置」'%p)
    chk('本页就是唯一的系统后台' in s and '没有第二个后台' in s
        and '仿 UBNT 界面的 OpenWrt 高级后台' in s and '没有原生 LuCI 皮入口' in s,
        '%s 顶栏：唯一后台 / 无第二后台 / 仿 UBNT / 无原生皮'%p)
    chk('本页即唯一后台' in s and '首次取数收尾后一次串行能力探测' in s,
        '%s adv 页签：唯一后台口径 + R411/R413 串行能力探测说明'%p)
    chk('id="ztjmFileTransfer"' in s and '/cgi-bin/luci/admin/system/filetransfer' in s,
        '%s adv 页签只保留能力探测命中才显示的文件传输入口'%p)
    chk(not re.search(r'setInterval\s*\(', s) and 'querySelectorAll' not in s,
        '%s 无内联 setInterval 调用 / 无内联 querySelectorAll 页签接线'%p)
    chk(s.count('<script')==3 and '页签切换统一由 ztjm.js' in s and '不再另起 1s setInterval' in s,
        '%s 尾部内联脚本只剩说明注释，页签统一由 boot 的 wireTabsAndConfig 一处接'%p)
chk('href="/cgi-bin/luci"' not in LOGIN and '没有其它后台' in LOGIN,
    '共享登录页无第二后台直链、写明没有其它后台')

# ---- 2. JS 运行链静态核验（逐条回应对方意见）----
chk(JS.count('setInterval(')==1 and 'timerClock = setInterval(beat, 1000);' in JS,
    '全页唯一 1s 主心跳：setInterval( 仅 1 处（第二时钟镜像已并入）')
chk('function mirrorClock()' in JS and 'function beat() { clockTick(); uptimeTick(); mirrorClock(); }' in JS
    and "$('#devTime2')" in JS,
    '第二时钟镜像 mirrorClock() 并入 beat()，不再另起 1s setInterval')
chk("safeStep('tabs', wireTabsAndConfig)" in JS and "$$('[data-tab]').forEach" in JS,
    '页签接线在 boot 分段容错内单一入口（内联竞争已消除）')
chk('if (document.readyState === \'loading\') document.addEventListener(\'DOMContentLoaded\', boot);' in JS,
    'boot 挂 DOMContentLoaded 且兼容已加载态，不与内联监听竞争')
# applyMode 只碰 [data-mode-pill]，不碰 [data-tab]/[data-pane]
seg=JS[JS.index('function applyMode(mode)'):JS.index('function applyMode(mode)')+900]
chk('modePill' in seg and 'data-tab' not in seg and 'data-pane' not in seg
    and "el.classList.toggle('is-on', !!on)" in seg,
    'applyMode 只 toggle [data-mode-pill] 的 is-on，不覆写页签 is-on')
chk('document.title.split' in seg and "_adm = document.body" in seg,
    'applyMode 保留 R407 后台标题不被模式胶囊改写（v1.0.63 那项）')
# pull 调度：inflight 闸 + 单 timerPoll
chk('if (stopped || inflight || (document.hidden === true)) { schedule(); return; }' in JS
    and 'inflight = true;' in JS and 'done = true; inflight = false; schedule();' in JS,
    '5s 链式 pull 有 inflight 闸、finish 单次 schedule，无请求堆积')
chk('function schedule()' in JS and 'if (timerPoll) clearTimeout(timerPoll);' in JS
    and 'timerPoll = setTimeout(pull, pollMs);' in JS,
    'schedule 先清后设唯一 timerPoll，零叠加周期')
chk("'/cgi-bin/luci/admin/system/package-manager'" in JS
    and JS.count("'/cgi-bin/luci/admin")==4
    and JS.rstrip().split("'/cgi-bin/luci/admin/system/package-manager'")[0].count("'/cgi-bin/luci/admin")==3,
    'bindFileTransfer 4 候选，第 4 条 package-manager 仍在末尾（继续对齐固件仓口径，未改）')

# ---- 3. F12 Console 等效实桩：真渲染 WDS 主后台，抓报错/定时器/请求/页签 ----
try:
    from playwright.sync_api import sync_playwright
    W='/tmp/ztjm-r410-render'; shutil.rmtree(W,ignore_errors=True); os.makedirs(W)
    D=W+'/www'; os.makedirs(D,exist_ok=True)
    def merge(src):
        for dp,_,fn in os.walk(src):
            rel=os.path.relpath(dp,src); td=D if rel=='.' else os.path.join(D,rel)
            os.makedirs(td,exist_ok=True)
            for f in fn: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
    merge('package/ztjm-theme-common/files/www'); merge('package/ztjm-theme-wds-master/files/www')
    data=io.open('/data/workspace/.r405sim/wds-master.json',encoding='utf-8').read()
    cnt={'data':0,'probe':0}
    h=functools.partial(http.server.SimpleHTTPRequestHandler,directory=D)
    srv=http.server.ThreadingHTTPServer(('127.0.0.1',8825),h)
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as p:
        b=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        ctx=b.new_context(viewport={'width':1440,'height':900})
        ctx.add_cookies([{'name':'sysauth_http','value':'demo','domain':'127.0.0.1','path':'/'}])
        ctx.add_init_script('window.__iv=0; var _si=window.setInterval; window.setInterval=function(){window.__iv++;return _si.apply(window,arguments)};')
        pg=ctx.new_page(); msgs=[]; perrs=[]
        pg.on('console',lambda m: msgs.append(m.type+': '+m.text))
        pg.on('pageerror',lambda e: perrs.append(str(e)))
        def route(r,request):
            u=r.request.url
            if '/cgi-bin/ztjm-data' in u: cnt['data']+=1; r.fulfill(status=200,content_type='application/json',body=data)
            elif '/cgi-bin/ztjm-role' in u: r.fulfill(status=200,content_type='application/json',body='{"ok":false}')
            elif '/cgi-bin/luci/admin/' in u: cnt['probe']+=1; r.fulfill(status=404,body='')
            else: r.continue_()
        pg.route('**/*',route)
        pg.goto('http://127.0.0.1:8825/luci-static/ztjm/admin.htm',wait_until='domcontentloaded')
        pg.wait_for_timeout(6800)
        iv=pg.evaluate('window.__iv')
        skipped=[m for m in msgs if '[ZTJM] step' in m]
        err404=[m for m in msgs if m.startswith('error:')]
        print('  [F12 等效] setInterval 总数=%s / 6.8s ztjm-data 请求=%s / 能力探测=%s'
              %(iv,cnt['data'],cnt['probe']))
        print('  [F12 等效] pageerror=%s / [ZTJM] step ... skipped=%s / console.error=%s'
              %(perrs or '无',skipped or '无',err404 or '无'))
        chk(iv==1,'F12：页面只创建 1 个 setInterval（主心跳唯一，第二镜像已合并）')
        chk(cnt['data']==3 and cnt['probe']==4,
            'F12：6.8s 内取数 3 次（首次+5s）、能力探测 4 次串行，零请求堆积')
        chk(not perrs and not skipped,
            'F12：无 pageerror / 无 [ZTJM] step … skipped 报错行（可贴回实机 Console 对照）')
        chk(all('404' in m for m in err404),
            'F12：console.error 仅 4 条候选探测 404（设计内，非 JS 错误）')
        good=True
        for t in ['ov','net','wl','sys','log','adv']:
            pg.click('[data-tab="%s"]'%t); pg.wait_for_timeout(100)
            vis=pg.evaluate("()=>Array.from(document.querySelectorAll('[data-pane]')).filter(p=>getComputedStyle(p).display!=='none').map(p=>p.dataset.pane)")
            if vis!=[t]: good=False
        chk(good,'F12：applyMode 后逐点六页签 6/6 is-on 正确，未被覆写')
        chk(pg.locator('#devTime2').inner_text()==pg.locator('#devTime').inner_text(),
            'F12：第二时钟镜像随唯一主心跳更新，值一致')
        advlinks=pg.evaluate("()=>Array.from(document.querySelectorAll('[data-pane=adv] a')).map(a=>a.getAttribute('href'))")
        chk(all(x!='/cgi-bin/luci/' and '/admin/' in x for x in advlinks),
            'F12：adv 页签无 /cgi-bin/luci/ 第二后台链接，仅能力探测入口')
        b.close()
    srv.shutdown(); shutil.rmtree(W,ignore_errors=True)
except Exception as e:
    chk(False,'F12 等效实桩可用（异常：%s）'%e)

# ---- 4. 全仓消歧与意见单 R410 覆盖 ----
HIST=rd('docs/更新日志-完整历史.md')
chk('R410' in LG and '## R410 补记' in LG,'唯一日志含 R410 补记')
chk('R410' in HIST and '没有第二个后台' in RM,'README 含 R410 唯一后台口径')
chk('R410' in DOC and '没有第二个后台' in DOC,'现行总纲含 R410 唯一后台')
chk('R410' in HIST and '没有第二个后台' in GN,'下载页含 R410 消歧行')
chk('没有第二个后台' in INST,'R408 安装口径定位表同步唯一后台')
chk('R410' in OP and '别把重编当修复' in OP and 'v1.0.63' in OP,
    'R409 意见单补 R410 覆盖声明、v1.0.63 非修复提醒')

# ---- 5. R410 编号口径消歧（不是 406 / 累计包标签跟随补记轮次）----
GEN=rd('scripts/gen-cumulative-patch.py')
LED=json.load(io.open('scripts/patch-ledger.json',encoding='utf-8')) if 'json' in dir() else None
chk('label_round=round_now' in GEN and "re.findall(r'^## (R\\d+)" in GEN
    and "'累计至'+label_round" in GEN and "round_now=os.path.basename(R).upper()" in GEN,
    '生成器：标签取唯一日志最新补记轮次 label_round，台账/基线仍用 round_now，互不套用')
chk('R410 编号口径消歧' in LG and '不是 406' in LG and '累计至R410' in LG,
    '唯一日志写明：不是 406 / 累计包标签累计至R410 / 三套编号互不套用')
chk('编号口径（R410 消歧）' in RM and '不是 406' in RM,'README 写明编号口径')
chk('补丁版本 / R4xx 编号怎么分' in GN and '不是 406' in GN,'下载页重要的事写明编号口径')
chk('R410 编号口径消歧' in LED['cumulative_hint'],'台账 hint 写明就地补记与标签口径')

lc=rd('scripts/local-check.sh')
chk('verify-r410-one-backend-runtime.sh' in lc and '== 118.' in lc,'第 118 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R410 复核通过：唯一仿 UBNT 高级后台 / 双定时器与双接线消除 / F12 无报错无堆积 / package-manager 对齐 / 全仓消歧')
PY
