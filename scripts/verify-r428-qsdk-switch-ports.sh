#!/bin/sh
# 第 137 项：R428 —— 5.4 QSDK 单 netdev 网口定案 / ports 段四形态真桩 / 真渲染两态图标 / 零越界
python3 - <<'PY'
import os,sys,io,re,json,tempfile,shutil,subprocess,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
C='package/ztjm-theme-common/files/www/cgi-bin/ztjm-data'; CGI=rd(C)
JS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')
DOC=rd('firmware-integration/R428-54QSDK单netdev网口定案.md')
LOG=rd('修改日志.md'); RM=rd('README.md'); TOT=rd('docs/三包分模式架构-现行口径.md')
LED=rd('scripts/patch-ledger.json'); GN=rd('scripts/gen-release-notes.sh'); LC=rd('scripts/local-check.sh')

# ---- 1. 静态：触发条件、真值源、不变量 ----
for k in ['switch_ports_rows()','/etc/ztjm/switch-ports.status','PL_N="$(printf',
          'case "$PL_ONE" in \'\'|eth[0-9]*)','if [ -n "$SW_ROWS" ]; then',
          'if (++c>=8) exit','sp="null"; else sp=sp+0','op="unknown"']:
    chk(k in CGI,'CGI 含 R428 兼容段：%s'%k)
chk(CGI.count('uci -q show wireless')==1 and 'uci set ' not in CGI and 'wifi reload' not in CGI,
    'CGI 仍只读 uci，无写配置 / 无起 VAP')
chk('rows.forEach(function (r)' in JS and 'sigOf(rows)' in JS
    and "r.operstate === 'down'" in JS,'前端按 rows 全渲染、down 口不出局、签名仍整行真值')
chk(JS.count('setInterval(')==1 and 'PORT_SOCKET' in JS and 'PORT_PLUG' in JS,
    '唯一 1s 心跳 / R416 两态 SVG 仍在')
for pkg in ['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']:
    mk=rd('package/%s/Makefile'%pkg)
    chk('DEPENDS:=' not in mk and 'PKG_ARCH:=all' in mk,'%s 零运行期包依赖 / noarch'%pkg)
chk(len([f for f in os.popen('find package/ztjm-theme-common/files -type f').read().split()])==12,
    '共享包仍 12 文件（R437 增系统更新视图+图标 CSS 2 文件）')
chk('V24_if="$R24_DEV"' in CGI and 'R424 · SDK 选取单链收敛' in rd('.github/workflows/release.yml'),
    'R424 口径修正 / 编译链单链 未被回退')

# ---- 2. 四形态真桩：截取 ports 段（含 port_list / switch_ports_rows）真跑 ----
start=CGI.index('# R304 / R372：只列"实际内网物理网口"真值')
end=CGI.index("printf '],'",start)
block=CGI[start:end]
jstr=CGI[CGI.index('jstr() {'):CGI.index('kv_s() {')]
def run(devs,brif,status=None):
    t=tempfile.mkdtemp(prefix='ztjm-r428-'); net=t+'/sys/class/net'; os.makedirs(net,exist_ok=True)
    for n,sp,op in devs:
        d=net+'/'+n; os.makedirs(d,exist_ok=True)
        if sp is not None: io.open(d+'/speed','w').write(str(sp))
        io.open(d+'/operstate','w').write(op); io.open(d+'/address','w').write('00:11:22:33:44:55')
    os.makedirs(net+'/br-lan/brif',exist_ok=True)
    for n in brif: os.symlink(net+'/'+n,net+'/br-lan/brif/'+n)
    st=t+'/status'
    if status is not None: io.open(st,'w',encoding='utf-8').write(status)
    b=block.replace('/sys/class/net',net).replace('/etc/ztjm/switch-ports.status',st)
    sp=t+'/p.sh'
    io.open(sp,'w',encoding='utf-8').write('#!/bin/sh\n'+jstr+"first=1\nprintf '{\"ports\":['\n"+b+"printf ']}'\n")
    os.chmod(sp,0o755)
    r=subprocess.run(['sh',sp],capture_output=True,text=True,timeout=60)
    shutil.rmtree(t,ignore_errors=True)
    try: return json.loads(r.stdout)['ports'],r.stderr
    except Exception as e: return None,(r.stdout+r.stderr+str(e))

q54=[('eth1',1000,'up'),('br-lan',None,'up'),('wan',-1,'down')]
st="lan1|up|1000|58:95:d8:13:28:2a\nlan2|down|-1|\nlan3|down|-1|\nlan4|down|-1|\n"
A,ea=run(q54,['eth1'],st)
chk(ea.strip()=='' or ea is None,'形态 A 真跑无 shell 错误')
chk(A is not None and len(A)==4,'A：5.4 QSDK 单 eth1 + 状态文件 → 4 个网口（实得 %s）'%(len(A) if A else 'None'))
if A:
    chk(A[0]=={'name':'lan1','speed_mbps':1000,'operstate':'up','mac':'58:95:d8:13:28:2a'},
        'A：插线口 name/up/1000/mac 逐字真值')
    chk([x['name'] for x in A[1:]]==['lan2','lan3','lan4']
        and all(x['operstate']=='down' and x['speed_mbps'] is None for x in A[1:]),
        'A：其余 3 口 down、speed null（不编造速率）')
B,eb=run(q54,['eth1'],None)
chk(B is not None and len(B)==1 and B[0]['name']=='eth1',
    'B：无状态文件 → 如实 1 口 eth1，绝不补 3 个假卡')
q618=[('lan1',-1,'down'),('lan2',-1,'down'),('lan3',-1,'down'),('lan4',-1,'down'),
      ('eth1',1000,'up'),('br-lan',None,'up')]
