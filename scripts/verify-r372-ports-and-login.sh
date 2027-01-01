#!/bin/sh
# ============================================================
# R372 · 自检第 80 项：6.18 实机截图三问题
#   ① 网口只列 br-lan 桥成员真值（4 个实际内网口），排除 eth1 conduit / wan / 虚拟桥
#   ② speed=-1 / <=0 / 非数字一律 null→--，绝不渲染 "-1M 全双工" 假值
#   ③ login-pending 标记让登录回流必进系统后台，不被 chosen 弹回 AP（循环）
#   含端到端实桩：假 sysfs 树真跑 ports 段 + 真跑 ztjm-entry 五形态
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,json,subprocess,tempfile,shutil,hashlib
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
D=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
JS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
    'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
E=rd('package/ztjm-suite/files/www/cgi-bin/ztjm-entry')
LG=rd('修改日志.md'); LC=rd('scripts/local-check.sh')
LED=json.load(open('scripts/patch-ledger.json',encoding='utf-8'))

# ---- 1. 静态断言 ----
chk('/sys/class/net/br-lan/brif/*' in D and 'port_list()' in D,
    'ports 段以 br-lan 桥成员真值为首选（不按 eth/wan/lan 名字猜口）')
chk("grep -E '^lan[0-9]+$'" in D and "grep -E '^eth[0-9]+$'" in D,
    '无桥成员时 lan[0-9]* → eth[0-9]* 两级只读回退')
chk('case "$sp" in null|\'\'|-*|0|0.*) sp=null ;; esac' in D,
    '后端 speed 负值 / 0 / null 一律 null（不把 -1 输出成数值）')
chk('br-*|wlan*|wifi*|ath*|gre*|gretap*|erspan*)' in D,
    '排除虚拟桥 / 无线口 / gre 隧道')
for p in JS:
    chk('Number(r.speed_mbps) <= 0' in rd(p), 'JS '+os.path.basename(os.path.dirname(p))+'/'+os.path.basename(p)+' <=0 视作 NA')
chk(len(set(h(p) for p in JS))==1,'三份 ztjm.js 逐字节一致（防副本漂移）')
chk('-1M' not in ''.join(rd(p) for p in JS),'界面侧无 "-1M 全双工" 假值字样')
chk(': > "$STATE/login-pending" 2>/dev/null' in E and 'INTENT=0' in E
    and 'rm -f "$STATE/login-pending"' in E and 'SKIP_ROLE=1' in E,
    'ztjm-entry（R384）后台意图写标记 / 已登录消费标记并跳过角色分流')
chk('[ "${SKIP_ROLE:-0}" != "1" ]' in E and 'master|client) TGT=/luci-static/ztjm/wds.htm' in E,
    'R384 裸根 IP 按 role 真值分流，显式后台意图优先')
chk('*admin=1*|*cgi-bin/luci*|*ztjm/login.htm*) TGT=$ADMIN' in E,
    'R368 后台优先分支（admin=1 / referer）保留未删')
chk('*sysauth_http=*' in E and '"authed":true' in D.replace("'",''),
    'R373 cookie 双名同口径 / authed 服务端真值（6.18 ucode LuCI + HttpOnly 场景）')
NOW=os.path.basename(os.getcwd()).upper()
chk('## R372' in LG and '== 80.' in LC and 'verify-r372-ports-and-login.sh' in LC
    and any(x['round']==NOW and not x['uploaded'] for x in LED['rounds'])
    and all(x['uploaded'] or x['round']<NOW for x in LED['rounds'] if x['round']!=NOW)
    and len([x for x in LED['rounds'] if not x['uploaded']])<=2
    and LED['baseline_round']=='R357',
    '唯一日志只改增 R372 / 自检第 80 项挂载 / 台账当前轮 '+NOW+' 未提交、之前轮次已提交、基线 R357')
chk('自检 80 项 PASS' in LG and '52' in LG,'现行实证数字推进 80/52')

