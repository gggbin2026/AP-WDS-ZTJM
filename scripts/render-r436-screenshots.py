#!/usr/bin/env python3
# R436 · 界面互通效果图：现行页面 + 现行 CSS/JS + 13 段模拟真值，浏览器真渲染全页截图
# 零外部资源、零网络；仅用于出图与护栏复现。
import io, os, re, shutil, threading, http.server, functools, json
from playwright.sync_api import sync_playwright
from PIL import Image, ImageDraw, ImageFont

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(R, 'docs', 'screenshots')
SIM = '/data/workspace/.r405sim'
FW = '/data/workspace/OPENWRT6.18NSS-RAX3000Q-VS010/nwrt/files'
W = '/tmp/ztjm-r436-render'
PORT = 8861
FONT = '/usr/share/fonts/truetype/wqy/wqy-microhei.ttc'

def merge(src, www):
    for dp, _, fs in os.walk(src):
        rel = os.path.relpath(dp, src)
        td = www if rel == '.' else os.path.join(www, rel)
        os.makedirs(td, exist_ok=True)
        for f in fs:
            io.open(os.path.join(td, f), 'wb').write(io.open(os.path.join(dp, f), 'rb').read())

def serve(data):
    class H(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            p = self.path.split('?')[0]
            if p == '/cgi-bin/ztjm-data':
                b = data.encode(); self.send_response(200)
                self.send_header('Content-Type', 'application/json')
                self.send_header('Content-Length', str(len(b))); self.end_headers(); self.wfile.write(b); return
            if p == '/luci-static/bootstrap/cascade.css':
                b = '/* R436 stub: 官方 bootstrap 底资源，真机由 luci-theme-bootstrap 提供 */\n'.encode()
                self.send_response(200); self.send_header('Content-Length', str(len(b))); self.end_headers(); self.wfile.write(b); return
            return super().do_GET()
        def log_message(self, *a): pass
    class S(http.server.HTTPServer):
        allow_reuse_address = True
    srv = S(('127.0.0.1', PORT), functools.partial(H, directory=W + '/www'))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv

SHOTS = [
    ('R436-AP界面-深色.png',      'ztjm-theme-ap',         'ap.htm',  'ap.json',         'dark'),
    ('R436-WDS主界面-深色.png',  'ztjm-theme-wds-master', 'wds.htm', 'wds-master.json', 'dark'),
    ('R436-WDS客界面-深色.png',  'ztjm-theme-wds-client', 'wds.htm', 'wds-client.json', 'dark'),
    ('R436-AP界面-浅色.png',     'ztjm-theme-ap',         'ap.htm',  'ap.json',         'light'),
]

def backend_page():
    """真系统后台（固件 UBNT 皮）互通导航示意：CSS 取自固件仓，导航条取自固件仓 overview.htm"""
    src = io.open(FW + '/usr/lib/lua/luci/view/admin_nwrt/overview.htm', encoding='utf-8').read()
    nav = src.split('<nav class="nw-nav"', 1)[1].split('</nav>', 1)[0]
    nav = '<nav class="nw-nav"' + nav + '</nav>'
    nav = re.sub(r'href="<%=nwdsp\.build_url\([^%]*\)%>"', 'href="/cgi-bin/luci/"', nav)
    nav = nav.replace('<%=nwdsp.build_url(\'admin\')%>', '/cgi-bin/luci/')
    nav = nav.replace('href="/"', 'href="/cgi-bin/ztjm-entry"')
    nav = nav.replace('</nav>', '<a class="nw-nav-a" href="/cgi-bin/luci/admin/system/flash">⬆ 系统更新</a></nav>')
    nav = nav.replace('<%=nwname%>', 'WDS 网桥').replace('<%=nmode%>', 'WDS 主')
    nav = re.sub(r'<%.*?%>', '', nav, flags=re.S)
    nav = nav.replace('aria-label="', 'aria-label="')
    return '''<!DOCTYPE html><html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>R439 · 真系统后台（OpenWrt LuCI · 仿 UBNT 皮 + 彩色菜单图标 + 侧栏毛玻璃）</title>
<link rel="stylesheet" href="/luci-static/ubnt/cascade.css">
<link rel="stylesheet" href="/luci-static/ubnt/main.css">
<link rel="stylesheet" href="/luci-static/ztjm/ztjm-menu-icons.css">
<style>
 body{margin:0;padding:0}
 .r436-wrap{display:flex;min-height:100vh}
 /* R439：真后台左侧菜单统一毛玻璃（固件仓 ubnt 皮由接线主件追加同款覆盖层） */
 .r436-menu{width:230px;flex:0 0 230px;background:rgba(28,34,44,.72);
   border-right:1px solid rgba(255,255,255,.14);padding:22px 0;
   -webkit-backdrop-filter:blur(10px);backdrop-filter:blur(10px);
   box-shadow:inset 1px 0 0 rgba(255,255,255,.06)}
 .r436-menu h2{font-size:13px;color:var(--ubnt-mut);margin:0 0 14px;padding:0 22px;font-weight:600}
 .r436-menu a{display:block;padding:10px 22px;color:var(--ubnt-tx);text-decoration:none;font-size:14px;border-left:3px solid transparent}
 .r436-menu a:hover{background:var(--ubnt-nav2)}
 .r436-menu a.is-on{background:var(--ubnt-nav2);border-left-color:var(--ubnt-brand);color:#fff}
 .r436-main{flex:1;padding:26px 32px}
 .r436-h{font-size:22px;font-weight:700;margin:6px 0 4px}
 .r436-sub{color:var(--ubnt-mut);font-size:13px;margin:0 0 22px}
 .r436-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:16px}
 .r436-card{background:var(--ubnt-card);border:1px solid var(--ubnt-line);border-radius:10px;padding:18px}
 .r436-card b{display:block;font-size:15px;margin-bottom:8px}
 .r436-card p{color:var(--ubnt-mut);font-size:13px;line-height:1.7;margin:0}
 .r436-card .ok{color:var(--ubnt-ok)}
 .nw-nav{margin:0}
</style></head><body>
''' + nav + '''
<div class="r436-wrap">
  <aside class="r436-menu">
    <h2>系统 / LuCI 菜单</h2>
    <a href="/cgi-bin/luci/admin/status/overview">仪表盘 · 概览</a>
    <a href="/cgi-bin/luci/admin/system/system">系统信息</a>
    <a href="/cgi-bin/luci/admin/network/network">有线网口</a>
    <a href="/cgi-bin/luci/admin/network/wireless">无线状态</a>
    <a href="/cgi-bin/luci/admin/services">服务</a>
    <a href="/cgi-bin/luci/admin/package-manager">软件包</a>
    <a href="/cgi-bin/luci/admin/system/flash">⬆ 系统更新（刷写固件）</a>
    <a href="/cgi-bin/luci/admin/logout">退出</a>
    <h2 style="margin-top:22px">ZTJM 运行界面</h2>
    <a class="is-on" href="/cgi-bin/ztjm-entry">↩ 返回仿 UBNT 模式界面</a>
  </aside>
  <main class="r436-main">
    <h1 class="r436-h">真系统后台 · OpenWrt LuCI</h1>
    <p class="r436-sub">仿 UBNT 皮（固件仓 ubnt 主题）· 一套 sysauth 登录 · 无独立静态面板</p>
    <div class="r436-grid">
      <div class="r436-card"><b>设置与保存</b><p>配置、保存、未保存提示全用 LuCI 原生能力；<span class="ok">不接 ZTJM 面板接口</span>。</p></div>
      <div class="r436-card"><b>双向互通</b><p>导航条「↩ 返回运行界面」回根入口；左侧菜单「↩ 返回仿 UBNT 模式界面」同落点。</p></div>
      <div class="r436-card"><b>系统更新 / 彩色菜单</b><p>「⬆ 系统更新」进 LuCI 原生备份/升级页，固件仓持续编译的 sysupgrade 固件走这里刷；左侧一项一色一图标，保留配置升级由 keep.d 带回。</p></div>
    </div>
  </main>
</div></body></html>'''

def main():
    os.makedirs(OUT, exist_ok=True)
    made = []
    with sync_playwright() as p:
        br = p.chromium.launch(executable_path='/usr/local/bin/chromium',
                               args=['--no-sandbox', '--disable-dev-shm-usage'])
        for name, pkg, page, jf, theme in SHOTS:
            shutil.rmtree(W, ignore_errors=True)
            www = W + '/www'; os.makedirs(www, exist_ok=True)
            merge(os.path.join(R, 'package/ztjm-theme-common/files/www'), www)
            merge(os.path.join(R, 'package', pkg, 'files/www'), www)
            data = io.open(os.path.join(SIM, jf), encoding='utf-8').read()
            srv = serve(data)
            ctx = br.new_context(viewport={'width': 1440, 'height': 900},
                                 device_scale_factor=1, color_scheme=theme)
            ctx.add_init_script("try{localStorage.setItem('ztjm-theme','%s')}catch(e){}" % theme)
            pg = ctx.new_page()
            errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
            pg.goto('http://127.0.0.1:%d/luci-static/ztjm/%s' % (PORT, page), wait_until='domcontentloaded')
            try: pg.wait_for_function("document.body.dataset.haveData==='1'", timeout=12000)
            except Exception: pass
            pg.wait_for_timeout(700)
            pg.screenshot(path=os.path.join(OUT, name), full_page=True)
            print('%s  theme=%s cards=%d errs=%s' % (name, theme, pg.evaluate("document.querySelectorAll('.uf-card').length"), errs or '无'))
            made.append((name, 'AP/WDS 模式界面 · %s' % ('深色' if theme == 'dark' else '浅色')))
            ctx.close(); srv.shutdown(); srv.server_close()

        # 登录界面（未登录形态，必弹）
        shutil.rmtree(W, ignore_errors=True); www = W + '/www'; os.makedirs(www, exist_ok=True)
        merge(os.path.join(R, 'package/ztjm-theme-common/files/www'), www)
        srv = serve('{}')
        ctx = br.new_context(viewport={'width': 1440, 'height': 900}, color_scheme='dark')
        pg = ctx.new_page()
        pg.goto('http://127.0.0.1:%d/luci-static/ztjm/login.htm' % PORT, wait_until='load')
        pg.wait_for_timeout(400)
        pg.screenshot(path=os.path.join(OUT, 'R436-登录界面-深色.png'), full_page=True)
        print('R436-登录界面-深色.png  form=%s' % pg.evaluate("!!document.querySelector('#ztjm-login-form')"))
        made.append(('R436-登录界面-深色.png', '点「系统后台」必弹的 LuCI 标准登录界面'))
        ctx.close(); srv.shutdown(); srv.server_close()

        # 真系统后台（固件 UBNT 皮）互通导航
        shutil.rmtree(W, ignore_errors=True); www = W + '/www'; os.makedirs(www, exist_ok=True)
        merge(FW + '/www/luci-static/ubnt', www + '/luci-static/ubnt')
        merge(os.path.join(R, 'package/ztjm-suite/files/www/luci-static/ztjm'), www + '/luci-static/ztjm')
        io.open(www + '/backend.html', 'w', encoding='utf-8').write(backend_page())
        srv = serve('{}')
        ctx = br.new_context(viewport={'width': 1440, 'height': 900}, color_scheme='dark')
        pg = ctx.new_page()
        pg.goto('http://127.0.0.1:%d/backend.html' % PORT, wait_until='load')
        pg.wait_for_timeout(500)
        pg.screenshot(path=os.path.join(OUT, 'R436-真系统后台-UBNT皮与互通菜单.png'), full_page=True)
        colors=pg.evaluate("[...document.querySelectorAll('.r436-menu a')].map(a=>getComputedStyle(a,'::before').backgroundColor)")
        print('R436-真系统后台-UBNT皮与互通菜单.png  nav=%s 图标色=%d 种'%(pg.evaluate("document.querySelectorAll('.nw-nav-a').length"),len(set(colors))))
        assert len(set(colors))>=6, '左侧菜单彩色图标未生效'
        made.append(('R436-真系统后台-UBNT皮与互通菜单.png', '真 LuCI 后台套皮 + 回模式界面菜单'))
        ctx.close(); srv.shutdown(); srv.server_close()
        br.close()
    shutil.rmtree(W, ignore_errors=True)

    # 总览拼图
    cols, cellw, cellh, pad, cap = 3, 480, 300, 18, 40
    rows = (len(made) + cols - 1) // cols
    Wc, Hc = cols * (cellw + pad) + pad, rows * (cellh + cap + pad) + pad + 78
    canvas = Image.new('RGB', (Wc, Hc), '#0e1520')
    d = ImageDraw.Draw(canvas)
    f = ImageFont.truetype(FONT, 20); fs = ImageFont.truetype(FONT, 14); fl = ImageFont.truetype(FONT, 17)
    d.text((pad, 8), 'R436 · 界面互通与主题可用性总览', font=f, fill='#e8eef7')
    for i, (name, caption) in enumerate(made):
        im = Image.open(os.path.join(OUT, name)).convert('RGB')
        im.thumbnail((cellw, cellh))
        x = pad + (i % cols) * (cellw + pad); y = 42 + (i // cols) * (cellh + cap + pad)
        canvas.paste(im, (x, y))
        d.text((x, y + cellh + 6), '%s ｜ %s' % (name.replace('.png', '').replace('R436-', ''), caption),
               font=fs, fill='#8fa3bd')
    flow = '输 IP → 该模式界面 →「系统后台」登录闸 → 真 LuCI 后台（UBNT 皮）→「↩ 返回仿 UBNT 模式界面」→ 根入口'
    d.text((pad, Hc - 52), flow, font=fl, fill='#3ddc97')
    d.text((pad, Hc - 26), '零 admin 独立面板 / 一套 sysauth / 深浅色双主题 / 双向菜单', font=fs, fill='#8fa3bd')
    canvas.save(os.path.join(OUT, 'R436-界面互通总览.png'))
    print('R436-界面互通总览.png  已出图，共 %d 张' % (len(made) + 1))
    json.dump([n for n, _ in made] + ['R436-界面互通总览.png'],
              io.open('/tmp/r436-shots.json', 'w'), ensure_ascii=False)

if __name__ == '__main__':
    main()
