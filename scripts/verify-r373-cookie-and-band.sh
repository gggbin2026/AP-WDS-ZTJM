#!/bin/sh
# ============================================================
# R373 · 自检第 81 项：两仓建议收敛
#   ① 三处 cookie 口径统一（sysauth / sysauth_http，与 admin_gate() 同）
#   ② authed 服务端真值（13 段名称不变、零新增请求）+ 三份 JS 优先读 authed
#   ③ 5G/2.4G 频段真值驱动（不写死 @wifi-iface[0]=5G / radio1=5G / radio0=2.4G）
#   ④ LED 注释改为编译期 DTS 归一、零运行期 sysfs 写者
#   ⑤ lan_baseline_selfcheck 的 dhcp 早退加固 + 可验收日志
#   ⑥ 验收串 / 唯一日志 / 台账
#   含端到端实桩：假 uci+iwinfo 真跑 w5_iface / w24_iface、CGI sysauth_http 形态、
#   假 uci+ip 真跑 lan_baseline_selfcheck 的 dhcp 残留回落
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
E=rd('package/ztjm-suite/files/www/cgi-bin/ztjm-entry')
G=rd('package/ztjm-role/files/www/cgi-bin/ztjm-role')
ENG=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
CFG=rd('package/ztjm-role/files/etc/config/ztjm')
GEN=rd('scripts/gen-release-notes.sh')
JS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
    'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
LG=rd('修改日志.md'); LC=rd('scripts/local-check.sh')
LED=json.load(open('scripts/patch-ledger.json',encoding='utf-8'))
S80=rd('scripts/verify-r372-ports-and-login.sh')

# ---- 1. cookie 三处同口径 ----
chk('*sysauth=*|*sysauth_http=*) return 0' in G,'ztjm-role CGI admin_gate() 认双名（基线）')
chk('*sysauth=*|*sysauth_http=*) : ;;' in E,'ztjm-entry ① 登录闸与 admin_gate() 同口径认双名')
for p in JS:
    chk('sysauth(?:_http)?=' in rd(p) and 'ztjmAuthed' in rd(p),
        'JS '+os.path.basename(os.path.dirname(p))+' 双名回退 + ztjmAuthed 服务端真值优先')
chk(len(set(h(p) for p in JS))==1,'三份 ztjm.js 逐字节一致')

# ---- 2. authed 服务端真值 ----
chk('printf \',"authed":true\'' in D and 'printf \',"authed":false\'' in D,
    'ztjm-data.sh system 段新增 authed 真值（CGI 读 HTTP_COOKIE，可判 HttpOnly）')
chk('"need_wds_passwd_change"' in D and 'printf \'"system":{\'' in D,
    '13 段名称不变、默认密码三 flag 仍在 system 段')
chk('wget' not in D.split('printf \'"system":{\'')[1][:600] and 'crontab' not in D,
    'authed 不新增请求 / 定时器 / 常驻')
for p in JS:
    s=rd(p)
    chk('if (S.authed === true) return true;' in s and 'if (S.authed === false) return false;' in s,
        'JS '+os.path.basename(os.path.dirname(p))+' authed 优先、缺失才回退本地 cookie')
    chk('ztjmCache(d); fillPortCards(d);' in s and 'window.ZTJM_DATA' in s,
        'JS '+os.path.basename(os.path.dirname(p))+' 批量响应挂缓存（同一份对象，零新增请求）')
    chk('rows.forEach(function (r)' in s and 'slice(0, 12)' not in s,
        'JS '+os.path.basename(os.path.dirname(p))+' 按真值行数渲染、无 slice 硬上限')

# ---- 3. 频段真值驱动 ----
chk('w5_iface()' in D and 'radio_band' in D and 'iwinfo "$(radio_dev "$d")" info' in D,
    'R429：w5_iface 按 band/hwmode/iwinfo 频段真值找 5G 段，入参走 radio_dev 真值映射')
chk('W5_IF="$(w5_iface)"' in D and 'V_HT_MHZ="$(ht_mhz "$WL_IF")"' in D,
    'V_HT_MHZ 不再写死 radio1，取 5G 真值段 device')
chk('W24_IF="$(w24_iface)"' in D and 'W24_DEV="$(uci -q get "$W24_IF.device"' in D
    and 'V24_ht="$(ht_mhz "$W24_DEV")"' in D,
    '2.4G 设备真值驱动，V24_ht 不再写死 radio0')
