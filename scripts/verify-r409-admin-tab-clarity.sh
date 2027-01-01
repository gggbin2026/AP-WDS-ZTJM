#!/bin/sh
# 第 117 项：R409/R410 后台归属消歧 / 六页签真渲染 / 5.4 实机意见单证据
# R410 起口径：本页即唯一的仿 UBNT OpenWrt 高级后台，撤除 /cgi-bin/luci/ 第二后台入口。
python3 - <<'PY'
import os,sys,io,re,shutil,json,threading,http.server,functools,subprocess
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
PKGS={'ztjm-theme-ap':'AP 接入点','ztjm-theme-wds-master':'WDS 主模式','ztjm-theme-wds-client':'WDS 客户端'}
ADM={p:rd('package/%s/files/www/luci-static/ztjm/admin.htm'%p) for p in PKGS}
LG=rd('修改日志.md'); RM=rd('README.md'); DOC=rd('docs/三包分模式架构-现行口径.md')
GN=rd('scripts/gen-release-notes.sh'); LOGIN=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm')
OP=rd('firmware-integration/R409-5.4WDS主实机意见.md')
INST=rd('docs/R408-普通系统一次性安装口径.md')
JS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')

# ---- 1. 三包六页签配对与 R409 消歧 ----
for p,s in ADM.items():
    tabs=re.findall(r'data-tab="([^"]+)"',s); panes=re.findall(r'data-pane="([^"]+)"',s)
    chk(set(tabs)==set(panes)=={'ov','net','wl','sys','log','adv'} and len(tabs)==6,
        '%s 六页签 data-tab ↔ data-pane 一一配对'%p)
    chk('本页就是唯一的系统后台' in s and '没有第二个后台' in s
        and '仿 UBNT 界面的 OpenWrt 高级后台' in s and '缺能力时显示' in s and '非页面故障' in s,
        '%s 顶栏 R410 消歧：唯一仿 UBNT 高级后台 / 无第二后台 / -- 是固件侧缺口'%p)
    chk('data-tab="adv"' in s and '不跳第二个后台' in s,
        '%s 高级设置按钮 title 指路本页分区'%p)
    chk('href="/cgi-bin/luci/"' not in s and '打开高级设置' not in s
        and '本页即唯一后台' in s and '/cgi-bin/luci/admin/system/package-manager' in s,
        '%s adv 面板：无第二后台外链 / 唯一后台口径 / package-manager 候选对齐'%p)
    chk('data-ztjm-scope="admin"' in s and '只读页签' in s,
        '%s 仍是只读后台、无模式切换'%p)
chk('function wireTabsAndConfig' in JS and '$$(\'[data-tab]\')' in JS
    and "safeStep('tabs', wireTabsAndConfig)" in JS,
    '共享 JS 通用页签接线且在 boot 分段容错内挂载（点了不切页的旧病已防）')

# ---- 2. 共享登录页消歧 ----
chk('href="/cgi-bin/luci"' not in LOGIN and '没有其它后台' in LOGIN,
    'R410 登录页撤除第二后台直链、写明没有其它后台')
chk('登录进系统后会持续提示修改默认密码' not in LOGIN and '仿 UBNT 界面的 OpenWrt 高级后台' in LOGIN,
    '登录页删合包改密残留、写明登录落唯一仿 UBNT 高级后台')

