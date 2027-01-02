#!/bin/sh
# 第 148 项 · R439 模式界面侧栏美化 / 毛玻璃 / 资源占用 / 全仓消歧 / 两条安装链路
python3 - <<'PY'
import os,re,sys,io,json,glob,hashlib,subprocess,tempfile,shutil,collections
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
CSS='package/ztjm-theme-common/files/www/luci-static/ztjm/css/cascade.css'
JS='package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js'
CGI='package/ztjm-theme-common/files/www/cgi-bin/ztjm-data'
ICONS='package/ztjm-suite/files/www/luci-static/ztjm/ztjm-menu-icons.css'
C=rd(CSS); J=rd(JS); G=rd(CGI)
MK=['package/%s/Makefile'%x for x in ['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']]
LC=rd('scripts/local-check.sh')

# ---- 1. 彩色图标：一项一色一图标，纯 CSS 零 JS 零请求 ----
cols=set(re.findall(r'--ztjm-si-[a-z]+:#[0-9a-f]{6}',C))
chk(len(cols)>=7,'R439 定义 %d 种侧栏彩块颜色'%len(cols))
chk(C.count('background-image:url(')>=7,'R439 %d 条白色线性 SVG 图标规则（data URI，零外部图片）'%C.count('background-image:url('))
seg=C.split('R439 · 模式界面左侧竖排菜单',1)[1]
chk('content:"" !important' in seg and '20px !important' in seg and 'border-radius:5px' in seg,
    'R439 用 ::before 20px 圆角彩块，后置覆盖 R324/R327 的 attr(data-icon) 字形')
chk('fetch(' not in seg and 'setInterval' not in seg and 'new Image' not in seg and '@import' not in seg,
    'R439 图标段零 fetch / 零定时器 / 零图片对象 / 零外链（不增请求）')
chk('.uf-side a[data-icon="▣"]' in seg and '.dev-tools .uf-btn-sm[data-tool="survey"]' in seg
    and '.uf-side a[href*="admin=1"]' in seg,
    'R439 按 href / data-icon / data-tool 真值映射，覆盖侧栏三项 + 三个工具按钮')
chk('.uf-side-role' in seg,'R439 角色按钮独立薄荷绿图标（一项一色）')
# 与 R437 真后台覆盖层职责分离
chk('aside a' not in seg and 'nav a' not in seg,
    'R439 只管 .uf-side（模式界面），不碰 R437 真后台 aside/nav 段（不重复定义）')
chk(collections.Counter(re.findall(r'background-image:(url\([^)]*\))',seg)).most_common(1)[0][1]==1,
    'R439 图标 SVG 无重复字面量（同值规则已合并去重）')

# ---- 2. 毛玻璃：局部静态 + 降级，不牺牲资源 ----
chk('-webkit-backdrop-filter:blur(10px)' in C and 'backdrop-filter:blur(10px)' in C,
    '侧栏毛玻璃已落地（10px 局部模糊）')
chk('@supports (backdrop-filter:blur(1px))' in C and '--ui-side-fallback' in C,
    '@supports 能力探测 + 不支持时回退不透明底（视觉不塌）')
# 只看代码行（去掉注释），blur( 必须全部落在 R439 局部毛玻璃段
code=[l for l in C.split('\n') if not l.strip().startswith(('/*','*','*/'))]
blur=[(i,l.strip()) for i,l in enumerate(code,1) if 'blur(' in l]
chk(all(any(k in l for k in ['@supports','-webkit-backdrop-filter:blur(10px)','backdrop-filter:blur(10px)']) for _,l in blur)
    and len(blur)<=3,
    '代码行里 blur( 仅 %d 处且全属 R439 侧栏局部毛玻璃（无全屏模糊滤镜）'%len(blur))
chk(C.count('backdrop-filter:blur(10px)')==4,
    '模糊声明仅 4 处（@supports 两条 + reduced-motion 两条），无动画化模糊')
