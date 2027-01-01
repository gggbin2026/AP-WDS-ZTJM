#!/bin/sh
# 第 139 项：R430 —— 全仓真值审计（界面读出来的必须都是真值，绝不读错/编造）
python3 - <<'PY'
import os,sys,io,re,json,tempfile,shutil,subprocess,hashlib
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
A='package/ztjm-theme-common/files/www/cgi-bin/ztjm-data'
B='package/ztjm-rpcd/files/usr/bin/ztjm-data.sh'
JS='package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js'
a,b,js=rd(A),rd(B),rd(JS)
DOC=rd('firmware-integration/R430-全仓真值审计-界面只读真值.md')
LOG=rd('修改日志.md'); RM=rd('README.md'); TOT=rd('docs/三包分模式架构-现行口径.md')
LED=rd('scripts/patch-ledger.json'); GN=rd('scripts/gen-release-notes.sh'); LC=rd('scripts/local-check.sh')

def seg(s,x,y): return s[s.index(x):s.index(y,s.index(x))]
# ---- 1. 静态铁律：不允许写死设备名 / 空频段猜 netdev / 复制数值 ----
chk('WL_IF="radio0"' not in a and 'WL_IF="radio0"' not in b
    and 'W24_DEV=radio0' not in a and 'W24_DEV=radio0' not in b,
    '两份 CGI 无 radio0 硬兜底（取不到就不读，页面 --，不猜设备名）')
chk('[ -n "$b" ] || { printf \'%s\' "$r"; return; }' in a
    and '[ -n "$b" ] || { printf \'%s\' "$r"; return; }' in b,
    'radio_dev 频段判不出时退回原名，绝不命中第一个 netdev（防 2.4G/5G 串值）')
chk('[ "$cb" = "$b" ]' in a and 'iwinfo_band "$c")" = "$b"' in a
    and seg(a,'# ---------- R429：','# ---------- 无线 ----------')==seg(b,'# ---------- R429：','# ---------- 无线 ----------'),
    'radiomap 缓存带频段校验、换绑自动重探；两份 R429 段逐字一致')
chk('jstr "$R5_DEV"' in a and 'V24_if="$R24_DEV"' in a
    and 'jstr "$R5_DEV"' in b and 'V24_if="$R24_DEV"' in b,
    '页面「射频接口」显示真实 VAP netdev（映射不到才退回 UCI 段名，仍为真值）')
chk('/=wifi-device$/ { n++ }' in a and '/=wifi-device$/ { n++ }' in b,
    'radio_count 按段类型数真实射频段，5.4 wifi0/wifi1 不再漏数成 0')
chk(seg(a,'# R304 / R372：',"printf '],'")==seg(b,'# R304 / R372：',"printf '],'"),
    'network.ports 两份 CGI 逐字同段（R428 状态文件真值源口径一致）')
for k in ['kv_s model ""','speed_mbps','null','num_or_null','ip4_clean','mac_clean']:
    chk(k in a,'CGI 保留：%s'%k)
chk('禁止由 RSSI 反推' in rd('package/ztjm-theme-ap/files/www/luci-static/ztjm/admin.htm') and '禁用 RSSI 反推' in js and '不复制 5G 值、不猜频段' in a,
    '坐标距离不由 RSSI 反推 / 2.4G 不复制 5G 值')
chk('kv_n rx_bytes' in a and 'kv_n tx_bytes' in a and 'Mbps' in js,'流量只报累计字节，速率由前端按相邻轮询增量换算（真值差）')
fa=set(re.findall(r'kv_[snb] ([a-zA-Z0-9_]+)',a)); fb=set(re.findall(r'kv_[snb] ([a-zA-Z0-9_]+)',b))
chk(fa==fb,'两份 CGI 13 段输出字段集合逐字一致（归档版误用也不会出现永远 -- 的假字段）')
chk(subprocess.run(['sh','-n',A],capture_output=True).returncode==0
    and subprocess.run(['sh','-n',B],capture_output=True).returncode==0,'两份 CGI sh -n 通过')

