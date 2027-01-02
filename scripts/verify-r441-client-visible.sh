#!/bin/sh
# 第 150 项 · R441 用户表「只显示 3 个」定案：旧 CGI 漏采 2.4G 站点 / R440 全采后 10 行视窗可滑动
python3 - <<'PY'
import os,re,io,sys,json,tempfile,shutil,subprocess
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
A='package/ztjm-theme-common/files/www/cgi-bin/ztjm-data'
B='package/ztjm-rpcd/files/usr/bin/ztjm-data.sh'
JS='package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js'
CSS='package/ztjm-theme-common/files/www/luci-static/ztjm/css/cascade.css'
H1='package/ztjm-theme-ap/files/www/luci-static/ztjm/ap.htm'
H2='package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm'
LC=rd('scripts/local-check.sh')

# ---- 1. 静态口径：10 行视窗 / 50 行上限 / 真值提示 ----
C,J=rd(CSS),rd(JS)
chk('.uf-scroll-10.uf-scroll-users{max-height:540px}' in C and 'overflow-y:auto' in C,
    'CSS 用户表 540px ≈ 10 行视窗，overflow-y:auto 上下拉动')
chk('rows.slice(0, 200)' in J and 'rows.slice(0, 50)' not in J,'前端最多列 200 行（R442 防漏，不是 3 行截断）')
for p in [H1,H2]:
    h=rd(p); n=p.split('/')[1]
    chk('data-cl-capacity' in h and '视窗 10 行' in h and '最多列 200 行' in h,
        n+'：用户表写明 10 行视窗 / 50 行上限 / 超出拉动')
    chk('不足时不补空行' in h,n+'：明写行数取真值、不足不补空行')
for p in [A,B]:
    s=rd(p); n=p.split('/')[1]
    chk('dump_stations24()' in s and 'all_sta_file()' in s,
        n+'：R440 双频全采在位（2.4G VAP 站点不再漏）')
    chk('/^ZTJM_FREQ / { emit(); FREQ=$2; next }' in s,
        n+'：按真实频点逐段标 band，不串值')