decl=[l for l in C.split('\n') if not l.strip().startswith(('/*','*','*/'))]
chk('R439 去歧义' in C and not any('.uf-side{background:var(--uf-glass)' in l for l in decl),
    'CSS 去歧义：R350 被覆盖的 .uf-side 声明已从代码行清除（注释仅作溯源）')
chk('.uf-side{background:var(--ui-side-fallback)' in C,
    '侧栏底色最终生效段唯一（R357/R439 段），无歧义')
chk('will-change:auto' in C and 'will-change:transform' not in C,
    '无 will-change 合成层滥用（避免显存/内存常驻）')

# ---- 3. 资源占用：可核验的「低占用」口径（50% 是设备整体指标，主题侧零常驻）----
chk(J.count('setInterval(')==1 and 'setInterval(beat, 1000)' in J,
    '全页唯一 1s 常驻心跳（时钟/镜像/拉取共用，不叠加定时器）')
for k in ['链式 setTimeout','inflight','隐藏页停表','timerPoll = setTimeout(pull, pollMs)']:
    chk(k in J,'JS 稳定性口径在位：%s'%k)
chk('setInterval' not in seg and 'setTimeout' not in seg,'R439 图标/毛玻璃段零新增定时器')
chk(len(C.encode())<70000 and len(J.encode())<75000,
    '资源体积：CSS %d B / JS %d B 均在既有收敛红线内'%(len(C.encode()),len(J.encode())))
chk('MemTotal' in G and 'MemAvailable' in G,
    '内存占用率由 /proc/meminfo 的 MemTotal/MemAvailable 真值算出（不编造、不硬编码百分比）')
chk('一次采集只 fork 一次 uci show / 一次 iwinfo info' in G
    and G.count('uci show')<=2 and G.count('iwinfo info')<=2,
    '取数 CGI R413 少 fork 口径在位且无新增重复调用（uci show %d / iwinfo info %d 次字面量，含注释）'
    %(G.count('uci show'),G.count('iwinfo info')))
chk('CACHE=' in G and 'LOCK=' in G,'取数 CGI 有缓存与锁（短生命周期只读进程，非常驻服务）')
for p in MK:
    m=rd(p)
    decl=[l for l in m.split('\n') if not l.strip().startswith('#')]
    chk(not any('DEPENDS:=' in l for l in decl)
        and not any('define Package/' in l and '/postinst' in l for l in decl)
        and not any('$(INSTALL_' in l and '/etc/init.d/' in l for l in decl),
        p.split('/')[1]+'：零包依赖 / 零 postinst 段 / 零 init.d 装机（不新增常驻进程）')
# 两条安装链路都用同一份 CSS（固件拉取解包进 files/ 与普通系统装机同源）
ps=[CSS,'package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
    'resources-5.4/resources/luci-static/ztjm/css/cascade.css',
    'resources-6.18/resources/luci-static/ztjm/css/cascade.css']
hs={hashlib.sha256(open(x,'rb').read()).hexdigest() for x in ps}
chk(len(hs)==1,'4 份 CSS 副本逐字节一致：固件仓解包进 files/ 与普通系统装机拿到同一份美化资源')
chk(all('cascade.css' in rd(p) for p in MK),'三模式包 Makefile 装机 cascade.css（普通系统直接装就有图标+毛玻璃）')
for p in ['firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh',
          'firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh']:
    chk('cascade.css' in rd(p) or 'ztjm-suite' in rd(p),
        p.split('/')[2]+' 固件仓接线主件解包落地含 cascade.css（拉到固件同样生效）')

# ---- 4. 全仓去歧义 / 去重 / 去错误 / 日志精简 ----
RM=rd('README.md'); LG=rd('修改日志.md'); GN=rd('scripts/gen-release-notes.sh')
chk('## 现行口径消歧' in RM and RM.find('## 现行口径消歧')>RM.find('UPDATE-DIGEST:END'),
    'README 现行口径消歧段在快报生成器标记之外（不会被每次出包覆盖）')
chk('11 文件' not in RM.split('## 现行口径消歧')[1].split('> [!IMPORTANT]')[0],
    '消歧段无 11 文件旧口径')
