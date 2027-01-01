#!/bin/sh
# 第 138 项：R429 —— 双内核交叉核验（无线 netdev 真值映射 / 后台设置能力 / 网口不互相拖累）
python3 - <<'PY'
import os,sys,io,re,json,tempfile,shutil,subprocess,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
def sha(p): return __import__('hashlib').sha256(open(p,'rb').read()).hexdigest()[:16]
A='package/ztjm-theme-common/files/www/cgi-bin/ztjm-data'
B='package/ztjm-rpcd/files/usr/bin/ztjm-data.sh'
JS='package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js'
a,b,js=rd(A),rd(B),rd(JS)
DOC=rd('firmware-integration/R429-双内核交叉核验-无线取值设置网口.md')
LOG=rd('修改日志.md'); RM=rd('README.md'); TOT=rd('docs/三包分模式架构-现行口径.md')
LED=rd('scripts/patch-ledger.json'); GN=rd('scripts/gen-release-notes.sh'); LC=rd('scripts/local-check.sh')

# ---- 1. 两份 CGI 关键段逐字一致（交叉互验的硬前提）----
def seg(s,x,y): return s[s.index(x):s.index(y,s.index(x))]
for name,x,y in [('R429 映射段','# ---------- R429：','# ---------- 无线 ----------'),
                 ('R428 ports 段','# R304 / R372：',"printf '],'")]:
    chk(seg(a,x,y)==seg(b,x,y),'%s：共享 CGI 与 rpcd 版逐字一致'%name)
for k in ['R5_DEV="$(radio_dev "$WL_IF")"','R24_DEV="$(radio_dev "$W24_DEV")"',
          'V24_if="$R24_DEV"','rm_uciget()','switch_ports_rows()']:
    chk(k in a and k in b,'两份 CGI 同含：%s'%k)
chk('uciget: not found' not in a and 'rm_uciget' in a,
    'radio_band 不依赖共享 CGI 私有函数（rpcd 版不会 stderr 报 uciget not found）')
chk(subprocess.run(['sh','-n',A],capture_output=True).returncode==0
    and subprocess.run(['sh','-n',B],capture_output=True).returncode==0,'两份 CGI sh -n 通过')
# 整份 rpcd CGI 真跑两次：exit=0 且 stderr 空（第 40 项口径）
cgi=b.replace('CPU_PREV=/tmp/ztjm-cpu.prev','CPU_PREV=/tmp/ztjm-r429-guard.prev')
errs=[]
for i in range(2):
    for f in ['/tmp/ztjm-data.cache','/tmp/ztjm-data.ts']:
        try: os.remove(f)
        except OSError: pass
    shutil.rmtree('/tmp/ztjm-data.lock',ignore_errors=True)
    r=subprocess.run(['sh','-c',cgi],capture_output=True,text=True,timeout=60)
    errs.append((r.returncode,r.stderr))
chk(all(rc==0 and not er for rc,er in errs),'rpcd 版整 CGI 两次真跑 exit=0 / stderr 空')

# ---- 2. radio_dev 四形态真桩（5.4 / 6.18 / 本身即 netdev / 全缺失）----
block=seg(a,'# ---------- R429：','# ---------- 无线 ----------')
def run(radios,netdevs,iwmap,expect):
    t=tempfile.mkdtemp(prefix='ztjm-r429-'); net=t+'/sys/class/net'; os.makedirs(net)
    for n in netdevs: os.makedirs(net+'/'+n+'/phy80211',exist_ok=True)
    u=t+'/uciget'; io.open(u,'w',encoding='utf-8').write('#!/bin/sh\ncase "$1" in\n'+''.join('  %s) echo "%s" ;;\n'%(k,v) for k,v in radios.items())+'  *) echo "" ;;\nesac\n'); os.chmod(u,0o755)
    w=t+'/iwinfo'; L=['#!/bin/sh','case "$1" in']+['  %s) echo "Channel: %s" ;;'%(n,c) for n,c in iwmap.items()]+['  *) echo "" ;;','esac','exit 0']
    io.open(w,'w',encoding='utf-8').write('\n'.join(L)+'\n'); os.chmod(w,0o755)
    body=block.replace('/sys/class/net',net).replace('/tmp/ztjm-data.radiomap',t+'/map')
    sh=t+'/run.sh'
    io.open(sh,'w',encoding='utf-8').write('#!/bin/sh\nPATH='+t+':$PATH\n'+body+'\nfor r in '+' '.join(expect)+'; do printf "%s=%s\\n" "$r" "$(radio_dev "$r")"; done\n')
    os.chmod(sh,0o755)
    r=subprocess.run(['sh',sh],capture_output=True,text=True)
    got=dict(x.split('=') for x in r.stdout.strip().split('\n') if '=' in x)
    shutil.rmtree(t,ignore_errors=True)
    return got==expect,got,r.stderr[:120]
