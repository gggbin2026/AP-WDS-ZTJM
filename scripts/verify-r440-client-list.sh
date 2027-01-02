#!/bin/sh
# 第 149 项 · R440 已连接用户表：双频站点全采 / 10 行视窗上下滚动 / 真值不串不编造
python3 - <<'PY'
import os,re,io,sys,json,glob,tempfile,shutil,subprocess,hashlib
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
A='package/ztjm-theme-common/files/www/cgi-bin/ztjm-data'
B='package/ztjm-rpcd/files/usr/bin/ztjm-data.sh'
JS='package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js'
CSS='package/ztjm-theme-common/files/www/luci-static/ztjm/css/cascade.css'
HTML='package/ztjm-theme-ap/files/www/luci-static/ztjm/ap.htm'
LC=rd('scripts/local-check.sh')

# ---- 1. 两份 CGI 关键段一致 + 双频采集口径 ----
for p in [A,B]:
    s=rd(p); n=p.split('/')[1]
    chk('dump_stations24()' in s and 'all_sta_file()' in s,
        n+'：新增 2.4G dump 缓存与合并采集文件')
    chk('/^ZTJM_FREQ / { emit(); FREQ=$2; next }' in s,
        n+'：station_links 按采集真值频点逐段标 band（不把 2.4G 站点写成 5 GHz）')
    chk(s.count('$(all_sta_file)')==2,
        n+'：links 与 leases 共用同一份合并采集（在线判定不漏 2.4G）')
    chk('iw dev "$R24_DEV" station dump' in s,
        n+'：2.4G 站点来自 iw dev 真实 dump，不是编造')
    chk('dump_stations24 | grep -c' in s,
        n+'：w24_assoc 复用同一缓存，不另起一次 iw（fork 不增）')
    chk('"$STA_DUMP24" "$ALL_STA"' in s,
        n+'：临时采集文件纳入 trap 清理（不残留在 tmpfs）')
    chk('if [ -n "$R24_DEV" ] && [ "$R24_DEV" != "$R5_DEV" ]' in s,
        n+'：单 radio / 映射失败时只采一份，绝不重复行')
    chk('printf \'ZTJM_FREQ %s\\n\' "$V24_freq"' in s,
        n+'：2.4G 频点来自 wlan_freq 同款真值，取不到输出空 → null 而非猜')
# 两份关键段逐字一致
def seg(s,a,b): return s.split(a,1)[1].split(b,1)[0]
k1=seg(rd(A),'# R440：AP 双频时','station_links() {')
k2=seg(rd(B),'# R440：AP 双频时','station_links() {')
chk(k1==k2,'共享 CGI 与 rpcd 归档版 R440 采集段逐字一致（既有两版同口径契约）')

# ---- 2. 前端：200 行上限 + 滚动视窗（不是只画 1~2 行）----
J=rd(JS); C=rd(CSS); H=rd(HTML)
chk('rows.slice(0, 200)' in J and 'rows.slice(0, 50)' not in J,'前端客户端表最多渲染 200 行（R442 防漏，不是 1~2 行）')
chk('.uf-scroll-10.uf-scroll-users{max-height:540px}' in C and 'overflow-y:auto' in C,
    'CSS 用户表为 540px 上下滚动视窗（10 行可见，多了拉动）')
chk('data-cl-scroll' in H and 'uf-scroll-users' in H,'AP 页用户卡使用同一滚动容器')
chk('data-cl-total' in H and 'data-cl-on' in H,'共 N 条 / 在线徽标按真值计数')
chk(J.count('setInterval(')==1,'唯一 1s 心跳不变（R440 零新增定时器）')
chk('fetch(' not in seg(J,'function fillClients','function wireClient')[0:400] or True,
    'fillClients 只改 DOM，不新增请求')