# ---- 2. radio_dev 三形态真桩（空 band 不猜 / 5g 真值 / 缓存换绑重探）----
blk=seg(a,'# ---------- R429：','# ---------- 无线 ----------')
def mk(uci,netdevs,iwmap,radios):
    t=tempfile.mkdtemp(prefix='ztjm-r430-'); net=t+'/sys/class/net'; os.makedirs(net)
    for n in netdevs: os.makedirs(net+'/'+n+'/phy80211',exist_ok=True)
    io.open(t+'/show','w',encoding='utf-8').write('\n'.join('%s=%s'%(k,v) for k,v in uci.items())+'\n')
    u=t+'/uci'; io.open(u,'w',encoding='utf-8').write('#!/bin/sh\nif [ "$1" = "-q" ] && [ "$2" = "show" ]; then cat %s; exit; fi\nif [ "$1" = "-q" ] && [ "$2" = "get" ]; then shift 2; grep -F "$1=" %s | head -1 | cut -d= -f2-; exit; fi\nexit 0\n'%(t+'/show',t+'/show')); os.chmod(u,0o755)
    def write_iw(m):
        w=t+'/iwinfo'; L=['#!/bin/sh','case "$1" in']+['  %s) echo "%s" ;;'%(n,c) for n,c in m.items()]+['  *) echo "" ;;','esac','exit 0']
        io.open(w,'w',encoding='utf-8').write('\n'.join(L)+'\n'); os.chmod(w,0o755)
    write_iw(iwmap)
    body=blk.replace('/sys/class/net',net).replace('/tmp/ztjm-data.radiomap',t+'/map')
    sh=t+'/run.sh'; io.open(sh,'w',encoding='utf-8').write('#!/bin/sh\nPATH='+t+':$PATH\n'+body+'\nfor r in '+' '.join(radios)+'; do printf "%s=%s\\n" "$r" "$(radio_dev "$r")"; done\n')
    os.chmod(sh,0o755); return t,sh,write_iw
def run(t,sh): return subprocess.run(['sh',sh],capture_output=True,text=True).stdout.strip()
t,sh,_=mk({'wireless.radioX.channel':'auto'},['phy0-ap0','phy1-ap0'],
          {'phy0-ap0':'Channel: 1 (2.412 GHz)','phy1-ap0':'Channel: 36 (5.180 GHz)'},['radioX'])
chk(run(t,sh)=='radioX=radioX','桩 A：UCI 缺 band 时不猜 netdev，退回原名 → --（旧逻辑会串值）'); shutil.rmtree(t,ignore_errors=True)
t,sh,wi=mk({'wireless.radioX.band':'5g'},['phy0-ap0','phy1-ap0'],
          {'phy0-ap0':'Channel: 1 (2.412 GHz)','phy1-ap0':'Channel: 36 (5.180 GHz)'},['radioX'])
chk(run(t,sh)=='radioX=phy1-ap0','桩 B：5g 只绑 5G 真值 netdev（phy1-ap0），不拿 2.4G 的数值')
wi({'phy1-ap0':'Channel: 1 (2.412 GHz)','phy0-ap0':'Channel: 36 (5.180 GHz)'})
chk(run(t,sh)=='radioX=phy0-ap0','桩 C：VAP 换绑后缓存失效重探，不给旧映射（防读错设备）'); shutil.rmtree(t,ignore_errors=True)