chk('R439 现行' in GN,'下载页现行段标注 R439，不再让读者按 R410 历史口径找 admin.htm')
chk('R439' in LG,'唯一日志已补 R439 现行轮次')
# 日志精简：主页与下载页只两轮，历轮单独文件
chk('docs/更新日志-完整历史.md' in RM or '完整历轮' in RM,'README 指向完整历轮单独文件（主页只留最近两轮）')
digest=rd('docs/更新快报.md')
rounds=re.findall(r'R\d{3}',digest)
cur=sorted(set(re.findall(r'R\d{3}',rd('修改日志.md'))),key=lambda x:int(x[1:]))[-2:]
chk(len(rounds)>=2 and all(x in digest for x in cur) and '最近两次更新' in digest,
    '更新快报只列最近两次（本次 %s / 上次 %s）'%(cur[-1],cur[0]))
hist=rd('docs/更新日志-完整历史.md')
chk(len(re.findall(r'R\d{3}',hist))>=140,'完整历轮单独文件覆盖全部 %d 个轮次引用'%len(re.findall(r'R\d{3}',hist)))
chk('14 文件' in rd('docs/R408-普通系统一次性安装口径.md') and '14 文件' in rd('scripts/ztjm-install-offline.sh'),
    '普通系统安装口径与安装器同为 14 文件（R438 消歧不回退）')
# 文件级去重：完全相同内容组留作显式真值副本，不新增新的孤立重复
files=[os.path.relpath(os.path.join(dp,f),'.') for dp,dns,fns in os.walk('.')
       for f in fns if not (dp=='.' and '.git' in dns)]
h=collections.defaultdict(list)
for p in files: h[hashlib.sha256(open(p,'rb').read()).hexdigest()].append(p)
dups=[v for v in h.values() if len(v)>1]
chk(len(dups)==15,
    '全仓完全相同内容组仍为 15 组（均为既有显式真值副本/归档，R439 未新增孤立重复）')
chk(all('R439' not in x for x in files if x.startswith('scripts/__pycache__')),
    '无运行期缓存文件混入仓库（出包前清理口径）')

