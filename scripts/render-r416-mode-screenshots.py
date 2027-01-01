#!/usr/bin/env python3
# R416 · 三模式效果图（含两态网口图标）：现行页面 + 现行 CSS/JS + 13 段模拟真值，浏览器真渲染全页截图
# 零外部资源、零网络、零新增请求；仅用于出图与护栏复现。
import io, os, sys, shutil, threading, http.server, functools
from playwright.sync_api import sync_playwright

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(R, 'docs', 'screenshots')
SIM = '/data/workspace/.r405sim'
W = '/tmp/ztjm-r416-render'
PORT = 8861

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
            if p.startswith('/cgi-bin/luci/admin/'):
                self.send_response(404); self.send_header('Content-Length', '0'); self.end_headers(); return
            if p == '/cgi-bin/ztjm-role':
                b = b'{"ok":false}'; self.send_response(200)
                self.send_header('Content-Length', str(len(b))); self.end_headers(); self.wfile.write(b); return
            return super().do_GET()
        def log_message(self, *a): pass
    class S(http.server.HTTPServer):
        allow_reuse_address = True
    srv = S(('127.0.0.1', PORT), functools.partial(H, directory=W + '/www'))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv

# R416 网口卡新增两态内联 SVG 图标（up=水晶头+网线 / down=空网口座），
# 本脚本重渲染现行源码出「三模式」三张，系统后台图沿用 R414 四界面段。
SHOTS = [
    ('R416-AP界面-深色.png',        'ztjm-theme-ap',         'ap.htm',     'ap.json'),
    ('R416-WDS主界面-深色.png',    'ztjm-theme-wds-master', 'wds.htm',    'wds-master.json'),
    ('R416-WDS客界面-深色.png',    'ztjm-theme-wds-client', 'wds.htm',    'wds-client.json'),
]

def main():
    os.makedirs(OUT, exist_ok=True)
    with sync_playwright() as p:
        br = p.chromium.launch(executable_path='/usr/local/bin/chromium',
                               args=['--no-sandbox', '--disable-dev-shm-usage'])
        for name, pkg, page, jf in SHOTS:
            shutil.rmtree(W, ignore_errors=True)
            www = W + '/www'; os.makedirs(www, exist_ok=True)
            merge(os.path.join(R, 'package/ztjm-theme-common/files/www'), www)
            merge(os.path.join(R, 'package', pkg, 'files/www'), www)
            data = io.open(os.path.join(SIM, jf), encoding='utf-8').read()
            srv = serve(data)
            ctx = br.new_context(viewport={'width': 1440, 'height': 900},
                                 device_scale_factor=1, color_scheme='dark')
            ctx.add_init_script("try{localStorage.setItem('ztjm-theme','dark')}catch(e){}")
            ctx.add_cookies([{'name': 'sysauth_http', 'value': 'demo', 'domain': '127.0.0.1', 'path': '/'}])
            pg = ctx.new_page()
            errs = []
            pg.on('pageerror', lambda e: errs.append(str(e)))
            pg.goto('http://127.0.0.1:%d/luci-static/ztjm/%s' % (PORT, page), wait_until='domcontentloaded')
            try:
                pg.wait_for_function("document.body.dataset.haveData==='1'", timeout=12000)
            except Exception:
                pass
            pg.wait_for_timeout(700)
            bg = pg.evaluate("getComputedStyle(document.body).backgroundImage")
            iv = pg.evaluate("document.querySelectorAll('.uf-card').length")
            pg.screenshot(path=os.path.join(OUT, name), full_page=True)
            print('%s  cards=%d  body-bg-image=%s  pageerror=%s' % (name, iv, bg, errs or '无'))
            ctx.close(); srv.shutdown(); srv.server_close()
        br.close()
    shutil.rmtree(W, ignore_errors=True)

if __name__ == '__main__':
    main()
