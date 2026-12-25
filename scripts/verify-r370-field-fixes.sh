#!/bin/sh
# ============================================================
# R370 · 自检第 78 项：对照 6.18 实机核验意见单的运行期修复
#   ① 静态真值：STP 角色自适应 / 出厂直落 static / uci-defaults+hotplug 双触发点 /
#      开机日志 / encryption 配套 / 一轮 apply 单次重载
#   ② 实桩：假 uci 真跑 stp_eff() / apply_system_policy() / set_ip_static_baseline()
#      AP→stp=0（含 DSA 段）、WDS 主→stp=1、直落 .241/22 不先切 dhcp
#   ③ 不变量：两主件 sha / 34 项映射 / 两仓红线快照 / 主件硬断言仍命中
#   ④ 唯一日志只改增、台账与自检挂载
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,hashlib,tempfile,subprocess,shutil,json
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd()
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
U30=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role')
HOT=rd('package/ztjm-suite/files/etc/hotplug.d/iface/99-ztjm-lan-fallback')
CFG=rd('package/ztjm-role/files/etc/config/ztjm')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
LG=rd('修改日志.md'); LC=rd('scripts/local-check.sh')
LED=json.load(open('scripts/patch-ledger.json',encoding='utf-8'))
OLD='/data/workspace/r337'

def func(name):
    m=re.search(r'^'+re.escape(name)+r'\(\) \{\n(.*?)^\}',E,re.M|re.S)
    return m.group(0) if m else ''

# ---- 1. 静态真值 ----
chk(bool(func('stp_eff')) and 'master|client) echo 1 ;; *) echo 0 ;;' in func('stp_eff'),
    'R370 stp_eff：AP/首刷关 STP，WDS 主/客双路径开')
POL=E[E.index('apply_system_policy()'):E.index('# ---------- 无线 DHCP Snooping')]
chk('_se=$(stp_eff)' in POL and 'network.lan.stp=1' in POL and 'network.$d.stp=1' in POL
    and 'network.lan.stp=0' in POL and 'network.$d.stp=0' in POL,
    'apply_system_policy：角色自适应双分支，WDS 仍写 stp=1、AP 显式写 stp=0（含 DSA 段）')
chk(bool(func('set_ip_static_baseline'))
    and 'set_ip_static_baseline' in E[E.index('apply_lan_baseline()'):]
    and 'set_ip_static_baseline' in E[E.index('lan_baseline_selfcheck()'):],
    '出厂直落 static：首刷基线与 boot 自检都走 set_ip_static_baseline')
chk('/usr/sbin/ztjm-role boot >/dev/null 2>&1' in U30 and 'boot-trigger' in U30
    and '/usr/sbin/ztjm-role boot >/dev/null 2>&1' in HOT and 'boot-trigger' in HOT,
    'P0-① 双可靠触发点：uci-defaults 与 hotplug 缺标记时都补跑 boot')
chk('R370 boot 进入（触发点：uci-defaults / S96 / hotplug，三处幂等）' in E,
    '引擎 boot 开头补开机日志（便于 logread 定位）')
chk('/etc/init.d/network reload >/dev/null 2>&1' in E and '_rn=$(gv reload_network 1)' in E
    and 'else\n\t\tif need wifi;' in E,
    'P0-⑤ 减 flap：一轮 apply 最多一次重载')
chk(E.count('encryption=psk2')>=2 and E.count('encryption=none')>=2
    and 'uci -q set wireless.$w5.key="$pw"' in E,
    'P1-⑧ encryption 与 key 配套（双频 psk2 / 无密码 none）')
# 主件硬断言仍命中（不能为了改口径去动固件仓门禁）
chk("option lan_proto 'static'" in CFG and "option ntp '172.10.10.254'" in CFG
    and "option stp '1'" in CFG and "option htmode_5g 'HE160'" in CFG
    and 'grep -qF "option lan_proto \'static\'"' in I6+I5
    and 'grep -qF "option ntp \'172.10.10.254\'"' in I6+I5,
    '不变量：出厂 config 与主件 R384/R326 硬断言同口径（两仓各同步 1 文件）')