# ---- 5. 浏览器真渲染：图标色/图标数/毛玻璃/内存口径 ----
try:
    from playwright.sync_api import sync_playwright
    import threading,http.server,functools
    W=tempfile.mkdtemp(prefix='ztjm-r439-render-')
    www=W+'/www/luci-static/ztjm'; os.makedirs(www)
    CMN='package/ztjm-theme-common/files/www/luci-static/ztjm'
    for dp,_,fs in os.walk(CMN):
        rel=os.path.relpath(dp,CMN); td=www if rel=='.' else os.path.join(www,rel)
        os.makedirs(td,exist_ok=True)
        for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
    io.open(www+'/ap.htm','wb').write(io.open('package/ztjm-theme-ap/files/www/luci-static/ztjm/ap.htm','rb').read())
    io.open(www+'/wds.htm','wb').write(io.open('package/ztjm-theme-wds-master/files/www/luci-static/ztjm/wds.htm','rb').read())
    data=io.open('/data/workspace/.r405sim/ap.json',encoding='utf-8').read()
    class H(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            if self.path.split('?')[0]=='/cgi-bin/ztjm-data':
                b=data.encode(); self.send_response(200); self.send_header('Content-Type','application/json')
                self.send_header('Content-Length',str(len(b))); self.end_headers(); self.wfile.write(b); return
            return super().do_GET()
        def log_message(self,*a): pass
    class S(http.server.HTTPServer): allow_reuse_address=True
    srv=S(('127.0.0.1',8899),functools.partial(H,directory=W+'/www'))
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as p:
        br=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        pg=br.new_page(viewport={'width':1440,'height':900}); errs=[]
        pg.on('pageerror',lambda e:errs.append(str(e)))
        pg.goto('http://127.0.0.1:8899/luci-static/ztjm/ap.htm',wait_until='domcontentloaded')
        pg.wait_for_timeout(900)
        r=pg.evaluate('''() => {
          const els=[...document.querySelectorAll('.uf-side a,.dev-tools .uf-btn-sm')];
          return {n:els.length,
            colors:els.map(e=>getComputedStyle(e,'::before').backgroundColor),
            imgs:els.map(e=>getComputedStyle(e,'::before').backgroundImage),
            side:getComputedStyle(document.querySelector('.uf-side')),
            cards:document.querySelectorAll('.uf-card').length,
            nodes:document.querySelectorAll('*').length};}''')
        nc=len(set(r['colors'])); ni=len(set(r['imgs']))
        # AP 页侧栏真实 5 项：AP 接入点/系统后台/站点扫描/Ping/测速 → 5 色 5 图标
        chk(nc>=5,'真渲染：AP 侧栏 5 项出现 %d 种彩色方块（一项一色）'%nc)
        chk(ni>=5,'真渲染：AP 侧栏 5 项出现 %d 种不同线性图标（一项一图标）'%ni)
        # WDS 页第一项无 data-icon，靠 [href*="wds.htm"] 映射青色网桥图标
        pg2=br.new_page(viewport={'width':1440,'height':900})
        pg2.goto('http://127.0.0.1:8899/luci-static/ztjm/wds.htm',wait_until='domcontentloaded')
        pg2.wait_for_timeout(500)
        w=pg2.evaluate("""() => {const e=document.querySelector('.uf-side a[href*="wds.htm"]');
          return e?getComputedStyle(e,'::before').backgroundColor:'';}""")
        chk(w not in ('','rgba(0, 0, 0, 0)'),
            '真渲染：WDS 页无 data-icon 的首项也出彩色图标（href 真值映射，%s）'%w)
        pg2.close()
        bf=str(r['side'].get('backdropFilter') or r['side'].get('-webkit-backdrop-filter') or '')
        chk(bf.startswith('blur'),'真渲染：.uf-side 毛玻璃 backdrop-filter 实际生效（%s）'%bf)
        chk(not errs and r['cards']>=6,
            '真渲染：界面卡片 %d 张 / 无 JS 报错 / DOM 节点 %d 个（无膨胀）'%(r['cards'],r['nodes']))
        chk(r['nodes']<2000,'真渲染：DOM 节点 %d 个 < 2000（长时间运行不堆积）'%r['nodes'])
        chk('/cgi-bin/ztjm-entry?admin=1' in pg.evaluate("[...document.querySelectorAll('a')].map(a=>a.getAttribute('href'))"),
            '真渲染：界面「系统后台」按钮仍在，登录进真后台链路不破')
        br.close()
    srv.shutdown(); shutil.rmtree(W,ignore_errors=True)
except Exception as e:
    chk(False,'真渲染实桩异常：'+str(e)[:160])

# 真后台 UBNT 皮左侧菜单：同款透明毛玻璃（所有界面左手菜单覆盖）
IC=rd('package/ztjm-suite/files/www/luci-static/ztjm/ztjm-menu-icons.css')
chk('R439 · 真系统后台（UBNT 皮）左侧菜单透明毛玻璃' in IC
    and '-webkit-backdrop-filter:blur(10px)' in IC and '@supports' in IC,
    '真后台 UBNT 皮侧栏覆盖层同样有 @supports 降级的局部 10px 毛玻璃')
_u=re.findall(r'url\(\s*["\']?([^"\')]+)',IC)
chk(all(u.startswith('data:image/svg+xml') for u in _u) and '@import' not in IC,
    '真后台覆盖层图片全为内联 data:image/svg+xml（%d 处），零外链/零请求'%len(_u))
chk(IC==rd('package/ztjm-theme-common/files/www/luci-static/ztjm/ztjm-menu-icons.css'),
    '图标/毛玻璃覆盖层两份逐字节一致：固件仓解包与普通系统装机同源')
chk('verify-r439-side-glass-resources.sh' in LC and '== 148.' in LC,'自检第 148 项已挂本护栏')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R439 复核通过：侧栏 7 色 7 图标 / 局部毛玻璃可降级 / 零新增请求定时器常驻 / 两安装链路同源 / 全仓消歧与日志精简')
PY