c54={'wireless.wifi0.band':'2g','wireless.wifi1.band':'5g','wireless.wifi0.channel':'auto','wireless.wifi1.channel':'auto'}
ok,g,e=run(c54,['ath0','ath1','eth1','br-lan'],{'ath0':'1 (2.412 GHz)','ath1':'36 (5.180 GHz)'},{'wifi0':'ath0','wifi1':'ath1'})
chk(ok,'形态 A 5.4 QSDK wifi0/wifi1 → ath0/ath1（真值映射，实得 %s %s）'%(g,e))
c618={'wireless.radio2.band':'2g','wireless.radio3.band':'5g','wireless.radio2.channel':'auto','wireless.radio3.channel':'auto'}
ok,g,e=run(c618,['phy0-ap0','phy1-ap0','lan1','br-lan'],{'phy0-ap0':'1 (2.412 GHz)','phy1-ap0':'36 (5.180 GHz)'},{'radio2':'phy0-ap0','radio3':'phy1-ap0'})
chk(ok,'形态 B 6.18 DSA radio2/radio3 → phy0-ap0/phy1-ap0（同款隐患一并修，实得 %s %s）'%(g,e))
ok,g,e=run({'wireless.wlan1.band':'5g'},['wlan1'],{'wlan1':'36 (5.180 GHz)'},{'wlan1':'wlan1'})
chk(ok,'形态 C radio 名本身即 netdev 原样返回')
ok,g,e=run({'wireless.wifi1.band':'5g'},['eth1'],{}, {'wifi1':'wifi1'})
chk(ok,'形态 D 无无线 netdev → 退回原名，不编造')

# ---- 3. R428 网口交叉：两份 CGI 同段 + 6.18 不被兼容段影响 ----
pblock=seg(a,'# R304 / R372：',"printf '],'")
jstr=seg(a,'jstr() {','kv_s() {')
def ports(brif,devs,status=None):
    t=tempfile.mkdtemp(prefix='ztjm-r429p-'); net=t+'/sys/class/net'; os.makedirs(net)
    for n,sp,op in devs:
        d=net+'/'+n; os.makedirs(d,exist_ok=True)
        if sp is not None: io.open(d+'/speed','w').write(str(sp))
        io.open(d+'/operstate','w').write(op); io.open(d+'/address','w').write('00:11:22:33:44:55')
    os.makedirs(net+'/br-lan/brif',exist_ok=True)
    for n in brif: os.symlink(net+'/'+n,net+'/br-lan/brif/'+n)
    st=t+'/status'
    if status is not None: io.open(st,'w',encoding='utf-8').write(status)
    body=pblock.replace('/sys/class/net',net).replace('/etc/ztjm/switch-ports.status',st)
    sh=t+'/p.sh'; io.open(sh,'w',encoding='utf-8').write('#!/bin/sh\n'+jstr+"first=1\nprintf '{\"ports\":['\n"+body+"printf ']}'\n")
    os.chmod(sh,0o755); r=subprocess.run(['sh',sh],capture_output=True,text=True)
    shutil.rmtree(t,ignore_errors=True)
    try: return json.loads(r.stdout)['ports']
    except Exception: return None
st='lan1|up|1000|\nlan2|down|-1|\nlan3|down|-1|\nlan4|down|-1|\n'
p54=ports(['eth1'],[('eth1',1000,'up'),('br-lan',None,'up')],st)
p618=ports(['lan1','lan2','lan3','lan4'],[('lan1',-1,'down'),('lan2',-1,'down'),('lan3',-1,'down'),('lan4',-1,'down'),('br-lan',None,'up')],st)
chk(p54 is not None and len(p54)==4,'5.4 单 conduit + 状态文件 → 4 卡（修复后口径）')
chk(p618 is not None and sorted(x['name'] for x in p618)==['lan1','lan2','lan3','lan4'],
    '6.18 DSA 四口 + 误放状态文件 → 仍走 brif 真值，不被 5.4 兼容段拖累')
chk(ports(['eth1'],[('eth1',1000,'up'),('br-lan',None,'up')],None) is not None
    and len(ports(['eth1'],[('eth1',1000,'up'),('br-lan',None,'up')],None))==1,
    '5.4 无状态文件如实 1 口，不补假口')

# ---- 4. 后台设置能力分诊：三份 admin.htm + 共享 JS ----
ADM=['package/ztjm-theme-%s/files/www/luci-static/ztjm/admin.htm'%x for x in ['ap','wds-master','wds-client']]
for p in ADM: chk('ztjmAdvState' in rd(p) and '设置能力待探测' in rd(p),'%s 含设置能力状态条'%os.path.basename(os.path.dirname(p)))
for k in ["state('设置能力已就绪：'","设置能力未就绪：固件仓需提供 luci-app-opkg","b.href = u; b.style.display = ''"]:
    chk(k in js,'共享 JS 含：%s'%k)
