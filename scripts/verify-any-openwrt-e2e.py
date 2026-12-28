import os,sys,subprocess,tempfile,shutil,json
# R381 端到端独立安装实桩：装到普通 OpenWrt 已开机系统 → 装上 → 配置/主题/界面真值
R=os.getcwd(); T=tempfile.mkdtemp(prefix='ztjm-e2e-'); ok=True; problems=[]
def chk(c,m):
    global ok
    print(('OK  ' if c else 'FAIL ')+m)
    if not c: ok=False; problems.append(m)
def rd(p): return open(os.path.join(R,p),encoding='utf-8').read()
def put(rel,content,mode=0o644):
    p=os.path.join(T,rel.lstrip('/')); os.makedirs(os.path.dirname(p),exist_ok=True)
    open(p,'w',encoding='utf-8',newline='').write(content); os.chmod(p,mode); return p
def cp(rel,src,mode=None):
    p=os.path.join(T,rel.lstrip('/')); os.makedirs(os.path.dirname(p),exist_ok=True)
    shutil.copyfile(os.path.join(R,src),p); os.chmod(p,mode if mode is not None else 0o644); return p
# 把脚本里的根绝对路径重定向到桩根（一次性替换，避免二次前缀）
import re
PAIRS=[('/sys/class/net',T+'/sys/class/net'),('/usr/lib/ztjm',T+'/usr/lib/ztjm'),
       ('/usr/lib/lua',T+'/usr/lib/lua'),('/usr/sbin/',T+'/usr/sbin/'),
       ('/etc/uci-defaults',T+'/etc/uci-defaults'),('/etc/config',T+'/etc/config'),
       ('/etc/init.d/',T+'/etc/init.d/'),('/etc/ztjm',T+'/etc/ztjm'),
       ('/var/log',T+'/var/log'),('/proc/',T+'/proc/'),('/www/',T+'/www/'),
       ('/tmp/luci',T+'/var/empty/luci')]
PAT=re.compile('|'.join(re.escape(a) for a,_ in PAIRS)); MAP=dict(PAIRS)
def inst(path):
    s=open(path,encoding='utf-8').read()
    s=PAT.sub(lambda m: MAP[m.group(0)], s)
    s=s.replace('WWW=/www','WWW='+T+'/www')
    open(path,'w',encoding='utf-8',newline='').write(s)
    os.chmod(path,0o755)