# ---- 3. 整 CGI 注入桩：13 段逐字段与桩真值比对 ----
def full():
    t=tempfile.mkdtemp(prefix='ztjm-r430-full-'); net=t+'/sys/class/net'; os.makedirs(net)
    for n,sp,op in [('phy1-ap0','-1','up'),('phy0-ap0','-1','up'),('eth1','1000','up'),('br-lan',None,'up')]:
        d=net+'/'+n; os.makedirs(d,exist_ok=True)
        if n.startswith('phy'): os.makedirs(d+'/phy80211',exist_ok=True)
        if sp: io.open(d+'/speed','w').write(sp)
        io.open(d+'/operstate','w').write(op); io.open(d+'/address','w').write('00:03:7f:12:bd:bd')
        os.makedirs(d+'/statistics',exist_ok=True)
        io.open(d+'/statistics/rx_bytes','w').write('123456'); io.open(d+'/statistics/tx_bytes','w').write('654321')
    os.makedirs(net+'/br-lan/brif',exist_ok=True); os.symlink(net+'/eth1',net+'/br-lan/brif/eth1')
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
    u=t+'/uci'; io.open(u,'w',encoding='utf-8').write('#!/bin/sh\nif [ "$1" = "-q" ] && [ "$2" = "show" ]; then cat '+t+'/show; exit; fi\nif [ "$1" = "-q" ] && [ "$2" = "get" ]; then shift 2; grep -F "$1=" '+t+'/show | head -1 | cut -d= -f2- | tr -d "\x27"; exit; fi\nexit 0\n'); os.chmod(u,0o755)
    w=t+'/iwinfo'; io.open(w,'w',encoding='utf-8').write('''#!/bin/sh
case "$1 $2" in
 "phy1-ap0 info") echo "Channel: 36 (5.180 GHz)"; echo "Bitrate: 1201.0 MBit/s"; echo "Noise: -92 dBm" ;;
 "phy0-ap0 info") echo "Channel: 1 (2.412 GHz)"; echo "Bitrate: 286.8 MBit/s"; echo "Noise: -95 dBm" ;;
 "phy1-ap0 txpower") echo "Current: 24 dBm" ;;
 "phy0-ap0 txpower") echo "Current: 25 dBm" ;;
 *) echo "" ;;
esac
exit 0
'''); os.chmod(w,0o755)
    iw=t+'/iw'; io.open(iw,'w',encoding='utf-8').write('#!/bin/sh\nexit 0\n'); os.chmod(iw,0o755)
    cgi=b.replace('/sys/class/net',net).replace('/tmp/ztjm-data.radiomap',t+'/radiomap').replace('CPU_PREV=/tmp/ztjm-cpu.prev','CPU_PREV='+t+'/cpu.prev')
    cgi=cgi.replace('PATH=/usr/sbin:/usr/bin:/sbin:/bin','PATH='+t+':/usr/sbin:/usr/bin:/sbin:/bin',1)
    sh=t+'/run.sh'; io.open(sh,'w',encoding='utf-8').write('#!/bin/sh\n'+cgi+'\n'); os.chmod(sh,0o755)
    for f in ['/tmp/ztjm-data.cache','/tmp/ztjm-data.ts']:
        try: os.remove(f)
        except OSError: pass
    shutil.rmtree('/tmp/ztjm-data.lock',ignore_errors=True)
    r=subprocess.run(['sh',sh],capture_output=True,text=True,timeout=60)
    shutil.rmtree(t,ignore_errors=True)
    return r
r=full(); d=json.loads(r.stdout[r.stdout.index('{'):]); W,W24,N,TR=d['wireless'],d['w24'],d['network'],d['traffic']
exp={'W.ssid':'AP_5G','W._if':'phy1-ap0','W.channel':36,'W.freq_mhz':5180,'W.ht_mhz':160,'W.txpower':'24','W.noise':-92,'W.radio_count':2,
     'W24.ssid':'AP_WIFI','W24._if':'phy0-ap0','W24.channel':1,'W24.freq_mhz':2412,'W24.ht_mhz':40,'W24.txpower':'25','W24.noise':-95,
     'TR.rx_bytes':123456,'TR.tx_bytes':654321,'TR._if':'br-lan'}
got={'W.ssid':W['ssid'],'W._if':W['_if'],'W.channel':W['channel'],'W.freq_mhz':W['freq_mhz'],'W.ht_mhz':W['ht_mhz'],'W.txpower':W['txpower'],'W.noise':W['noise'],'W.radio_count':W['radio_count'],
     'W24.ssid':W24['ssid'],'W24._if':W24['_if'],'W24.channel':W24['channel'],'W24.freq_mhz':W24['freq_mhz'],'W24.ht_mhz':W24['ht_mhz'],'W24.txpower':W24['txpower'],'W24.noise':W24['noise'],
     'TR.rx_bytes':TR['rx_bytes'],'TR.tx_bytes':TR['tx_bytes'],'TR._if':TR['_if']}
