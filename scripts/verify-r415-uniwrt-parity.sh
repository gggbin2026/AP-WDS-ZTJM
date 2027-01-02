#!/bin/sh
# 第 124 项：R415 直读 UniWRT 一手 README 后的逐条核验
#   —— 版本化资源硬护栏 / 主题记忆优先真渲染 / 零外部请求 / --status 只读诊断 / 不变量 / 全仓消歧
python3 - <<'PY'
import os,re,sys,io,re,glob,json,shutil,subprocess,tempfile,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
R=os.getcwd()
PAGES=sorted(glob.glob('package/ztjm-theme-*/files/www/luci-static/ztjm/*.htm'))
CSS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/css/cascade.css')
JS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')
INS=rd('scripts/ztjm-install-offline.sh')
WF=rd('.github/workflows/release.yml')
LG=rd('修改日志.md'); RM=rd('README.md'); TOT=rd('docs/三包分模式架构-现行口径.md')
GN=rd('scripts/gen-release-notes.sh'); LED=rd('scripts/patch-ledger.json')
DOC=rd('docs/R415-UniWRT直读核验与零越界补齐.md'); LC=rd('scripts/local-check.sh')
R408=rd('docs/R408-普通系统一次性安装口径.md')
SRC=[rd(p) for p in PAGES]

# ---- 1. 版本化资源（UniWRT "Assets are versioned per release"）----
chk('sed -i -E "s/\\?v=[0-9A-Za-z.\\-]+/?v=${V}/g"' in WF,
    'release.yml 版本化改写段在位（R316）')
chk(len(PAGES)==7 and all('?v=1.0.1' in s for s in SRC if '?v=' in s),
    '仓内 7 页基线 ?v=1.0.1 不动（编译副本才改写）')
chk(sum(s.count('?v=') for s in SRC)>=12,'页面 CSS/JS 引用均带版本戳（%d 处）'%sum(s.count('?v=') for s in SRC))
# 实桩：假 SDK 树真跑 release.yml 同款 sed（不是空断言）
W=tempfile.mkdtemp(prefix='ztjm-r415-ver-')
try:
    D=os.path.join(W,'sdk'); os.makedirs(os.path.join(D,'package','ztjm'))
    for d in glob.glob('package/*/'):
        shutil.copytree(d,os.path.join(D,'package','ztjm',os.path.basename(d.rstrip('/'))))
    V='1.0.64'
    for m in glob.glob(D+'/package/ztjm/*/Makefile'):
        subprocess.run(['sed','-i','-E','s/^(PKG_VERSION:=)v?[0-9][0-9A-Za-z.\\-]*/\\1'+V+'/',m],check=True)
    for p in glob.glob(D+'/package/ztjm/**/*.htm',recursive=True):
        subprocess.run(['sed','-i','-E','s/\\?v=[0-9A-Za-z.\\-]+/?v='+V+'/g',p],check=True)
    stamps=set()
    for p in glob.glob(D+'/package/ztjm/**/*.htm',recursive=True):
        stamps|=set(re.findall(r'\?v=([0-9A-Za-z.\-]+)',rd(p)))
    mks=[rd(p) for p in glob.glob(D+'/package/ztjm/*/Makefile')]
    chk(stamps=={V},'假 SDK 树实桩：全部页面版本戳改写为 %s（%s）'%(V,stamps or '空'))
    chk(all('PKG_VERSION:='+V in m for m in mks),'假 SDK 树实桩：Makefile PKG_VERSION 同步改写')
    chk(all('?v=1.0.1' in s for s in SRC if '?v=' in s),'实桩只改 SDK 副本，仓内基线不动')
finally: shutil.rmtree(W,ignore_errors=True)
chk('硬刷新' in INS and 'Ctrl+Shift+R' in INS,
    '安装器装完必读含 UniWRT 同款「一次硬刷新」（版本化资源所以只需一次）')

# ---- 2. --status / --dry-run 只读诊断（UniWRT 可观测性）----
chk('--status' in INS and '--dry-run' in INS and '只读诊断' in INS,
    '安装器含 --status / --dry-run 只读诊断段')
for k in ['包管理器:','已装模式包:','装机清单:','13 段取数 CGI:','静态资源版本戳:','uhttpd.main.index_page:']:
    chk(k in INS,'--status 输出字段：%s'%k)
chk('不写 uci' in INS and '不碰包数据库写操作' in INS,'--status 明写零写入')
# 实桩：真跑 --status，指定独立 WORK 并断言零创建
W2='/tmp/ztjm-r415-status-probe'; shutil.rmtree(W2,ignore_errors=True)
o=subprocess.run(['sh','scripts/ztjm-install-offline.sh','--status'],capture_output=True,text=True,
                 env=dict(os.environ,ZTJM_INSTALL_WORK=W2))
out=o.stdout+o.stderr
chk(o.returncode==0,'--status 真跑 rc=0')
chk('只读诊断' in out and '---- 诊断结束 ----' in out and '安装完成' not in out,
    '--status 真跑走诊断分支、不触发安装')
chk(all(k in out for k in ['包管理器:','已装模式包:','装机清单:','静态资源版本戳:','硬刷新']),
    '--status 真跑关键字段全出')
chk(not os.path.exists(W2),'--status 真跑零副作用（工作目录未创建，只读到 /etc/os-release）')
shutil.rmtree(W2,ignore_errors=True)