try:
    # ---------- A. 普通 OpenWrt 已开机系统 ----------
    put('/etc/config/uhttpd',"config uhttpd 'main'\n\toption 'index_page' 'cgi-bin/luci'\n\toption 'home' '/www'\n")
    put('/etc/config/network',"config interface 'lan'\n\toption 'proto' 'static'\n\toption 'ipaddr' '192.168.1.1'\n\toption 'netmask' '255.255.255.0'\n\toption 'device' 'br-lan'\n")
    put('/www/index.html','<!DOCTYPE html><html><head><title>LuCI</title></head><body>luci-base default</body></html>\n')
    put('/www/cgi-bin/luci','#!/bin/sh\necho luci\n',0o755)
    os.makedirs(T+'/sys/class/net/br-lan/brif',exist_ok=True)
    for n in ('lan1','lan2','lan3','lan4'):
        os.makedirs(T+'/sys/class/net/'+n,exist_ok=True)
        open(T+'/sys/class/net/'+n+'/speed','w').write('-1\n')
        open(T+'/sys/class/net/'+n+'/operstate','w').write('down\n')
        open(T+'/sys/class/net/br-lan/brif/'+n,'w').write('')  # 桥成员真值
    os.makedirs(T+'/sys/class/net/eth1',exist_ok=True); open(T+'/sys/class/net/eth1/speed','w').write('1000\n')
    os.makedirs(T+'/sys/class/net/wan',exist_ok=True); open(T+'/sys/class/net/wan/speed','w').write('-1\n')
    put('/proc/uptime','1234.5 9876.5\n'); os.makedirs(T+'/var/empty',exist_ok=True); os.makedirs(T+'/var/log',exist_ok=True)
    B=T+'/bin'; os.makedirs(B)
    # 可靠 uci 桩（python 解析 option 'k' 'v'）
    open(B+'/uci','w').write('''#!/usr/bin/env python3
import sys,os
T=os.environ['T']; a=sys.argv[1:]
if a and a[0]=='-q': a=a[1:]
if not a: sys.exit(0)
op=a[0]; k=a[1] if len(a)>1 else ''
if '.' in k: sec,key=k.split('.',1)
else: sec,key='',k
db=T+'/etc/config/'+sec
def load():
    d={}
    try:
        for l in open(db):
            l=l.strip()
            if l.startswith('option '):
                p=l.split(None,2); kk=p[1].strip("'\\""); vv=p[2].strip().strip("'\\"") if len(p)>2 else ''
                d[kk]=vv
    except: pass
    return d
if op=='get':
    v=load().get(key,''); print(v); sys.exit(0 if v else 1)
if op=='set':
    kk,vv=k.split('=',1) if '=' in k else (key,a[2] if len(a)>2 else '')
    kk=kk.split('.')[-1]; d=load(); d[kk]=vv
    lines=[l for l in open(db).read().splitlines() if not (l.strip().startswith('option ') and l.split()[1].strip("'\\"")==kk)]
    lines.append("\\toption '%s' '%s'"%(kk,vv)); open(db,'w').write('\\n'.join(lines)+'\\n')
if op=='commit': pass
if op=='show':
    try: sys.stdout.write(open(db).read())
    except: pass
sys.exit(0)
'''); os.chmod(B+'/uci',0o755)
    open(B+'/ip','w').write('''#!/bin/sh
case "$*" in *"addr show dev br-lan"*|*"addr show dev \"br-lan\""*) echo "8: br-lan: <UP>"; echo "    inet 192.168.1.1/24 brd 192.168.1.255 scope global br-lan" ;; esac
exit 0
'''); os.chmod(B+'/ip',0o755)
    for n,c in [('ifup','exit 0'),('wifi','exit 0'),('iwinfo','exit 1'),('ubus','exit 1'),('jsonfilter','exit 1'),('logread','exit 0'),('iw','exit 1'),('iptables','exit 0'),('ebtables','exit 1'),('nft','exit 1'),('service','exit 0')]:
        open(B+'/'+n,'w').write('#!/bin/sh\n'+c+'\n'); os.chmod(B+'/'+n,0o755)
    for s in ('uhttpd','rpcd','ztjm-role','boot','network','firewall','dnsmasq'):
        open(T+'/etc/init.d/'+s,'w').write('#!/bin/sh\necho "$0 $*" >> "$T/initd.calls"\nexit 0\n') if os.path.isdir(T+'/etc/init.d') else None
    os.makedirs(T+'/etc/init.d',exist_ok=True)
    for s in ('uhttpd','rpcd','ztjm-role','boot','network','firewall','dnsmasq'):
        open(T+'/etc/init.d/'+s,'w').write('#!/bin/sh\necho "$0 $*" >> "$T/initd.calls"\nexit 0\n'); os.chmod(T+'/etc/init.d/'+s,0o755)

    # ---------- B. 铺合包装机布局 ----------
    SU='package/ztjm-suite/files/'; TH='package/luci-theme-ap-wds-ztjm/files/'; RO='package/ztjm-role/files/'; RP='package/ztjm-rpcd/files/'
    cp('/usr/lib/ztjm/ztjm-postinst.sh',SU+'usr/lib/ztjm/ztjm-postinst.sh')
    cp('/usr/sbin/ztjm-role',RO+'usr/sbin/ztjm-role')
    cp('/www/cgi-bin/ztjm-entry',SU+'www/cgi-bin/ztjm-entry')
    cp('/www/cgi-bin/ztjm-data',RP+'usr/bin/ztjm-data.sh')
    if os.path.exists(R+'/'+RO+'www/cgi-bin/ztjm-role'): cp('/www/cgi-bin/ztjm-role',RO+'www/cgi-bin/ztjm-role')
    for f in ('30_luci-theme-ap-wds-ztjm','30_ztjm-rpcd','30_ztjm-role','31_ztjm-plugin-policy','32_ztjm-version-adapt','33_ztjm-ui-entry','34_ztjm-entry-guard'):
        for base in (SU,TH,RO,RP):
            s=base+'etc/uci-defaults/'+f
            if os.path.exists(R+'/'+s): cp('/etc/uci-defaults/'+f,s,mode=0o755); break
    cp('/usr/lib/ztjm/ztjm-entry-index.html',SU+'usr/lib/ztjm/ztjm-entry-index.html')
    cp('/www/luci-static/ztjm/login.htm',SU+'www/luci-static/ztjm/login.htm')
    for pg in ('ap','wds','admin'):
        cp('/www/luci-static/ztjm/'+pg+'.htm',TH+'www/luci-static/ztjm/'+pg+'.htm')
        cp('/usr/lib/lua/luci/view/ztjm/'+pg+'.htm',TH+'usr/lib/lua/luci/view/ztjm/'+pg+'.htm')
    cp('/usr/lib/lua/luci/view/ztjm/login.htm',SU+'www/luci-static/ztjm/login.htm')
    for f in ('header.htm','footer.htm'): cp('/usr/lib/lua/luci/view/themes/ztjm/'+f,TH+'usr/lib/lua/luci/view/themes/ztjm/'+f)
    cp('/www/luci-static/ztjm/js/ztjm.js',TH+'www/luci-static/ztjm/js/ztjm.js')
    cp('/www/luci-static/ztjm/js/ztjm-role.js',RO+'usr/lib/ztjm/ztjm-role.js')
    cp('/usr/lib/ztjm/ztjm-role.js',RO+'usr/lib/ztjm/ztjm-role.js')
    cp('/www/luci-static/ztjm/css/cascade.css',TH+'www/luci-static/ztjm/css/cascade.css')
    cp('/etc/init.d/ztjm-role',RO+'etc/init.d/ztjm-role',mode=0o755)
    cp('/etc/config/ztjm',RO+'etc/config/ztjm')
    os.makedirs(T+'/etc/ztjm',exist_ok=True)
    # 桩执行用：重定向所有要跑的脚本/CGI 的根路径
    for p in [T+'/usr/lib/ztjm/ztjm-postinst.sh']+[T+'/etc/uci-defaults/'+f for f in os.listdir(T+'/etc/uci-defaults')]: inst(p)
    inst(T+'/www/cgi-bin/ztjm-data'); inst(T+'/www/cgi-bin/ztjm-entry')
    inst(T+'/usr/sbin/ztjm-role'); inst(T+'/etc/init.d/ztjm-role')
    env=dict(os.environ,T=T,PATH=B+':/usr/sbin:/usr/bin:/sbin:/bin',IPKG_INSTROOT='',
             HTTP_COOKIE='',REQUEST_METHOD='GET',QUERY_STRING='',HTTP_REFERER='')

    # ---------- C. postinst ----------
    r=subprocess.run(['sh',T+'/usr/lib/ztjm/ztjm-postinst.sh'],capture_output=True,text=True,env=env)
    chk(r.returncode==0,'实桩 C：postinst 在普通 OpenWrt 上退出 0（不阻断安装）')
    chk(all(x in r.stdout for x in ('装后能力体检','uci:','rpcd:','uhttpd:','jsonfilter:','iwinfo:','iperf3:')),'实桩 C：装后能力体检逐项打印 uci/rpcd/uhttpd/jsonfilter/iwinfo/iperf3（不静默"装上了但不好用"）')
    chk('根入口 CGI: 在' in r.stdout,'实桩 C：装后体检认到根入口 CGI')
    # ---------- D. 装上后真值 ----------
    idx=open(T+'/www/index.html').read()
    chk('ztjm-entry' in idx,'实桩 D①：/www/index.html 从 luci-base 默认页自愈成本仓入口页')
    chk('/cgi-bin/ztjm-entry' in idx,'实桩 D①：入口页指向唯一判定 CGI')
    uh=open(T+'/etc/config/uhttpd').read()
    chk("option 'index_page' 'index.html'" in uh or "option index_page 'index.html'" in uh,'实桩 D②：uhttpd.main.index_page 被 34 校正为 index.html')
    chk('cgi_prefix' in uh and '/cgi-bin' in uh,'实桩 D②：cgi_prefix 仅补缺（/cgi-bin/ztjm-data 不会 404）')
    for f in ('ztjm-entry','ztjm-data'): chk(os.access(T+'/www/cgi-bin/'+f,os.X_OK),'实桩 D③：/www/cgi-bin/'+f+' 可执行')
    for pg in ('ap','wds','admin','login'): chk(os.path.getsize(T+'/www/luci-static/ztjm/'+pg+'.htm')>0,'实桩 D④：界面页 '+pg+'.htm 在位')
    for f in ('header.htm','footer.htm'): chk(os.path.getsize(T+'/usr/lib/lua/luci/view/themes/ztjm/'+f)>0,'实桩 D④：R374 LuCI 主题模板 '+f+' 在位')
    chk(os.path.isfile(T+'/www/ztjm.html') and 'ztjm-entry' in open(T+'/www/ztjm.html').read(),'实桩 D④：/www/ztjm.html 只补缺到位')
    # ---------- E. 13 段取数 ----------
    d=subprocess.run(['sh',T+'/www/cgi-bin/ztjm-data'],capture_output=True,text=True,env=env)
    raw=d.stdout; j=raw.split('\r\n\r\n')[-1].split('\n\n')[-1].strip()
    try: obj=json.loads(j); good=True
    except Exception as ex: good=False; obj={}; print('   JSON:',ex,repr(j[:160]))
    chk(good,'实桩 E①：/cgi-bin/ztjm-data 返回合法 JSON（13 段取数链通）')
    chk('authed' in (obj.get('system') or {}),'实桩 E①：system.authed 服务端会话真值在')
    ports=(obj.get('network') or {}).get('ports',[]); names=[x.get('name') for x in ports if isinstance(x,dict)]
    chk(set(names)=={'lan1','lan2','lan3','lan4'},'实桩 E②：网口只列 br-lan 桥成员 4 个物理内网口，无 eth1/wan，实际='+str(names))
    chk(all(x.get('speed_mbps') is None for x in ports),'实桩 E②：speed=-1 哨兵 → null（不出现 -1M 全双工红卡）')
    # ---------- F. 登录/分流 ----------
    g=subprocess.run(['sh',T+'/www/cgi-bin/ztjm-entry'],capture_output=True,text=True,env=env).stdout
    chk('Status: 302' in g and '/luci-static/ztjm/ap.htm' in g,
        '实桩 F①（R384）：裸根 IP 未登录 → 默认 AP 界面，不登录')
    chk('http-equiv="refresh"' not in g and '/cgi-bin/luci' not in g,
        '实桩 F①：不带 meta refresh、不强制去登录页（每秒刷新与登录循环根因已断）')
    e0=dict(env,HTTP_COOKIE='',QUERY_STRING='admin=1')
    g0=subprocess.run(['sh',T+'/www/cgi-bin/ztjm-entry'],capture_output=True,text=True,env=e0).stdout
    chk('/cgi-bin/luci' in g0,'实桩 F①b（R384）：显式后台意图未登录 → 一次 302 到 LuCI 登录页')
    e4=dict(env,HTTP_COOKIE='sysauth_http=stub; HttpOnly',QUERY_STRING='admin=1')
    g=subprocess.run(['sh',T+'/www/cgi-bin/ztjm-entry'],capture_output=True,text=True,env=e4).stdout
    chk('/luci-static/ztjm/admin.htm' in g,'实桩 F②：sysauth_http(HttpOnly) + admin=1 → 直达系统后台')
    e5=dict(env,HTTP_COOKIE='sysauth=stub',QUERY_STRING='')
    open(T+'/etc/ztjm/role','w').write('ap\n'); open(T+'/etc/ztjm/ui-entry-chosen','w').write('')
    g=subprocess.run(['sh',T+'/www/cgi-bin/ztjm-entry'],capture_output=True,text=True,env=e5).stdout
    chk('/luci-static/ztjm/ap.htm' in g,'实桩 F③：裸输根 IP + chosen+role=ap → 进 AP 界面（设计口径）')
    # ---------- G. 不变量 ----------
    E=rd(RO+'usr/sbin/ztjm-role')
    chk('R378 AP 双频全开' in E and 'R378 WDS 仅 5G' in E,'实桩 G①：AP 双频全开 / WDS 仅 5G 下发在引擎')
    chk('brightness' not in E and '/sys/class/leds' not in E,'实桩 G①：主题包零 LED sysfs 写者（灯色归固件仓）')
    C=rd(RO+'etc/config/ztjm'); chk("option ntp '172.10.10.254'" in C,'实桩 G①：NTP .254 口径未漂移')
    chk('DEPENDS:=+uci' in rd('package/ztjm-suite/Makefile'),'实桩 G②：唯一硬依赖仍为 uci')
    chk('opkg install "$PKG"' in rd('scripts/ztjm-install-offline.sh') and '零 clash' in rd('scripts/ztjm-install-offline.sh'),'实桩 G②：R408 包内不装 /www/index.html → opkg 零参数零 clash，不再 --force-overwrite')
    chk('entry_ready_check' in E.split('\trefresh)')[1].split('\n\t*)')[0],'实桩 G③：refresh 分支运行期入口自愈在')
    print('\n===== 端到端实桩：'+('全过' if ok else '有 '+str(len(problems))+' 项 FAIL')+' =====')
    for p in problems: print('  - '+p)
finally: shutil.rmtree(T,ignore_errors=True)
sys.exit(0 if ok else 1)