# ---- 2. 实桩 A：假 sysfs 树真跑 ports 段 ----
T=tempfile.mkdtemp(prefix='ztjm-r372-')
try:
    NET=T+'/sys/class/net'; os.makedirs(NET)
    def mkdev(name,speed=None,op='down',mac='00:11:22:33:44:55'):
        d=NET+'/'+name; os.makedirs(d,exist_ok=True)
        if speed is not None: open(d+'/speed','w').write(str(speed))
        open(d+'/operstate','w').write(op); open(d+'/address','w').write(mac)
    # 6.18 DSA 实机形态：br-lan 桥成员 lan1..lan4；eth1 是 conduit；wan 独立
    for n in ['lan1','lan2','lan3','lan4']: mkdev(n,-1,'down')
    mkdev('eth1',1000,'up'); mkdev('wan',-1,'down'); mkdev('br-lan',None,'up')
    os.makedirs(NET+'/br-lan/brif')
    for n in ['lan1','lan2','lan3','lan4']:
        os.symlink(NET+'/'+n,NET+'/br-lan/brif/'+n)
    # 截取 ports 段（含 port_list 定义），替换 sysfs 根，补 jstr
    start=D.index('# R304 / R372：只列"实际内网物理网口"真值')
    end=D.index("printf '],'",start)
    block=D[start:end].replace('/sys/class/net',NET)
    jstr=D[D.index('jstr() {'):D.index('kv_s() {')]
    sp=T+'/ports.sh'
    open(sp,'w').write('#!/bin/sh\n'+jstr+'first=1\nprintf \'{"ports":[\'\n'+block+'printf \']}\'\n')
    os.chmod(sp,0o755)
    out=subprocess.run(['sh',sp],capture_output=True,text=True)
    chk(out.returncode==0,'实桩 A ports 段真跑无 shell 错误'+((' :: '+out.stderr[:120]) if out.stderr.strip() else ''))
    try: obj=json.loads(out.stdout)
    except Exception as ex: obj={'ports':[]}; print('  JSON解析:',ex,out.stdout[:300])
    ports=obj['ports']
    names=[p['name'] for p in ports]
    chk(names==['lan1','lan2','lan3','lan4'],'实桩 A 只出 4 个实际内网物理口：'+str(names))
    chk('eth1' not in names and 'wan' not in names and 'br-lan' not in names,
        '实桩 A 排除 DSA conduit eth1 / 编译期 wan / 虚拟桥 br-lan')
    chk(all(p['speed_mbps'] is None for p in ports),
        '实桩 A speed=-1 一律 null（页面 --，无 -1M 假值）')
    chk('-1M' not in out.stdout and '"speed_mbps":-1' not in out.stdout,
        '实桩 A 输出文本不含 -1 / -1M')
    # 形态二：一个口真插线 1.0G、其余 down
    open(NET+'/lan1/speed','w').write('1000'); open(NET+'/lan1/operstate','w').write('up')
    out2=subprocess.run(['sh',sp],capture_output=True,text=True)
    o2=json.loads(out2.stdout)
    chk([p['speed_mbps'] for p in o2['ports']]==[1000,None,None,None],
        '实桩 A 真实 1000M 保留数值、其余 down 口仍 null（不补假值、不隐藏真实口）')
    # 形态三：无桥成员 → lan[0-9]* 回退
    shutil.rmtree(NET+'/br-lan/brif')
    out3=subprocess.run(['sh',sp],capture_output=True,text=True)
    n3=[p['name'] for p in json.loads(out3.stdout)['ports']]
    chk(n3==['lan1','lan2','lan3','lan4'],'实桩 A 无桥成员时 lan[0-9]* 回退仍只 4 口：'+str(n3))

    # ---- 3. 实桩 B：真跑 ztjm-entry 五形态 ----
    STATE=T+'/state'; os.makedirs(STATE)
    WWW=T+'/www'; os.makedirs(WWW+'/luci-static/ztjm')
    for pg in ['ap','wds','admin']: open(WWW+'/luci-static/ztjm/'+pg+'.htm','w').write('<html>ztjm</html>')
    c=E.replace('STATE=/etc/ztjm','STATE='+STATE).replace('WWW=/www','WWW='+WWW)
    cp=T+'/ztjm-entry'; open(cp,'w').write(c); os.chmod(cp,0o755)
    def go(cookie='sysauth=stub',qs='',ref=''):
        r=subprocess.run(['sh',cp],capture_output=True,text=True,
            env=dict(os.environ,HTTP_COOKIE=cookie,QUERY_STRING=qs,HTTP_REFERER=ref))
        m=re.search(r'Location: (\S+)',r.stdout)
        return (m.group(1) if m else ''),r.stdout
    open(STATE+'/ui-entry-chosen','w').write(''); open(STATE+'/role','w').write('ap\n')
    # ① R384 裸根 IP 未登录 → 默认 AP 界面（不登录）
    loc,out=go(cookie='')
    chk(loc=='/luci-static/ztjm/ap.htm' and not os.path.exists(STATE+'/login-pending'),
        '实桩 B ① 裸根 IP 未登录 → 默认 AP 界面，不写 login-pending')
    # ①b 显式后台意图未登录 → LuCI 登录页 + 写标记
    loc,out=go(cookie='',qs='admin=1')
    chk(loc=='/cgi-bin/luci' and os.path.isfile(STATE+'/login-pending'),
        '实桩 B ①b 显式后台意图 ?admin=1 未登录 → LuCI 登录页并写标记')
    # ② 登录回流（login-pending 标记在）→ 必进后台，标记消费
    loc,out=go()
    chk(loc=='/luci-static/ztjm/admin.htm' and not os.path.exists(STATE+'/login-pending'),
        '实桩 B ② 登录回流 → 系统后台（不被角色分流弹回 AP），标记已消费')
    # ③ 标记消费后裸输根 IP → chosen 生效回 AP
    loc,out=go()
    chk(loc=='/luci-static/ztjm/ap.htm','实桩 B ③ 之后裸输根 IP 才按 chosen 进 AP 界面（设计口径不破）')
    # ④ ?admin=1 仍进后台
    loc,out=go(qs='admin=1')
    chk(loc=='/luci-static/ztjm/admin.htm','实桩 B ④ ?admin=1 显式后台入口仍可达')
    # ⑤ WDS 角色不被标记误伤
    open(STATE+'/role','w').write('master\n'); loc,out=go()
    chk(loc=='/luci-static/ztjm/wds.htm','实桩 B ⑤ WDS 主裸根入口仍按 chosen 落 wds.htm')
    # ⑥ R384 二次访问裸根仍按角色进 AP 界面，不产生登录循环
    go(cookie=''); loc,out=go()
    chk(loc=='/luci-static/ztjm/wds.htm','实桩 B ⑥ 二次裸根访问按当前角色 master 进 WDS 界面，无登录循环')
    go(qs='admin=1',cookie=''); loc,out=go()
    chk(loc=='/luci-static/ztjm/admin.htm','实桩 B ⑥b 二次登录仍进后台（不被弹回 AP）')
    chk('http-equiv="refresh"' not in out and 'no-store' in out,
        '实桩 B 单次 302 无 meta 回环 / 禁缓存')
    # ⑦ R373 两仓建议：sysauth_http + HttpOnly 语义（CGI 端由 uhttpd 传 HTTP_COOKIE，等价可读）
    open(STATE+'/role','w').write('ap\n')   # ⑤ 曾切成 master，这里复位为 ap 再测
    l7,o7=go(cookie='sysauth_http=stub')
    chk(l7!='/cgi-bin/luci' and l7=='/luci-static/ztjm/ap.htm',
        '实桩 B ⑦ sysauth_http 已登录不再被判未登录无限 302（裸根入口按 chosen 落模式页）')
    go(cookie='sysauth_http=stub'); l8,o8=go(cookie='sysauth_http=stub',qs='admin=1')
    chk(l8=='/luci-static/ztjm/admin.htm',
        '实桩 B ⑦ sysauth_http + 显式后台入口 → 系统后台（6.18 ucode LuCI 形态）')
    # ⑧ R384 Referer 断链：显式后台意图写标记后，断链回流仍落后台，不依赖 HTTP_REFERER
    go(cookie='',qs='admin=1'); l9,o9=go(ref='')
    chk(l9=='/luci-static/ztjm/admin.htm',
        '实桩 B ⑧ Referer 断链（index.html meta refresh 后为空）仍落后台，不依赖 HTTP_REFERER')
finally: shutil.rmtree(T,ignore_errors=True)

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R372 复核通过：桥成员真值 4 口 / -1M 假值消除 / login-pending 后台优先不循环 端到端实桩全部可复验')
PY