chk(js.count('setInterval(')==1 and 'inflight' in js,'唯一 1s 心跳 / inflight 闸不破')
chk(js.count('XMLHttpRequest')>=1 and 'fireFileTransfer' in js,'能力探测仍首拉收尾一次串行，零新增定时器')
JS3=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
     'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
     'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
chk(len(set(sha(p) for p in JS3))==1 and sha(JS)!=sha(JS3[0]),
    '两套 JS 口径分离：三份资源/归档副本一致，装机共享 JS 独立不混同步')

# ---- 5. 真渲染：命中 / 未命中两形态的分诊文案 ----
try:
    from playwright.sync_api import sync_playwright
    W='/tmp/ztjm-r429-guard'; PORT=8864
    for label,okpath in [('未命中',False),('命中',True)]:
        shutil.rmtree(W,ignore_errors=True); www=W+'/www'; os.makedirs(www,exist_ok=True)
        for d in ['package/ztjm-theme-common/files/www','package/ztjm-theme-ap/files/www']:
            for dp,_,fs in os.walk(d):
                rel=os.path.relpath(dp,d); td=www if rel=='.' else os.path.join(www,rel)
                os.makedirs(td,exist_ok=True)
                for f in fs: io.open(os.path.join(td,f),'wb').write(io.open(os.path.join(dp,f),'rb').read())
        base=json.load(io.open('/data/workspace/.r405sim/ap.json',encoding='utf-8'))
        payload=json.dumps(base,ensure_ascii=False).encode()
        HIT='/cgi-bin/luci/admin/system/package-manager'
        class S(http.server.HTTPServer): allow_reuse_address=True
        class H(http.server.SimpleHTTPRequestHandler):
            def do_GET(self):
                p=self.path.split('?')[0]
                if p=='/cgi-bin/ztjm-data':
                    self.send_response(200); self.send_header('Content-Type','application/json')
                    self.send_header('Content-Length',str(len(payload))); self.end_headers(); self.wfile.write(payload); return
                if p==HIT and okpath:
                    self.send_response(200); self.send_header('Content-Length','0'); self.end_headers(); return
                if p.startswith('/cgi-bin/luci'):
                    self.send_response(404); self.send_header('Content-Length','0'); self.end_headers(); return
                return super().do_GET()
            def log_message(self,*a): pass
        srv=S(('127.0.0.1',PORT),functools.partial(H,directory=www))
        threading.Thread(target=srv.serve_forever,daemon=True).start()
        with sync_playwright() as pw:
            br=pw.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
            ctx=br.new_context(viewport={'width':1440,'height':900})
            ctx.add_cookies([{'name':'sysauth_http','value':'demo','domain':'127.0.0.1','path':'/'}])
            pg=ctx.new_page(); errs=[]; pg.on('pageerror',lambda e:errs.append(str(e)))
            pg.goto('http://127.0.0.1:%d/luci-static/ztjm/admin.htm'%PORT,wait_until='domcontentloaded')
            pg.wait_for_function("document.body.dataset.haveData==='1'",timeout=15000)
            pg.wait_for_timeout(1600)
            r=pg.evaluate("(function(){var s=document.getElementById('ztjmAdvState'),b=document.getElementById('ztjmFileTransfer');return {txt:s?s.textContent:'',vis:b?getComputedStyle(b).display:'',href:b?b.getAttribute('href'):''}})()")
            if okpath:
                chk('设置能力已就绪' in r['txt'] and HIT in r['txt'] and r['vis']!='none' and r['href']==HIT,
                    '真渲染 %s：状态条写明命中真路径、按钮显示且 href 改写'%label)
            else:
                chk('设置能力未就绪' in r['txt'] and 'luci-app-opkg' in r['txt'] and r['vis']=='none',
                    '真渲染 %s：如实说明固件仓缺组件、按钮保持隐藏'%label)
            chk(not errs,'真渲染 %s 无 pageerror'%label)
            br.close()
        srv.shutdown(); PORT+=1
except Exception as e:
    chk(False,'设置能力真渲染执行异常：%s'%str(e)[:200])

# ---- 6. 意见单 / 全仓消歧 ----
for k in ['SSID 正常','radio_dev','wifi0','phy0-ap0','luci-app-opkg','sysauth_http path=/cgi-bin/luci/',
          '6.18 正常显示 4 个','R428','请实机贴回','红线']:
    chk(k in DOC,'意见单含：%s'%k)
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('唯一日志',LOG),('现行总纲',TOT),('台账',LED),('完整历轮',HIST)]:
    chk('R429' in s,'%s 同步 R429 口径'%nm)
chk('verify-r429-cross-kernel.sh' in LC and '== 138.' in LC,'第 138 项已挂 local-check')

print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R429 复核通过：两内核无线真值映射四形态 / 设置能力分诊真渲染 / 网口交叉不拖累 / 两份 CGI 同段 / 全仓消歧')
PY