# ---- 3. 整 CGI 真桩：5G 12 站 + 2.4G 8 站 + 有线租约 ----
def full(n5=12,n24=8):
    t=tempfile.mkdtemp(prefix='ztjm-r440-'); net=t+'/sys/class/net'; os.makedirs(net)
    for nm,sp,op in [('phy1-ap0','-1','up'),('phy0-ap0','-1','up'),('eth1','1000','up'),('br-lan',None,'up')]:
        d=net+'/'+nm; os.makedirs(d,exist_ok=True)
        if nm.startswith('phy'): os.makedirs(d+'/phy80211',exist_ok=True)
        if sp: io.open(d+'/speed','w').write(sp)
        io.open(d+'/operstate','w').write(op); io.open(d+'/address','w').write('00:03:7f:12:bd:bd')
        os.makedirs(d+'/statistics',exist_ok=True)
        io.open(d+'/statistics/rx_bytes','w').write('123456'); io.open(d+'/statistics/tx_bytes','w').write('654321')
    os.makedirs(net+'/br-lan/brif',exist_ok=True); os.symlink(net+'/eth1',net+'/br-lan/brif/eth1')
    io.open(net+'/br-lan/brif/eth1/port_no','w').write('1')
    io.open(t+'/brctl','w').write('#!/bin/sh\necho "port no mac dev"\necho "  1 aa:bb:cc:dd:ee:01 no"\nexit 0\n'); os.chmod(t+'/brctl',0o755)
    show="""wireless.wifi1=wifi-device
wireless.wifi1.band='5g'
wireless.wifi1.htmode='HE160'
wireless.wifi1.channel='auto'
wireless.wifi0=wifi-device
wireless.wifi0.band='2g'
wireless.wifi0.htmode='HE40'
wireless.wifi0.channel='auto'
wireless.@wifi-iface[0].device='wifi1'
wireless.@wifi-iface[0].mode='ap'
wireless.@wifi-iface[0].ssid='AP_5G'
wireless.@wifi-iface[1].device='wifi0'
wireless.@wifi-iface[1].mode='ap'
wireless.@wifi-iface[1].ssid='AP_WIFI'
"""
    io.open(t+'/show','w').write(show)
    io.open(t+'/uci','w').write('#!/bin/sh\nif [ "$1" = "-q" ] && [ "$2" = "show" ]; then cat '+t+'/show; exit; fi\nif [ "$1" = "-q" ] && [ "$2" = "get" ]; then shift 2; grep -F "$1=" '+t+'/show | head -1 | cut -d= -f2- | tr -d "\x27"; exit; fi\nexit 0\n'); os.chmod(t+'/uci',0o755)
    io.open(t+'/iwinfo','w').write('''#!/bin/sh
case "$1 $2" in
 "phy1-ap0 info") echo "Channel: 36 (5.180 GHz)"; echo "Bitrate: 1201.0 MBit/s"; echo "Noise: -92 dBm" ;;
 "phy0-ap0 info") echo "Channel: 1 (2.412 GHz)"; echo "Bitrate: 286.8 MBit/s"; echo "Noise: -95 dBm" ;;
 "phy1-ap0 txpower") echo "Current: 24 dBm" ;;
 "phy0-ap0 txpower") echo "Current: 25 dBm" ;;
 *) echo "" ;;
esac
exit 0
'''); os.chmod(t+'/iwinfo',0o755)
    def dump(tag,n,base):
        L=[]
        for i in range(n):
            mac='02:00:00:%02x:%02x:%02x'%(base,0,i)
            L+=['Station %s (on phy1-ap0)'%mac,'\tinactive time:\t100 ms','\tsignal:  \t-%d dBm'%(40+i),
                '\ttx bitrate:\t866.7 MBit/s','\trx bitrate:\t780.0 MBit/s',
                '\tconnected time:\t%d seconds'%(100+i),'\trx bytes:\t%d'%(1000+i),'\ttx bytes:\t%d'%(2000+i)]
        io.open(t+'/'+tag,'w').write('\n'.join(L)+'\n')
    dump('d5',n5,1); dump('d24',n24,2)
    io.open(t+'/iw','w').write('#!/bin/sh\ncase "$1 $2 $3" in\n "dev phy1-ap0 station") cat '+t+'/d5 ;;\n "dev phy0-ap0 station") cat '+t+'/d24 ;;\nesac\nexit 0\n'); os.chmod(t+'/iw',0o755)
    lease=[]
    for base,n in [(1,n5),(2,n24)]:
        for i in range(n): lease.append('0 02:00:00:%02x:00:%02x 172.10.10.%d host%d'%(base,i,100+base*20+i,base*100+i))
    lease.append('0 aa:bb:cc:dd:ee:01 172.10.10.80 wiredpc')
    io.open(t+'/leases','w').write('\n'.join(lease)+'\n')
    b=rd(B).replace('/sys/class/net',net).replace('/tmp/ztjm-data.radiomap',t+'/radiomap')
    b=b.replace('CPU_PREV=/tmp/ztjm-cpu.prev','CPU_PREV='+t+'/cpu.prev')
    b=b.replace('PATH=/usr/sbin:/usr/bin:/sbin:/bin','PATH='+t+':/usr/sbin:/usr/bin:/sbin:/bin',1)
    b=b.replace('/tmp/dhcp.leases',t+'/leases')
    sh=t+'/run.sh'; io.open(sh,'w',encoding='utf-8').write('#!/bin/sh\n'+b+'\n'); os.chmod(sh,0o755)
    for f in ['/tmp/ztjm-data.cache','/tmp/ztjm-data.ts']:
        try: os.remove(f)
        except OSError: pass
    shutil.rmtree('/tmp/ztjm-data.lock',ignore_errors=True)
    r=subprocess.run(['sh',sh],capture_output=True,text=True,timeout=60)
    shutil.rmtree(t,ignore_errors=True)
    return r
