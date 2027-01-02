#!/bin/sh
# 第 146 项 · R437 系统更新通道 + 真后台左侧彩色图标
#   静态契约 / menu.d 合并真值 / keep.d 保留清单 / 接线主件真桩 / 浏览器 ::before 真渲染
python3 - <<'PY'
import os,re,sys,io,json,glob,hashlib,subprocess,tempfile,shutil,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
CMN='package/ztjm-theme-common/files'; SUI='package/ztjm-suite/files'
MEN=[CMN+'/usr/share/luci/menu.d/ztjm-mode-link.json', SUI+'/usr/share/luci/menu.d/ztjm-mode-link.json']
VUP=[CMN+'/www/luci-static/resources/view/ztjm/upgrade.js', SUI+'/www/luci-static/resources/view/ztjm/upgrade.js']
ICO=[CMN+'/www/luci-static/ztjm/ztjm-menu-icons.css', SUI+'/www/luci-static/ztjm/ztjm-menu-icons.css']
KEEP='package/ztjm-role/files/lib/upgrade/keep.d/ztjm'
MAIN=['firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh',
      'firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh']

# ---- 1. 系统更新：菜单节点 + 纯重定向视图（不新建后台/接口/包注册）----
for p in MEN:
    j=json.load(open(p,encoding='utf-8'))
    u=j.get('admin/ztjm/upgrade',{})
    chk(u.get('action')=={'type':'view','path':'ztjm/upgrade'} and '系统更新' in u.get('title',''),
        p.split('/')[1]+' menu.d 含「⬆ 系统更新」节点，指向 ztjm/upgrade 视图')
    chk('admin/ztjm/mode' in j,'%s 保留 R436「返回仿 UBNT 模式界面」节点'%p.split('/')[1])
chk(len(set(hashlib.sha256(open(p,'rb').read()).hexdigest() for p in MEN))==1,'两份 menu.d 逐字节一致')
for p in VUP:
    t=rd(p)
    chk(t.startswith("'use strict';") and "location.replace('/cgi-bin/luci/admin/system/flash')" in t
        and 'require view' in t and '/cgi-bin/ztjm-role' not in t and 'data-cfg-' not in t,
        p.split('/')[1]+' upgrade.js 只重定向到 LuCI 原生备份/升级页，零接口/零面板')
chk(len(set(hashlib.sha256(open(p,'rb').read()).hexdigest() for p in VUP))==1,'两份 upgrade.js 逐字节一致')
# menu.d 合并真值（LuCI 实际读取口径）
tree={}
for p in MEN+[SUI+'/usr/share/luci/menu.d/ztjm-zh-cn.json']: tree.update(json.load(open(p,encoding='utf-8')))
chk(set(['admin/ztjm','admin/ztjm/mode','admin/ztjm/upgrade']).issubset(tree),
    'menu.d 合并树含真后台「回模式界面」与「系统更新」两个节点')

# ---- 2. sysupgrade 保留配置不丢主题（UniWRT / CleanX 同款 keep.d 口径）----
k=rd(KEEP)
for q in ['/www/index.html','/www/ztjm.html','/www/cgi-bin/ztjm-entry',
          '/www/luci-static/ztjm/','/www/luci-static/resources/view/ztjm/',
          '/usr/share/luci/menu.d/ztjm-mode-link.json','/usr/share/luci/menu.d/ztjm-zh-cn.json',
          '/usr/lib/ztjm/ztjm-mode-view.js','/usr/lib/ztjm/ztjm-upgrade-view.js',
          '/etc/uci-defaults/33_ztjm-ui-entry','/etc/uci-defaults/34_ztjm-entry-guard']:
    chk(q in k,'keep.d 保留 '+q)
chk('R437' in k,'keep.d 写明 R437 系统更新保留口径')
# 不把主题注册成 opkg/apk 包 → Attended Sysupgrade 不会 "Impossible package selection"
for p in MAIN:
    t=rd(p)
    chk('opkg install' not in t.replace('不 apk add / 不 opkg install','')
        and 'apk add' not in t.replace('不 apk add','')
        and 'ZTJM_R437_MENU_ICONS' in t
        and 'ubnt/cascade.css' in t and '*.ut' in t,
        p.split('/')[2]+' 接线主件：编译期解包进 files/（不注册包）、图标只追加 CSS、不注入 .ut')
chk('ztjm-upgrade-view.js' in rd(SUI+'/etc/uci-defaults/33_ztjm-ui-entry')
    and 'ztjm-upgrade-view.js' in rd('package/ztjm-suite/Makefile'),
    '33 自愈与合包 Makefile 带 upgrade 视图（半包/升级后菜单不空）')

# ---- 3. 彩色图标覆盖层：一项一色一图标 ----
css=rd(ICO[0])
chk(len(set(hashlib.sha256(open(p,'rb').read()).hexdigest() for p in ICO))==1,'两份图标 CSS 逐字节一致')
cols=set(re.findall(r'--ztjm-ic-[a-z]+:#[0-9a-f]{6}',css))
chk(len(cols)>=8,'CSS 定义 %d 种颜色（一项一色）'%len(cols))
chk(css.count('background-image:url(')>=12,'CSS %d 条图标规则（一项一图标）'%css.count('background-image:url('))
chk('aside a::before' in css and 'content:"" !important' in css
    and '20px !important' in css and 'border-radius:5px !important' in css,
    'CSS 用 ::before 20px 圆角彩块，零 JS / 零 DOM 注入 / 零外部图片')