# ---- 3. 主题记忆优先（UniWRT "remembered per browser and take precedence"）----
for p in PAGES:
    s=rd(p)
    if 'localStorage' in s:
        chk("localStorage.getItem('ztjm-theme')" in s and 'prefers-color-scheme' in s
            and 'try{' in s and 'catch(e)' in s,
            '%s head：localStorage 优先 / 系统偏好兜底 / 不可用不抛错'%os.path.basename(p))
try:
    from playwright.sync_api import sync_playwright
    W3=tempfile.mkdtemp(prefix='ztjm-r415-theme-'); www=W3+'/www'; os.makedirs(www,exist_ok=True)
    for d in ['package/ztjm-theme-common/files/www','package/ztjm-theme-ap/files/www']:
        for dp,_,fs in os.walk(d):
            rel=os.path.relpath(dp,d); td=www if rel=='.' else os.path.join(www,rel)
            os.makedirs(td,exist_ok=True)
            for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
    class H(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            if self.path.startswith('/cgi-bin/'):
                self.send_response(404); self.send_header('Content-Length','0'); self.end_headers(); return
            return super().do_GET()
        def log_message(self,*a): pass
    class S(http.server.HTTPServer): allow_reuse_address=True
    srv=S(('127.0.0.1',8858),functools.partial(H,directory=www))
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as pw:
        br=pw.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        res={}
        for key,mem,cs in [('A','light','dark'),('B','dark','light')]:
            ctx=br.new_context(color_scheme=cs)
            ctx.add_init_script("try{localStorage.setItem('ztjm-theme','%s')}catch(e){}"%mem)
            pg=ctx.new_page(); pg.goto('http://127.0.0.1:8858/luci-static/ztjm/ap.htm',wait_until='domcontentloaded')
            res[key]=pg.evaluate("document.documentElement.dataset.theme"); ctx.close()
        br.close()
    srv.shutdown(); srv.server_close(); shutil.rmtree(W3,ignore_errors=True)
    print('  [主题记忆真渲染] localStorage=light/系统dark → %s ; localStorage=dark/系统light → %s'%(res['A'],res['B']))
    chk(res.get('A')=='light' and res.get('B')=='dark',
        '真渲染：浏览器记忆优先于系统偏好（正反两形态）')
except Exception as e:
    chk(False,'主题记忆真渲染可用（异常：%s）'%e)

# ---- 4. 零外部请求（UniWRT "no web fonts, CDNs, analytics or update checks"）----
EXT=[]
for p,s in list(zip(PAGES,SRC))+[('ztjm.js',JS),('cascade.css',CSS)]:
    for m in re.findall(r'https?://[^\s\'"<>)]+',s):
        if m!='http://www.w3.org/2000/svg': EXT.append((os.path.basename(p),m))
chk(not EXT,'页面/CSS/JS 零外部 URL（仅 SVG 命名空间常量）：%s'%(EXT or '无'))
# R439：允许内联 data:image/svg+xml（彩色图标零请求），仍禁 http(s) 外链 / 相对路径图片 / @import
urls=re.findall(r'url\(\s*["\']?([^"\')]+)',CSS)
chk(all(u.startswith('data:image/svg+xml') for u in urls) and '@import' not in CSS,
    'CSS 仅内联 data: SVG（无 webfont/远程壁纸）（内联 SVG 允许，外链图片禁止）')
TG=re.findall(r'''(?:fetch\(|x\.open\(['"]GET['"],|x\.open\(['"]POST['"],)\s*([^,)\s]+)''',JS)
BAD=[t for t in TG if not (t.startswith("'/") or t.startswith('"/') or t in ('base',"'u'",'u'))]
chk(not BAD,'JS 请求目标均为本机路径或本机路径变量（/cgi-bin、/ubus、base、候选变量 u）：%s'%(BAD or '无外链'))
chk('13 段' in INS and 'data-k' in rd('package/ztjm-theme-ap/files/www/luci-static/ztjm/ap.htm'),
    '13 段本机真值契约与 data-k 落点仍在（不照搬 ubus/rpcd ACL）')

# ---- 5. 不变量与不照搬项 ----
for pkg in ['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']:
    mk=rd('package/%s/Makefile'%pkg)
    chk('DEPENDS:=' not in mk and 'PKG_ARCH:=all' in mk,'%s 零运行期包依赖 / noarch'%pkg)
chk(JS.count('setInterval(')==1 and 'inflight' in JS and 'sigCache' in JS
    and "window.addEventListener('focus'" in JS,'唯一心跳 / inflight / sigCache / focus 重读不破')
chk('DEPENDS:=' not in INS,'安装器不装其它包')
chk('standalone' not in INS and 'keep.d' not in INS,
    '安装器不做 standalone / keep.d（包注册是现行口径，不脱离包数据库）')
for k in ['standalone','/etc/config/uniwrt','不照搬','ubus','--allow-untrusted','Attended Sysupgrade']:
    chk(k in DOC,'R415 文档含逐条核验/不照搬边界：%s'%k)

# ---- 6. 全仓消歧 ----
chk('## R415 补记' in LG,'唯一日志含 R415 补记')
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('现行总纲',TOT),('完整历轮',HIST),('台账',LED),('R408 口径',R408)]:
    chk('R415' in s,'%s 同步 R415 口径'%nm)
chk('verify-r415-uniwrt-parity.sh' in LC and '== 124.' in LC,'第 124 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R415 复核通过：UniWRT 逐条核验 / 版本化资源实桩 / --status 只读 / 主题记忆真渲染 / 零外部请求 / 不变量 / 全仓消歧')
PY