# ---- 3. 真渲染：WDS 主包 admin.htm 六页签逐点切换 ----
try:
    from playwright.sync_api import sync_playwright
    W='/tmp/ztjm-r409-render'; shutil.rmtree(W,ignore_errors=True); os.makedirs(W)
    D=W+'/www'; os.makedirs(D,exist_ok=True)
    def merge(src):
        for dp,_,fn in os.walk(src):
            rel=os.path.relpath(dp,src); td=D if rel=='.' else os.path.join(D,rel)
            os.makedirs(td,exist_ok=True)
            for f in fn: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
    merge('package/ztjm-theme-common/files/www'); merge('package/ztjm-theme-wds-master/files/www')
    data=io.open('/data/workspace/.r405sim/wds-master.json',encoding='utf-8').read()
    h=functools.partial(http.server.SimpleHTTPRequestHandler,directory=D)
    srv=http.server.ThreadingHTTPServer(('127.0.0.1',8823),h)
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as p:
        b=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        ctx=b.new_context(viewport={'width':1440,'height':900})
        ctx.add_cookies([{'name':'sysauth_http','value':'demo','domain':'127.0.0.1','path':'/'}])
        pg=ctx.new_page(); errs=[]
        pg.on('pageerror',lambda e: errs.append(str(e)))
        def route(r,request):
            u=r.request.url
            if '/cgi-bin/ztjm-data' in u: r.fulfill(status=200,content_type='application/json',body=data)
            elif '/cgi-bin/ztjm-role' in u: r.fulfill(status=200,content_type='application/json',body='{"ok":false}')
            else: r.continue_()
        pg.route('**/*',route)
        pg.goto('http://127.0.0.1:8823/luci-static/ztjm/admin.htm',wait_until='domcontentloaded')
        pg.wait_for_timeout(1200)
        chk(pg.title()=='ZTJM · 系统后台' and pg.locator('[data-tab]').count()==6,
            '真渲染：标题与六页签在位')
        good=True
        for t in ['ov','net','wl','sys','log','adv']:
            pg.click('[data-tab="%s"]'%t); pg.wait_for_timeout(120)
            vis=pg.evaluate("()=>Array.from(document.querySelectorAll('[data-pane]')).filter(p=>getComputedStyle(p).display!=='none').map(p=>p.dataset.pane)")
            if vis!=[t]: good=False
        chk(good,'真渲染：ov/net/wl/sys/log/adv 逐点 6/6 正常切换（页签不是坏的）')
        chk(not errs,'真渲染：零 JS 运行错误（%s）'%(errs[:2] if errs else '无'))
        chk('本页就是唯一的系统后台' in pg.locator('body').inner_text(),
            '真渲染：R410 消歧文案在页面可见')
        b.close()
    srv.shutdown(); shutil.rmtree(W,ignore_errors=True)
except Exception as e:
    chk(False,'真渲染实桩可用（异常：%s）'%e)

# ---- 4. 意见单 7 条日志证据与归属 ----
for k in ['caldata.bin','caldata_1.bin','qdss_trace_config.bin','Failed to download QDSS config to FW: -12',
          'gpio26 request failed, ret:-517','tsens device is not enabled','state DOWN','qdisc noop',
          '/cgi-bin/luci/','R407-刷机后接线与取数依赖核验表.md','主题仓不编驱动']:
    chk(k in OP,'意见单含实机证据/归属：%s'%k)

# ---- 5. 全仓指向与日志 ----
HIST=rd('docs/更新日志-完整历史.md')
chk('R409' in LG and '## R409 补记' in LG,'唯一日志含 R409 补记')
chk('R409' in HIST and 'R409-5.4WDS主实机意见.md' in RM,'README 含 R409 消歧与意见单指向')
chk('R409' in DOC and 'R409-5.4WDS主实机意见.md' in DOC,'现行总纲含 R409 后台归属')
chk('后台到底是哪个（R410）' in GN and '没有第二个后台' in GN,'下载页重要的事含 R410 唯一后台消歧行')
chk('输完密码不是原生 OpenWrt 后台' in INST,'R408 安装口径定位表补该现象')
lc=rd('scripts/local-check.sh')
chk('verify-r409-admin-tab-clarity.sh' in lc and '== 117.' in lc,'第 117 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R409/R410 复核通过：六页签真渲染 / 唯一后台消歧 / 登录页口径 / 固件仓意见单证据 / 全仓指向')
PY