C,ec=run(q618,['lan1','lan2','lan3','lan4'],st)
chk(C is not None and sorted(x['name'] for x in C)==['lan1','lan2','lan3','lan4'],
    'C：6.18 DSA brif 四口 + 误放状态文件 → 仍走 brif 真值，状态文件不覆盖')
bad="lan1|up|-1|\nbad name|down|100|xx\nlan2|weird|abc|\n"+''.join('lan%d|down|-1|\n'%i for i in range(3,12))
D,ed=run(q54,['eth1'],bad)
chk(D is not None and len(D)==8 and D[0]['speed_mbps'] is None
    and D[1]['operstate']=='unknown' and D[1]['speed_mbps'] is None,
    'D：非法名跳过 / 负速归 null / 未知 operstate 归 unknown / 封顶 8 行')
chk(all('bad name'!=x['name'] for x in D),'D：非法行不进 ports')

# ---- 3. 真渲染：4 卡 1up3down + 两态 SVG + 唯一心跳 ----
try:
    from playwright.sync_api import sync_playwright
    W='/tmp/ztjm-r428-guard'; shutil.rmtree(W,ignore_errors=True); www=W+'/www'; os.makedirs(www,exist_ok=True)
    for d in ['package/ztjm-theme-common/files/www','package/ztjm-theme-ap/files/www']:
        for dp,_,fs in os.walk(d):
            rel=os.path.relpath(dp,d); td=www if rel=='.' else os.path.join(www,rel)
            os.makedirs(td,exist_ok=True)
            for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
    base=json.load(io.open('/data/workspace/.r405sim/ap.json',encoding='utf-8'))
    base['network']['ports']=A
    payload=json.dumps(base,ensure_ascii=False).encode()
    class S(http.server.HTTPServer): allow_reuse_address=True
    class H(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            p=self.path.split('?')[0]
            if p=='/cgi-bin/ztjm-data':
                self.send_response(200); self.send_header('Content-Type','application/json')
                self.send_header('Content-Length',str(len(payload))); self.end_headers(); self.wfile.write(payload); return
            if p.startswith('/cgi-bin/luci/admin/') or p=='/cgi-bin/ztjm-role':
                self.send_response(404 if 'luci' in p else 200)
                self.send_header('Content-Length','0'); self.end_headers(); return
            return super().do_GET()
        def log_message(self,*a): pass
    srv=S(('127.0.0.1',8863),functools.partial(H,directory=www))
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as pw:
        br=pw.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        ctx=br.new_context(viewport={'width':1440,'height':900},color_scheme='dark')
        ctx.add_init_script("try{localStorage.setItem('ztjm-theme','dark')}catch(e){};window.__iv=0;var _si=window.setInterval;window.setInterval=function(){window.__iv++;return _si.apply(window,arguments)};")
        ctx.add_cookies([{'name':'sysauth_http','value':'demo','domain':'127.0.0.1','path':'/'}])
        pg=ctx.new_page(); errs=[]; pg.on('pageerror',lambda e:errs.append(str(e)))
        pg.goto('http://127.0.0.1:8863/luci-static/ztjm/ap.htm',wait_until='domcontentloaded')
        pg.wait_for_function("document.body.dataset.haveData==='1'",timeout=15000)
        r=pg.evaluate("""(function(){var o=[];document.querySelectorAll('.port-card').forEach(function(c){var i=c.querySelector('.port-icon'),s=i&&i.querySelector('svg.port-svg');o.push({n:c.querySelector('.port-name')?c.querySelector('.port-name').textContent:null,st:i?i.getAttribute('data-state'):null,rects:s?s.querySelectorAll('rect').length:0,plug:s?s.innerHTML.indexOf('M24 45v10')>=0:false})});return {o:o,iv:window.__iv,bg:getComputedStyle(document.body).backgroundImage}})()""")
        ups=[x for x in r['o'] if x['st']=='up']; downs=[x for x in r['o'] if x['st']=='down']
        print('  [真渲染] 卡=%d up=%d down=%d / 心跳=%d / pageerror=%s'%(len(r['o']),len(ups),len(downs),r['iv'],errs or '无'))
        chk(len(r['o'])==4 and len(ups)==1 and len(downs)==3,'真渲染 4 卡 1 up / 3 down')
        chk([x['n'] for x in r['o']]==['lan1','lan2','lan3','lan4'],'卡片名与状态文件真值一致')
        chk(ups[0]['rects']==2 and ups[0]['plug'],'up 态：水晶头+网线两态 SVG')
        chk(all(x['rects']==1 and not x['plug'] for x in downs),'down 态：灰空网口座')
        chk(r['iv']==1 and not errs and r['bg']=='none','唯一 1s 心跳 / 无 JS 报错 / 纯色底薄壳')
        br.close()
    srv.shutdown()
except Exception as e:
    chk(False,'真渲染实桩执行异常：%s'%str(e)[:200])

# ---- 4. 意见单 / 全仓消歧 ----
for k in ['不是前端过滤','不是 R416 网口图标 bug','qca-ssdk','eth1','switch-ports.status',
          '不补假口','ssdk_sh','swconfig','请实机贴回','红线']:
    chk(k in DOC,'意见单含：%s'%k)
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('唯一日志',LOG),('现行总纲',TOT),('台账',LED),('完整历轮',HIST)]:
    chk('R428' in s,'%s 同步 R428 口径'%nm)
chk('verify-r428-qsdk-switch-ports.sh' in LC and '== 137.' in LC,'第 137 项已挂 local-check')

print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R428 复核通过：5.4 QSDK 单 netdev 定案 / 四形态真桩 / 4 卡两态真渲染 / 不补假口 / 零越界 / 全仓消歧')
PY