chk('iwinfo "$R24_DEV" info' in D and 'iw dev "$R24_DEV" station dump' in D
    and 'iwinfo "$R24_DEV" txpower' in D and 'R24_DEV="$(radio_dev "$W24_DEV")"' in D,
    'R429：w24_info / w24_assoc / w24_txpower 全走 radio_dev 映射后的真值设备')
chk('uci -q get "$W5_IF".ssid' in D and 'uci -q get "$W5_IF".mode' in D
    and 'uci -q get "$W5_IF".wds' in D,
    '4 处 @wifi-iface[0] 已改走 W5_IF 真值段')
chk('radio_count()' in D,'radio_count 动态段数口径保留')

# ---- 4. LED 注释 ----
chk('编译期归一' in CFG and '不写 sysfs' in CFG and '固件仓开机 LED 脚本执行' not in CFG,
    'led_boot 注释改为 DTS 编译期归一、主题包不点灯不写 sysfs')
chk('brightness' not in ENG.replace('#',''),
    'ztjm-role 引擎零 brightness 写者（不新增运行期点灯逻辑）')
chk('固件仓开机 LED 脚本' not in GEN,'发版说明不再写"固件仓开机 LED 脚本"')

# ---- 5. dhcp 早退加固 + 可验收日志 ----
chk('R373：proto=dhcp 不再一律早退' in ENG and '192.168.1.*|169.254.*' in ENG,
    'lan_baseline_selfcheck dhcp 形态按运行态真值判，排除 169.254 与旧静态残留')
chk('lan_landing_log()' in ENG and 'R373 LAN 基线落地: uci=' in ENG
    and 'lan_landing_log' in ENG.split('refresh "$r"')[1][:120],
    '可验收日志同时写 uci 与 ip a 两侧真值，挂在 boot 收敛链')
chk('set_ip_static_baseline' in ENG and 'apply_lan_pending' in ENG and 'sync_lan_runtime()' in ENG,
    '回落仍走既有 set_ip_static_baseline → apply_lan_pending → sync_lan_runtime 链')
chk('option ntp \'172.10.10.254\'' in CFG and 'dhcp_fallback|static' in ENG,
    'NTP .254 结案不改、lan_proto 出厂真值不动')

# ---- 6. 验收串 / 日志 / 台账 / 两场景 ----
chk('grep -o authed' in GEN and 'wifi status' in GEN and '/sys/class/leds/*' in GEN,
    '发版说明补会话 / 无线 / LED 验收串')
chk('sysauth_http=stub' in S80 and 'Referer 断链' in S80,
    '第 80 项护栏补 sysauth_http 与 Referer 断链两场景')
NOW=os.path.basename(os.getcwd()).upper()
chk('## R373' in LG and '== 81.' in LC and 'verify-r373-cookie-and-band.sh' in LC
    and any(x['round']=='R373' and x['uploaded'] for x in LED['rounds'])
    and any(x['round']==os.path.basename(os.getcwd()).upper() and not x['uploaded'] for x in LED['rounds'])
    and all(x['uploaded'] or x['round']<NOW for x in LED['rounds'] if x['round']!=NOW)
    and LED['baseline_round']=='R357',
    '唯一日志 R373 段保留 / 自检第 81 项挂载 / R373 已由累计包覆盖、当前轮未提交、基线 R357')
chk('自检 81 项 PASS' in LG and '53' in LG,'现行实证数字推进 81/53')