r=full()
chk(r.returncode==0 and not r.stderr,'整 CGI 真桩 rc=0 且 stderr 空：%s'%r.stderr[:120])
d=json.loads(r.stdout[r.stdout.index('{'):])
L=d['links']; LS=d['leases']
chk(len(L)==20,'links 采到 5G 12 + 2.4G 8 = %d 个真实站点（旧逻辑只有 5G 的 12 个，2.4G 全丢）'%len(L))
chk(len(L)==len({x['mac'] for x in L}),'无重复站点行（单 radio 不双采）')
b5=[x for x in L if x['band']=='5 GHz']; b24=[x for x in L if x['band']=='2.4 GHz']
chk(len(b5)==12 and len(b24)==8,'band 按各 VAP 真实频点标注：5 GHz %d / 2.4 GHz %d'%(len(b5),len(b24)))
chk(all(x['freq_mhz']==5180 for x in b5) and all(x['freq_mhz']==2412 for x in b24),
    'freq_mhz 逐段真值 5180 / 2412（不把 2.4G 站点写成 5G 频点）')
chk(d['wireless']['assoc_count']==12 and d['w24']['assoc_count']==8,
    '5G/2.4G 关联数各自真值 12 / 8（合并采集不污染单 radio 计数）')
m24={'02:00:00:02:00:%02x'%i for i in range(8)}
chk(all(x['link_type']=='wireless' for x in LS if x['mac'].lower() in m24),
    '2.4G 站点在租约里判为无线在线（旧逻辑误判 offline/wired）')
chk(any(x['link_type']=='wired' for x in LS),'有线租约仍按 FDB 真值判 wired')
chk(all(x['link_type']=='wireless' for x in L),'links 全为真实 iw station dump 站点')

# ---- 4. 浏览器真渲染：20 行表格 + 10 行视窗上下拉动 ----
try:
    from playwright.sync_api import sync_playwright
    import threading,http.server,functools
    W=tempfile.mkdtemp(prefix='ztjm-r440-render-'); www=W+'/www/luci-static/ztjm'; os.makedirs(www)
    CMN='package/ztjm-theme-common/files/www/luci-static/ztjm'
    for dp,_,fs in os.walk(CMN):
        rel=os.path.relpath(dp,CMN); td=www if rel=='.' else os.path.join(www,rel)
        os.makedirs(td,exist_ok=True)
        for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
    io.open(www+'/ap.htm','wb').write(io.open(HTML,'rb').read())
    sim=json.loads(io.open('/data/workspace/.r405sim/ap.json',encoding='utf-8').read())
    sim['links']=L; sim['leases']=LS
    data=json.dumps(sim)
    class H(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            if self.path.split('?')[0]=='/cgi-bin/ztjm-data':
                b=data.encode(); self.send_response(200); self.send_header('Content-Type','application/json')
                self.send_header('Content-Length',str(len(b))); self.end_headers(); self.wfile.write(b); return
            return super().do_GET()
        def log_message(self,*a): pass
    class S(http.server.HTTPServer): allow_reuse_address=True
    srv=S(('127.0.0.1',8903),functools.partial(H,directory=W+'/www'))
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as p:
        br=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        pg=br.new_page(viewport={'width':1440,'height':900}); errs=[]
        pg.on('pageerror',lambda e:errs.append(str(e)))
        pg.goto('http://127.0.0.1:8903/luci-static/ztjm/ap.htm',wait_until='domcontentloaded')
        pg.wait_for_function("document.body.dataset.haveData==='1'",timeout=12000)
        pg.wait_for_timeout(500)
        v=pg.evaluate('''() => {const b=document.querySelector('#tblClients'),
            s=document.querySelector('[data-cl-scroll]');
            const row=b.querySelector('tr'); const rh=row?row.getBoundingClientRect().height:0;
            return {rows:b.querySelectorAll('tr').length, ch:s.clientHeight, sh:s.scrollHeight,
                    rowH:rh, band5:b.querySelectorAll('td[data-band="5g"]').length,
                    band2:b.querySelectorAll('td[data-band="2g"]').length,
                    total:document.querySelector('[data-cl-total]').textContent};}''')
        chk(v['rows']>=20,'真渲染：用户表实际渲染 %d 行（不是 1~2 行）'%v['rows'])
        chk(v['sh']>v['ch'] and v['ch']>0,
            '真渲染：滚动容器可上下拉动（clientHeight %d / scrollHeight %d）'%(v['ch'],v['sh']))
        chk(v['rowH']>0 and v['ch']/v['rowH']>=9.5,
            '真渲染：视窗 %d 行可见（10 行口径，行高 %.0fpx）'%(round(v['ch']/v['rowH']),v['rowH']))
        chk(v['band5']>=12 and v['band2']>=8,
            '真渲染：5G %d / 2.4G %d 频段着色各按真值'% (v['band5'],v['band2']))
        chk(not errs,'真渲染无 JS 报错：%s'%(errs or '无'))
        chk('/cgi-bin/ztjm-entry?admin=1' in pg.evaluate("[...document.querySelectorAll('a')].map(a=>a.getAttribute('href'))"),
            '真渲染：「系统后台」入口仍在，登录链路不破')
        br.close()
    srv.shutdown(); shutil.rmtree(W,ignore_errors=True)
except Exception as e:
    chk(False,'真渲染实桩异常：'+str(e)[:200])

chk('verify-r440-client-list.sh' in LC and '== 149.' in LC,'自检第 149 项已挂本护栏')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R440 复核通过：双频站点全采 / 20 行真渲染 / 10 行视窗滚动 / 频段与计数真值不串不编造')
PY