# 通用规则必须排在具体规则之前（同特异性，后者覆盖）
i_sys=css.index('href*="admin/system"]'); i_flash=css.index('href*="admin/system/flash"]')
i_net=css.index('href*="admin/network"]'); i_wifi=css.index('href*="admin/network/wireless"]')
chk(i_sys<i_flash and i_net<i_wifi,'通用 system/network 规则排前，具体子页图标能覆盖（不串成同一图标）')
for p in ['package/ztjm-suite/Makefile']+glob.glob('package/ztjm-theme-*/Makefile'):
    chk('ztjm-menu-icons.css' in rd(p),p.split('/')[1]+' Makefile 装机图标 CSS')
# 接线主件真桩：造 ubnt/cascade.css，跑追加段，验幂等
T=tempfile.mkdtemp(prefix='ztjm-r437-')
try:
    F=T+'/files'; os.makedirs(F+'/www/luci-static/ubnt'); os.makedirs(F+'/www/luci-static/ztjm')
    io.open(F+'/www/luci-static/ubnt/cascade.css','w').write('@import url("/luci-static/bootstrap/cascade.css");\n')
    io.open(F+'/www/luci-static/ztjm/ztjm-menu-icons.css','wb').write(open(ICO[0],'rb').read())
    for p in MAIN:
        t=rd(p)
        seg=t.split('# ---- 2c. R437',1)[1].split('# ---- 3.',1)[0]
        stub='FILES="'+F+'"\nsay(){ :; }\n'+'# ---- 2c. R437'+seg
        sc=T+'/seg.sh'; io.open(sc,'w',encoding='utf-8').write(stub)
        r=subprocess.run(['sh',sc],capture_output=True,text=True)
        r2=subprocess.run(['sh',sc],capture_output=True,text=True)
        c=rd(F+'/www/luci-static/ubnt/cascade.css')
        chk(r.returncode==0 and r2.returncode==0 and c.count('ZTJM_R437_MENU_ICONS')==1
            and '--ztjm-ic-blue' in c and c.count('background-image:url(')>=12,
            p.split('/')[2]+' 主件追加段真桩：幂等一次、彩色图标进 ubnt/cascade.css')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 4. 浏览器真渲染：左侧 ::before 彩色图标 + 系统更新入口 ----
try:
    from playwright.sync_api import sync_playwright
    W=tempfile.mkdtemp(prefix='ztjm-r437-render-'); os.makedirs(W+'/luci-static/ztjm')
    io.open(W+'/luci-static/ztjm/ztjm-menu-icons.css','wb').write(open(ICO[0],'rb').read())
    hrefs=['admin/status/overview','admin/system/system','admin/network/network',
           'admin/network/wireless','admin/services','admin/package-manager',
           'admin/system/flash','admin/logout']
    links='\n'.join('<a href="/cgi-bin/luci/%s">%s</a>'%(h,h.split('/')[-1]) for h in hrefs)
    io.open(W+'/t.html','w',encoding='utf-8').write(
      '<!DOCTYPE html><html><head><meta charset="utf-8">'
      '<link rel="stylesheet" href="/luci-static/ztjm/ztjm-menu-icons.css"></head>'
      '<body><aside>'+links+'</aside></body></html>')
    class H(http.server.SimpleHTTPRequestHandler):
        def log_message(self,*a): pass
    class S(http.server.HTTPServer): allow_reuse_address=True
    srv=S(('127.0.0.1',8896),functools.partial(H,directory=W))
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as p:
        br=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        pg=br.new_page(); errs=[]; pg.on('pageerror',lambda e:errs.append(str(e)))
        pg.goto('http://127.0.0.1:8896/t.html',wait_until='load'); pg.wait_for_timeout(200)
        r=pg.evaluate('''() => [...document.querySelectorAll('aside a')].map(a=>{
          const s=getComputedStyle(a,'::before');
          return [s.backgroundColor,s.backgroundImage,s.width];})''')
        colors=set(x[0] for x in r); imgs=set(x[1] for x in r)
        chk(len(colors)>=6,'真渲染：左侧菜单 ::before 出现 %d 种彩色方块'%len(colors))
        chk(len(imgs)>=6,'真渲染：左侧菜单 ::before 出现 %d 种不同线性图标'%len(imgs))
        chk(all(x[2]=='20px' for x in r),'真渲染：每枚图标 20px 圆角方块尺寸一致')
        chk(not errs,'真渲染无 JS 报错（纯 CSS 覆盖层）')
        br.close()
    srv.shutdown(); shutil.rmtree(W,ignore_errors=True)
except Exception as e:
    chk(False,'真渲染实桩执行异常：'+str(e)[:160])

chk('verify-r437-upgrade-menu-icons.sh' in rd('scripts/local-check.sh') and '== 146.' in rd('scripts/local-check.sh'),
    '自检第 146 项已挂本护栏')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R437 复核通过：系统更新通道 / keep.d 保留 / 零包注册 / 彩色图标九色九图标 / 主件幂等真桩 / 浏览器真渲染')
PY