chk(h('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
    =='28e2f7206a6b349081cafe96c0089278c80aedaf35108aaad7c00bae476ede9f'
    and '34 项映射齐' in I6+I5 and 'ztjm-role refresh' in HOT,
    '6.18 主件 sha 不变 / 34 项映射不变 / hotplug refresh 硬断言仍命中')
bad=[]
for grp in ['5.4','6.18']:
    d='resources-%s/firmware-config'%grp
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if h(p)!=h(OLD+'/'+d+'/'+rel): bad.append(d+'/'+rel)
chk(not bad,'两仓红线快照逐字节未改（iperf3 消歧刻意不动）')
chk("option ntp '172.10.10.254'" in CFG and 'NTP 就是 172.10.10.254' in LG
    and "option ntp '172.10.10.241'" not in CFG,
    'R370 用户拍板：NTP 服务端就是 172.10.10.254（非 .241），出厂与主件锚点均不改')
NOW=os.path.basename(R).upper()
chk('## R370' in LG and '== 78.' in LC and 'verify-r370-field-fixes.sh' in LC
    and any(x['round']==NOW and not x['uploaded'] for x in LED['rounds'])
    and all(x['uploaded'] or x['round']<NOW for x in LED['rounds'] if x['round']!=NOW)
    and len([x for x in LED['rounds'] if not x['uploaded']])<=2
    and LED['baseline_round']=='R357',
    '唯一日志只改增 R370 / 自检第 78 项挂载 / 台账当前轮 '+NOW+' 未提交、之前轮次已提交、基线 R357')

# ---- 2. 实桩：假 uci 真跑引擎函数 ----
T=tempfile.mkdtemp(prefix='ztjm-r370-')
try:
    STATE=T+'/state'; os.makedirs(STATE)
    CF=T+'/uci.conf'; UL=T+'/uci.log'; EL=T+'/engine.log'
    fake=T+'/uci'; open(fake,'w').write('''#!/bin/sh
echo "$*" >> "$UL"
q=0; [ "$1" = "-q" ] && { q=1; shift; }
a="$1"; k="${2:-}"
case "$a" in
  get) grep "^$k=" "$CFG" 2>/dev/null | head -1 | cut -d= -f2- ;;
  set) k=${k%%=*}; v=${2#*=}; grep -v "^$k=" "$CFG" > "$CFG.n" 2>/dev/null; mv "$CFG.n" "$CFG"; echo "$k=$v" >> "$CFG" ;;
  delete|del) grep -v "^$k=" "$CFG" > "$CFG.n" 2>/dev/null; mv "$CFG.n" "$CFG" ;;
  show) sed "s/=/='/;s/$/'/" "$CFG" 2>/dev/null | grep "^network\." ;;
  commit) : ;;
esac
exit 0
'''); os.chmod(fake,0o755)
    PRE='''#!/bin/sh
STATE="%s"
ROLE="$STATE/role"
USERCFG="$STATE/user-config"
D_FIREWALL=0; D_DHCPD=0; D_IPV6=0; D_STP=1
D_IP_AP=172.10.10.241; D_MASK=255.255.252.0
log() { echo "$*" >> "$EL"; }
gv() { grep "^ztjm.global.$1=" "$CFG" 2>/dev/null | head -1 | cut -d= -f2- | grep . || echo "$2"; }
'''%(STATE)
    PRE+=func('stp_eff')+'\n'+func('apply_system_policy')+'\n'+func('set_ip_static_baseline')+'\n'
    PRE+='''case "${1:-}" in
  stp) stp_eff "$2" ;;
  policy) apply_system_policy ;;
  baseline) set_ip_static_baseline ;;
esac
exit 0
'''
    sp=T+'/run.sh'; open(sp,'w').write(PRE); os.chmod(sp,0o755)
    def run(cmd,arg='',role='ap',extra=None):
        base={'network.lan.proto':'static','network.lan.ipaddr':'192.168.1.1',
              'network.lan.netmask':'255.255.255.0','network.@device[0].name':'br-lan'}
        if extra: base.update(extra)
        open(CF,'w').write('\n'.join('%s=%s'%(k,v) for k,v in base.items())+'\n')
        open(UL,'w').write(''); open(EL,'w').write('')
        open(STATE+'/role','w').write(role+'\n')
        env=dict(os.environ,PATH=T+':'+os.environ['PATH'],UL=UL,EL=EL,CFG=CF)
        r=subprocess.run(['sh',sp,cmd,arg],capture_output=True,text=True,env=env)
        c=dict((k.strip(),v.strip()) for k,v in (l.split('=',1) for l in open(CF) if '=' in l))
        return c,open(UL).read(),open(EL).read(),r.stdout.strip(),r.returncode,r.stderr
    c,u,l,o,rc,err=run('stp','',role='ap'); chk(o=='0','实桩 stp_eff(ap) = 0（AP 单上行关 STP）')
    c,u,l,o,rc,err=run('stp','',role='master'); chk(o=='1','实桩 stp_eff(master) = 1（WDS 双路径防环）')
    c,u,l,o,rc,err=run('stp','',role='client'); chk(o=='1','实桩 stp_eff(client) = 1')
    c,u,l,o,rc,err=run('policy',role='ap')
    chk(c.get('network.lan.stp')=='0' and c.get('network.@device[0].stp')=='0'
        and 'set network.lan.stp=1' not in u,
        '实桩 apply_system_policy(AP)：network.lan 与 DSA 段都写 stp=0，不写 stp=1')
    chk('stp=0（R370 角色自适应' in l,'实桩 AP 策略日志标明角色自适应')
    c,u,l,o,rc,err=run('policy',role='master')
    chk(c.get('network.lan.stp')=='1' and c.get('network.@device[0].stp')=='1',
        '实桩 apply_system_policy(WDS 主)：双路径仍写 stp=1（含 DSA 段）')
    c,u,l,o,rc,err=run('baseline',role='ap')
    chk(c.get('network.lan.proto')=='static' and c.get('network.lan.ipaddr')=='172.10.10.241'
        and c.get('network.lan.netmask')=='255.255.252.0'
        and 'set network.lan.proto=dhcp' not in u,
        '实桩 set_ip_static_baseline：直落 static .241/22，不先切 dhcp（P0-⑥）')
    chk(os.path.isfile(STATE+'/lan-fallback')
        and 'ip=172.10.10.241' in open(STATE+'/lan-fallback').read(),
        '实桩 直落仍写 lan-fallback 真值（hotplug/lan_fallback_check 后续可用）')
    # 用户值优先：已是同段自定义地址时，自检不抢（静态断言在引擎里核）
    chk("[ -f \"$USERCFG\" ] && return 0" in E[E.index('lan_baseline_selfcheck()'):],
        '不变量：boot 自检遇 user-config 立即返回，用户值永远优先')
finally: shutil.rmtree(T,ignore_errors=True)

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R370 复核通过：STP 角色自适应 / 出厂直落 .241/22 / 双触发点 / 加密配套 / 主件与快照不变量 端到端实桩全部可复验')
PY