# ---- 7. 实桩 A：假 uci / iwinfo 真跑 w5_iface / w24_iface ----
T=tempfile.mkdtemp(prefix='ztjm-r373-')
try:
    binT=T+'/bin'; os.makedirs(binT)
    cfg=T+'/wireless.conf'
    def setcfg(lines): open(cfg,'w').write('\n'.join(lines)+'\n')
    UCI=binT+'/uci'; open(UCI,'w').write('''#!/bin/sh
# 极简 uci 桩：show wireless / get <section>.<key>
CFG="'''+cfg+'''"
case "$*" in
  *"show wireless"*) cat "$CFG" ;;
  *"get "*)
    for a in "$@"; do k="$a"; done
    sec="${k%.*}"; key="${k##*.}"
    # 支持 wireless.@wifi-iface[N].device
    awk -v s="$sec" -v k="$key" '
      { i=index($0,"="); sec2=substr($0,1,i-1); val=substr($0,i+1);
        if (sec2==s"."k) { print val; exit } }' "$CFG"
    ;;
esac
exit 0
'''); os.chmod(UCI,0o755)
    IW=binT+'/iwinfo'; open(IW,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(IW,0o755)
    def extract(fn):
        a=D.index(fn+'() {'); b=D.index('\n}',a)+2
        return D[a:b]
    def run_case(lines,which):
        setcfg(lines)
        code='#!/bin/sh\nPATH="'+binT+':$PATH"\n'+extract('w5_iface')+'\n'+extract('w24_iface')+'\n'
        if which=='w5': code+='W24_FALLBACK=""; W5_IF="$(w5_iface)"; printf "%s" "$W5_IF"\n'
        else: code+='W24_FALLBACK=""; W5_IF="$(w5_iface)"; W24_IF="$(w24_iface)"; printf "%s" "$W24_IF"\n'
        p=T+'/t.sh'; open(p,'w').write(code); os.chmod(p,0o755)
        return subprocess.run(['sh',p],capture_output=True,text=True).stdout.strip()
    # 形态①：实机 6.18 —— iface[0]=radio0(2.4G)、iface[1]=radio1(5G)
    L=['wireless.radio0.band=2g','wireless.radio0.hwmode=11g','wireless.radio0.htmode=HE20',
       'wireless.@wifi-iface[0].device=radio0',
       'wireless.radio1.band=5g','wireless.radio1.hwmode=11a','wireless.radio1.htmode=HE160',
       'wireless.@wifi-iface[1].device=radio1']
    chk(run_case(L,'w5')=='wireless.@wifi-iface[1]',
        '实桩 A 形态①（radio0=2.4G / radio1=5G）w5_iface 取到 5G 段 iface[1]（不误取 iface[0]）')
    chk(run_case(L,'w24')=='wireless.@wifi-iface[0]',
        '实桩 A 形态① w24_iface 取到 2.4G 段 iface[0]')
    # 形态②：radio0=5G、radio1=2.4G（倒序，专治"写死 radio0=2.4G"）
    L2=['wireless.radio0.band=5g','wireless.radio0.hwmode=11a','wireless.radio0.htmode=HE160',
        'wireless.@wifi-iface[0].device=radio0',
        'wireless.radio1.band=2g','wireless.radio1.hwmode=11g','wireless.radio1.htmode=HE40',
        'wireless.@wifi-iface[1].device=radio1']
    chk(run_case(L2,'w5')=='wireless.@wifi-iface[0]',
        '实桩 A 形态②（radio0=5G 倒序）w5_iface 取到 iface[0]')
    chk(run_case(L2,'w24')=='wireless.@wifi-iface[1]',
        '实桩 A 形态② w24_iface 不再写死 radio0，取到 2.4G 段 iface[1]')

    # ---- 8. 实桩 B：CGI sysauth_http 形态 ----
    STATE=T+'/state'; os.makedirs(STATE); WWW=T+'/www'; os.makedirs(WWW+'/luci-static/ztjm')
    for pg in ['ap','wds','admin']: open(WWW+'/luci-static/ztjm/'+pg+'.htm','w').write('<html>ztjm</html>')
    c=E.replace('STATE=/etc/ztjm','STATE='+STATE).replace('WWW=/www','WWW='+WWW)
    cp=T+'/ztjm-entry'; open(cp,'w').write(c); os.chmod(cp,0o755)
    def go(cookie='',qs='',ref=''):
        r=subprocess.run(['sh',cp],capture_output=True,text=True,
            env=dict(os.environ,HTTP_COOKIE=cookie,QUERY_STRING=qs,HTTP_REFERER=ref))
        m=re.search(r'Location: (\S+)',r.stdout)
        return (m.group(1) if m else ''),r.stdout
    open(STATE+'/ui-entry-chosen','w').write(''); open(STATE+'/role','w').write('ap\n')
    l,o=go(cookie='sysauth_http=stub')
    chk(l=='/luci-static/ztjm/ap.htm' and l!='/cgi-bin/luci',
        '实桩 B sysauth_http 已登录 → 不 302 回登录页，按 chosen 落 AP 界面')
    l,o=go(cookie='sysauth_http=stub',qs='admin=1')
    chk(l=='/luci-static/ztjm/admin.htm','实桩 B sysauth_http + ?admin=1 → 系统后台')
    go(cookie='',qs='admin=1'); l,o=go(cookie='sysauth_http=stub',ref='')
    chk(l=='/luci-static/ztjm/admin.htm',
        '实桩 B R384 sysauth_http + Referer 断链 → login-pending 落系统后台（不循环）')

    # ---- 9. 实桩 C：dhcp 残留回落（假 uci / ip） ----
    ULOG=T+'/uci.log'; ILOG=T+'/ip.state'
    open(ILOG,'w').write('    inet 192.168.1.1/24 brd 192.168.1.255 scope global br-lan\n')
    FU=binT+'/uci2'; open(FU,'w').write('''#!/bin/sh
CFG="'''+T+'''/net.conf"
case "$*" in
  *"get network.lan.proto") grep '^proto=' "$CFG" | cut -d= -f2 ;;
  *"get network.lan.ipaddr") grep '^ipaddr=' "$CFG" | cut -d= -f2 ;;
  *"get network.lan.netmask") grep '^netmask=' "$CFG" | cut -d= -f2 ;;
  *"get network.lan.device") echo br-lan ;;
  *"set "*|*"commit "*|*"delete "*) echo "$*" >> "'''+ULOG+'''" ;;
  "get ztjm."*) : ;;
esac
exit 0
'''); os.chmod(FU,0o755)
    FI=binT+'/ip2'; open(FI,'w').write('''#!/bin/sh
case "$1 $2" in
  "-4 addr") cat "'''+ILOG+'''" ;;
esac
exit 0
'''); os.chmod(FI,0o755)
    open(T+'/net.conf','w').write('proto=dhcp\nipaddr=\nnetmask=255.255.252.0\n')
    # 取 lan_baseline_selfcheck 函数体，桩化 gv / log / commit_all / set_ip_static_baseline / apply_lan_pending / lan_landing_log
    a=ENG.index('lan_baseline_selfcheck() {'); b=ENG.index('\n}',a)+2
    body=ENG[a:b]
    stub='''#!/bin/sh
PATH="'''+binT+''':$PATH"
USERCFG="'''+T+'''/no-usercfg"
STATE="'''+STATE+'''"
D_IP_AP=172.10.10.241; D_MASK=255.255.252.0
log() { echo "$*" >> "'''+T+'''/role.log"; }
gv() { echo "$2"; }
commit_all() { echo COMMIT >> "'''+ULOG+'''"; }
set_ip_static_baseline() { echo SET_STATIC_BASELINE >> "'''+ULOG+'''"; }
apply_lan_pending() { echo APPLY_PENDING >> "'''+ULOG+'''"; }
lan_landing_log() { echo LANDING_LOG >> "'''+ULOG+'''"; }
uci() { "'''+FU+'''" "$@"; }
ip() { "'''+FI+'''" "$@"; }
'''+body+'\nlan_baseline_selfcheck\n'
    p=T+'/c.sh'; open(p,'w').write(stub); os.chmod(p,0o755)
    open(ULOG,'w').write(''); open(T+'/role.log','w').write('')
    rc=subprocess.run(['sh',p],capture_output=True,text=True)
    ul=open(ULOG).read()
    chk(rc.returncode==0 and 'SET_STATIC_BASELINE' in ul and 'COMMIT' in ul and 'APPLY_PENDING' in ul,
        '实桩 C proto=dhcp + 运行态 192.168.1.1/24 残留 → 直落 static / commit / 串行同步（不再早退）')
    chk('R373 LAN 自检' in open(T+'/role.log').read(),'实桩 C 留 R373 LAN 自检可验收日志')
    # 上游真 DHCP（别的网段）→ 保留不抢
    open(ILOG,'w').write('    inet 10.0.0.55/24 brd 10.0.0.255 scope global br-lan\n'); open(ULOG,'w').write(''); open(T+'/role.log','w').write('')
    rc2=subprocess.run(['sh',p],capture_output=True,text=True)
    chk('SET_STATIC_BASELINE' not in open(ULOG).read(),
        '实桩 C 上游真 DHCP 给了别的网段地址 → 保留不抢（设计口径不破）')
finally: shutil.rmtree(T,ignore_errors=True)

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R373 复核通过：cookie 三处同口径 / authed 服务端真值 / 5G·2.4G 真值驱动 / LED 注释 / dhcp 早退加固 端到端实桩全部可复验')
PY