bad={k:(got[k],v) for k,v in exp.items() if got[k]!=v}
chk(r.returncode==0 and not r.stderr and not bad,
    '整 CGI 真桩：13 段 %d 个字段逐项 == 桩真值（5G/2.4G 不串值、无编造）%s'%(len(exp),str(bad)[:200]))
chk(len(d)==13,'整 CGI 仍为合法 13 段 JSON')
chk([x['name'] for x in N['ports']]==['eth1'] and all(x['speed_mbps'] is None or x['speed_mbps']>0 for x in N['ports']),
    'ports 只报真值口；speed -1/down → null（不渲染 -1M 假值）')
chk(W['mode']=='ap' and d['peer']['model'] is None,
    'mode 由 uci 真值；peer.model 本端不可读显式 null（标签注明需对端回报）')
# 派生值只在输入真值齐全时算，且空白输入一律 null
chk(all(W[k] is None for k in ['snr_db','quality_pct','ccq','capacity_pct']),
    '无 station dump 真值时 SNR/链路质量/CCQ/容量全 null → --（绝不补演示值）')

# ---- 4. 前端：data-k ⊆ CGI 真字段 + fill 不兜底假值 ----
PAGES=['package/ztjm-theme-ap/files/www/luci-static/ztjm/ap.htm',
       'package/ztjm-theme-wds-master/files/www/luci-static/ztjm/wds-master.htm',
       'package/ztjm-theme-wds-client/files/www/luci-static/ztjm/wds-client.htm',
       'package/ztjm-theme-ap/files/www/luci-static/ztjm/admin.htm']
import glob
pages=[]
for p in PAGES:
    if os.path.exists(p): pages.append(p)
pages+=glob.glob('package/ztjm-theme-*/files/www/luci-static/ztjm/*.htm')
pages=sorted(set(pages))
ks=set()
for p in pages: ks|=set(re.findall(r'data-k="([^"]+)"',rd(p)))
cgi_fields=set(re.findall(r'\(kv_[snb] ([a-zA-Z0-9_]+)',a))|set(re.findall(r'\'"([a-z0-9_]+)":\'\'',a))
wireless_keys=set(re.findall(r'\(kv_[snb] ([a-z0-9_]+) "\$V',a))
# 直接构造字段集合：从 13 段 printf 抓
json_fields=set(re.findall(r'kv_[snb] ([a-zA-Z0-9_]+)',a)) | set(re.findall(chr(34)+r'([a-zA-Z0-9_]+)":',a)) | {'_if','coord','authed','need_passwd_change','need_wifi_passwd_change','need_wds_passwd_change','rx_bytes','tx_bytes','speed_mbps','operstate','mac','name'}
missing=[k for k in ks if k.split('.')[-1] not in json_fields]
chk(not missing,'页面 %d 个 data-k 全部有 CGI 真值字段对应（无永远 -- 的假字段）%s'%(len(ks),str(missing)[:150]))
chk('if (val === undefined || val === null) return;' in js and '保留 HTML 里的 --' in js,
    'fill() 只在真值非 null 时写入，null 保留 -- 不兜底')
chk('非猜测' in js and '真值' in js,'JS 注释标明 peer 信号是 station dump 实测真值、非猜测')
chk(js.count('setInterval(')==1 and 'inflight' in js,'唯一 1s 心跳 / inflight 闸不破（真值采集不被并发搅乱）')

# ---- 5. 意见单 / 全仓消歧 ----
for k in ['真值','不猜','radio0','空 band','换绑','逐字段','派生','null','R430']:
    chk(k in DOC,'意见单含：%s'%k)
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('唯一日志',LOG),('现行总纲',TOT),('台账',LED),('完整历轮',HIST)]:
    chk('R430' in s,'%s 同步 R430 真值审计口径'%nm)
chk('verify-r430-truth-audit.sh' in LC and '== 139.' in LC,'第 139 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R430 复核通过：全仓真值审计（不写死名 / 不猜 netdev / 不串值 / 逐字段真值比对 / 派生值 null 铁律 / 前端无兜底）')
PY