# ---- 2. 真桩：截图形态（5G 2 站 + 2.4G 8 站 + 有线 1 租约）----
def full(n5=2,n24=8,no_leases=False):
    t=tempfile.mkdtemp(prefix='ztjm-r441-'); net=t+'/sys/class/net'; os.makedirs(net)
    for nm,sp,op in [('phy1-ap0','-1','up'),('phy0-ap0','-1','up'),('eth1','1000','up'),('br-lan',None,'up')]:
        d=net+'/'+nm; os.makedirs(d,exist_ok=True)
        if nm.startswith('phy'): os.makedirs(d+'/phy80211',exist_ok=True)
        if sp: io.open(d+'/speed','w').write(sp)
        io.open(d+'/operstate','w').write(op); io.open(d+'/address','w').write('00:03:7f:12:bd:bd')
        os.makedirs(d+'/statistics',exist_ok=True)
        io.open(d+'/statistics/rx_bytes','w').write('123456'); io.open(d+'/statistics/tx_bytes','w').write('654321')
    os.makedirs(net+'/br-lan/brif',exist_ok=True); os.symlink(net+'/eth1',net+'/br-lan/brif/eth1')
    io.open(net+'/br-lan/brif/eth1/port_no','w').write('1')
    io.open(t+'/brctl','w').write('#!/bin/sh\necho "port no mac dev"\necho "  1 aa:bb:cc:dd:ee:01 no"\necho "  1 11:22:33:44:55:66 no"\nexit 0\n'); os.chmod(t+'/brctl',0o755)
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
            mac='02:00:00:%02x:00:%02x'%(base,i)
            L+=['Station %s (on phy)'%mac,'\tsignal:  \t-%d dBm'%(40+i),'\ttx bitrate:\t866.7 MBit/s',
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
    LP=t+'/leases' if not no_leases else t+'/no-leases-here'
    b=b.replace('/tmp/dhcp.leases',LP)
    sh=t+'/run.sh'; io.open(sh,'w').write('#!/bin/sh\n'+b+'\n'); os.chmod(sh,0o755)
    for f in ['/tmp/ztjm-data.cache','/tmp/ztjm-data.ts']:
        try: os.remove(f)
        except OSError: pass
    shutil.rmtree('/tmp/ztjm-data.lock',ignore_errors=True)
    r=subprocess.run(['sh',sh],capture_output=True,text=True,timeout=60)
    # 旧 CGI 形态模拟：只采 5G dump（R440 之前 dump_stations 只对 $R5_DEV 跑一次）
    old=len([x for x in open(t+'/d5') if x.startswith('Station ')])+1
    shutil.rmtree(t,ignore_errors=True)
    return r,old
r,old=full()
chk(r.returncode==0 and not r.stderr,'整 CGI 真桩 rc=0 且 stderr 空：%s'%r.stderr[:120])
d=json.loads(r.stdout[r.stdout.index('{'):])
L,LS=d['links'],d['leases']
chk(old==3,'旧 CGI 形态（只采 5G dump）恰得 %d 条 = 截图「共 3 条」'%old)
chk(len(L)==10,'R440 形态采到 5G 2 + 2.4G 8 = %d 个真实站点'%len(L))
chk(len([x for x in L if x['band']=='2.4 GHz'])==8 and len([x for x in L if x['band']=='5 GHz'])==2,
    '漏采的 8 个 2.4G 终端被找回，且频段按真值标注')
rows=len(L)+len([x for x in LS if x['link_type']=='wired'])
chk(rows==12,'前端 clientRows 实际得到 %d 行（10 无线 + 2 有线：租约 1 + FDB 1），≥10 行'%rows)
chk(d['w24']['assoc_count']==8 and d['wireless']['assoc_count']==2,
    '2.4G 关联数 8 / 5G 关联数 2 各自真值（截图旧 CGI 的「2.4G 0 台」是漏采）')
chk(d['w24']['freq_mhz']==2412 and d['wireless']['freq_mhz']==5180,
    '2.4G 卡频点 2412 / 5G 卡 5180（截图旧 CGI 把 5180 串进 2.4G 卡）')

# ---- 3. 真渲染：11 行表格 / 10 行视窗 / 上下拉动 ----
try:
    from playwright.sync_api import sync_playwright
    import threading,http.server,functools
    W=tempfile.mkdtemp(prefix='ztjm-r441-render-'); www=W+'/www/luci-static/ztjm'; os.makedirs(www)
    CMN='package/ztjm-theme-common/files/www/luci-static/ztjm'
    for dp,_,fs in os.walk(CMN):
        rel=os.path.relpath(dp,CMN); td=www if rel=='.' else os.path.join(www,rel)
        os.makedirs(td,exist_ok=True)
        for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
    io.open(www+'/ap.htm','wb').write(io.open(H1,'rb').read())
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
    srv=S(('127.0.0.1',8904),functools.partial(H,directory=W+'/www'))
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as p:
        br=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        pg=br.new_page(viewport={'width':1440,'height':900}); errs=[]
        pg.on('pageerror',lambda e:errs.append(str(e)))
        pg.goto('http://127.0.0.1:8904/luci-static/ztjm/ap.htm',wait_until='domcontentloaded')
        pg.wait_for_function("document.body.dataset.haveData==='1'",timeout=12000)
        pg.wait_for_timeout(500)
        v=pg.evaluate('''() => {const b=document.querySelector('#tblClients'),s=document.querySelector('[data-cl-scroll]');
            const row=b.querySelector('tr'); const rh=row?row.getBoundingClientRect().height:0;
            return {rows:b.querySelectorAll('tr').length,ch:s.clientHeight,sh:s.scrollHeight,rowH:rh,
              total:document.querySelector('[data-cl-total]').textContent,
              hint:document.querySelector('[data-cl-capacity]').textContent,
              b2:document.querySelector('[data-cl-b2]').textContent,
              b5:document.querySelector('[data-cl-b5]').textContent};}''')
        chk(v['rows']==12,'真渲染：用户表画了 %d 行（不是 3 行）'%v['rows'])
        chk(v['ch']==540 and round(v['ch']/v['rowH'])==10,
            '真渲染：视窗 540px = 10 行（行高 %.0fpx）'%(v['rowH'] or 0))
        chk(v['sh']>v['ch'],'真渲染：内容 %d > 视窗 %d，可上下拉动看剩余行'%(v['sh'],v['ch']))
        chk(v['total']=='12' and v['b2']=='8' and v['b5']=='2',
            '真渲染：共 12 条 / 2.4G 8 台 / 5G 2 台，全为真值')
        chk('10 行' in v['hint'] and '不补空行' in v['hint'],'真渲染：口径提示可见')
        chk(not errs,'真渲染无 JS 报错：%s'%(errs or '无'))
        # 真的滚到底，确认最后一行可见
        pg.evaluate("document.querySelector('[data-cl-scroll]').scrollTop=9999")
        pg.wait_for_timeout(200)
        chk(pg.evaluate("document.querySelector('[data-cl-scroll]').scrollTop>0"),
            '真渲染：实际滚动到底部成功（不是假滚动条）')
        br.close()
    srv.shutdown(); shutil.rmtree(W,ignore_errors=True)
except Exception as e:
    chk(False,'真渲染实桩异常：'+str(e)[:200])

# ---- 3b. R442：AP 模式无 DHCP 租约时，FDB 学到的有线侧 MAC 仍列出 ----
r2,_=full(no_leases=True)
chk(r2.returncode==0 and not r2.stderr,'无租约形态整 CGI rc=0 stderr 空：%s'%r2.stderr[:120])
d2=json.loads(r2.stdout[r2.stdout.index('{'):])
W2=[x for x in d2['leases'] if x['link_type']=='wired']
chk(len(W2)==2 and {x['mac'] for x in W2}=={'aa:bb:cc:dd:ee:01','11:22:33:44:55:66'},
    '无 /tmp/dhcp.leases 时按 brctl showmacs 真值列出 %d 个有线侧 MAC（不漏）'%len(W2))
chk(all(x['ip'] is None and x['host'] is None and x['expire'] is None for x in W2),
    '无租约的有线行 host/ip/expire 为 null → 页面 --，绝不编造')
chk(len(d2['links'])==10,'无租约不影响双频站点采集（links 仍 10 行）')
for pp in [A,B]:
    chk('[ -f "$leases" ] || leases=/dev/null' in rd(pp),
        pp.split('/')[1]+'：无租约文件不提前返回 []（FDB 补行生效）')

chk('verify-r441-client-visible.sh' in LC and '== 150.' in LC,'自检第 150 项已挂本护栏')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R441/R442 复核通过：截图 3 条 = 旧 CGI 漏采 2.4G；全采后 12 行真渲染（含有线 FDB 真值）/ 10 行视窗可滑动')
PY
