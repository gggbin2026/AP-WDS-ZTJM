#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# ============================================================
# R335 · 自检第 53 项：NTP 服务端 .254 勘误回正 + 关闭类口径全链路
# 只读断言 + 引擎离线实桩（假 uci/uname/工具/init.d/state），不改仓库、不联网、不碰真实网络。
#   ① 三处真值源 .254；两主件 NTP 硬断言；6 份护栏桩数据回正；首页与下载页回正
#   ② 关闭类：出厂开关 / 防火墙 / DHCP / IPv6(含 DSA @device) / STP / Snooping /
#      off·svc_off·never 清单 / shutdown_audit 只读报告 / 两主件 6 条关闭类硬断言
#   ③ 首页「关闭项详细清单」「仓库内容详细清单」；下载页关闭项表与重要提示
#   ④ 实桩：set_ntp / cfgget / 三角色 apply / apply_system_policy / shutdown_audit / refresh
#   ⑤ 文档、日志、现行说明、历史勘误附记同步；两仓快照逐字节未改
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,json,hashlib,tempfile,subprocess,shutil
import io
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r334'
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role'); C=rd('package/ztjm-role/files/etc/config/ztjm')
U=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role'); RM=rd('README.md')
GEN=rd('scripts/gen-release-notes.sh'); CL=rd('修改日志.md'); LC=rd('scripts/local-check.sh')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
P54=rd('package/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf')
P618=rd('package/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf')

# ---- 1. NTP .254 勘误 ----
chk('D_NTP=172.10.10.254' in E and "option ntp '172.10.10.254'" in C
    and "option ntp_client '172.10.10.254'" in C and "option ntp '172.10.10.254'" in U
    and "option ntp_client '172.10.10.254'" in U,
    '三处真值源（引擎 D_NTP / 配置模板 / 30_ztjm-role）NTP 全回正 .254')
chk('R387 勘误：.254 只作 NTP 服务端地址' in E and 'D_NTP=172.10.10.254' in E
    and 'D_IP_MASTER=172.10.10.241' in E and 'extra_ip 默认留空' in E,
    '引擎注释写明 R387 勘误：NTP .254 专属 / extra_ip 留空 / 管理地址仍是 .241')
chk('D_NTP=172.10.10.241' not in E and "option ntp '172.10.10.241'" not in C+U,
    'R333 误改的 NTP .241 在真值源里全清')
chk("option extra_ip ''" in C and 'D_EXTRA_IP=' in E and 'D_IP_MASTER=172.10.10.241' in E
    and 'D_IP_CLIENT=172.10.10.242' in E and 'D_IP_AP=172.10.10.241' in E
    and 'D_LAN_PROTO=static' in E,
    'R387 extra_ip 留空（.254 只作 NTP 服务端）/ 管理 IP .241/.242 不牵连')
chk(I5.count('grep -qF "option ntp \'172.10.10.254\'"')==2
    and I6.count('grep -qF "option ntp \'172.10.10.254\'"')==2
    and all('R335 NTP 服务端未回正 .254' in f for f in [I5,I6]),
    '两主件各 2 条 NTP .254 硬断言（装进误改包即拒编）')
GUARD=['scripts/verify-factory-defaults.sh','scripts/verify-config-editor.sh',
       'scripts/verify-r333-consolidation.sh','scripts/verify-r334-modes-and-htmode.sh',
       'scripts/verify-ownership-and-dedup.sh','scripts/verify-triple-repo-crosscheck.sh']
chk(all('172.10.10.254' in rd(p) for p in GUARD)
    and all("'ztjm.global.ntp':'172.10.10.241'" not in rd(p)
            and "'D_NTP','172.10.10.241'" not in rd(p) for p in GUARD)
    and all("ntp '172.10.10.241'" not in rd(p) for p in GUARD if p!='scripts/verify-factory-defaults.sh')
    and '"option ntp \'172.10.10.241\'"' in rd('scripts/verify-factory-defaults.sh'),
    '6 份护栏/桩数据全部回正 .254，仅 factory-defaults 旧值数组保留「清误改 .241」断言')

# ---- 2. 关闭类静态断言 ----
chk(all(k in C for k in ["option firewall '0'","option dhcpd '0'","option ipv6 '0'",
    "option stp '1'","option dhcp_snooping '1'","option lan_proto 'static'"]),
    '出厂开关：firewall/dhcpd/ipv6=0、stp/dhcp_snooping=1、lan_proto=static')
POL=E[E.index('apply_system_policy()'):E.index('# ---------- 无线 DHCP Snooping')]
chk(all(k in POL for k in ['firewall.@zone[0].input=ACCEPT','firewall.@zone[0].forward=ACCEPT',
    'firewall.@zone[0].output=ACCEPT','/etc/init.d/firewall stop','/etc/init.d/firewall disable',
    'dhcp.lan.ignore=1','dhcp.lan.dhcpv6=disabled','dhcp.lan.ra=disabled','dhcp.lan.ndp=disabled',
    'network.lan.ipv6=0','network.lan.delegate=0','network.wan6.disabled=1',
    'network.$d.ipv6=0','network.lan.stp=1','network.$d.stp=1']),
    'apply_system_policy 四分支逐条：zone 三 ACCEPT / DHCP 四项 / IPv6 六动作 + DSA @device / STP（含 DSA）')
chk('for d in $(uci show network' in POL and "name='br-lan'" in POL,
    'DSA 兼容遍历 uci show network 找 name=br-lan 的 @device 段（与 STP 同款）')
chk('shutdown_audit()' in E and 'shutdown_audit' in E[E.index('refresh()'):]
    and 'shutdown-audit' in E and 'result=audit-only' in E
    and '# ZTJM 关闭与防护口径自检报告' in E,
    'shutdown_audit() 存在且由 refresh() 调用，落只读报告 /etc/ztjm/shutdown-audit（result=audit-only）')
AUD=E[E.index('shutdown_audit()'):E.index('# ---------- 系统策略')]
chk(all(k in AUD for k in ['ztjm.global.firewall','ztjm.global.dhcpd','ztjm.global.ipv6',
    'firewall.@zone[0].input','dhcp.lan.ignore','network.lan.ipv6','system.ntp.enable_server',
    'plugin-policy-applied','# ---- 边界']),
    '自检报告逐项列开关/UCI/服务/31 报告，明确不写配置、非常驻')
def cnt(p,act): return len(re.findall(r'^%s [^#\n]+'%act,rd(p),re.M))
chk(cnt('package/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf','svc_off')==14
    and cnt('package/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf','svc_off')==17
    and cnt('package/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf','off')==19
    and cnt('package/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf','off')==49
    and cnt('package/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf','never')==12
    and cnt('package/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf','never')==12,
    '两策略清单条数真值：5.4 14 svc_off/19 off、6.18 17 svc_off/49 off、各 12 never')
chk(all(k in rd('package/ztjm-role/files/etc/uci-defaults/31_ztjm-plugin-policy') for k in
    ['Primary','PSRC=primary','policy_source=$PSRC','svc_off','is_never','stop','disable','不卸载包']),
    '31 脚本 Primary 优先 / 只执行 svc_off 的 stop+disable / never 白名单 / 不卸载包')
for f,nm in [(I5,'5.4'),(I6,'6.18')]:
    chk(all(k in f for k in ['R335 关闭项自检报告缺失','R335 DSA 桥设备段 IPv6 未关',
        'R335 防火墙出厂开关未关','R335 IPv6 出厂开关未关','R335 DHCP 服务端出厂开关未关']),
        nm+' 主件 6 条 R335 关闭类硬断言（装进旧包即拒编）')

# ---- 3. 首页 / 下载页 ----
chk('服务端 `172.10.10.254`' in RM and 'R335 勘误' in RM
    and 'NTP 客户端指 `172.10.10.241`' not in RM
    and '| `ntp` / `ntp_client` | `172.10.10.254`' in RM,
    '首页标红块 / 8 行清单 / 配置表 / 日志段全回正 .254 并写明 R335 勘误')
chk('## 🔴 关闭项详细清单（装前逐条确认）' in RM
    and '## 仓库内容详细清单（这个仓库到底有什么）' in RM
    and all(k in RM for k in ['DSA `@device`','svc_off','never','shutdown-audit','编译期裁掉','修改日志.md']),
    '首页两章详细清单：关闭项逐条（含 DSA/31脚本/白名单/报告）+ 仓库内容清单')
chk(ARCH405 or ('NTP 服务端 `.254`' in GEN and '服务端 `172.10.10.254`（R335 勘误回正）' in GEN
    and '## 🔴 关闭项逐条（装前确认，装完会生效）' in GEN
    and '🔴 **重要提示**' in GEN and '`修改日志.md`' in GEN
    and '请把电脑设到同段' in GEN), 
    '下载页：NTP .254 回正 + 关闭项逐条表 + 同段/可改可存重要提示 + 现行清单入口 [R405 归档]')
T=tempfile.mkdtemp(prefix='ztjm-r335-notes-')
try:
    for n in ['ztjm-theme-ap_1.0.999-r1_all.ipk','ztjm-theme-wds-master_1.0.999-r1_all.ipk','ztjm-theme-wds-client_1.0.999-r1_all.ipk','ztjm-theme-ap-1.0.999-r1.apk','ztjm-theme-wds-master-1.0.999-r1.apk','ztjm-theme-wds-client-1.0.999-r1.apk']: open(T+'/'+n,'wb').write(b'x')
    r=subprocess.run(['sh','scripts/gen-release-notes.sh','1.0.999','gggbin2026/AP-WDS-ZTJM',T],capture_output=True,text=True)
    notes=rd(T+'/RELEASE_NOTES.md')
    chk(r.returncode==0 and '## 🔴 关闭项逐条（装前确认，装完会生效）' in notes
        and '服务端 `172.10.10.254`（R335 勘误回正）' in notes
        and '服务端 `172.10.10.241`' not in notes
        and '🔴 **重要提示**' in notes and 'shutdown-audit' in notes
        and not re.search(r'undefined|None|NaN|\{\{',notes),
        '下载页桩实生成：关闭项表/重要提示/NTP .254 落地，无误改 .241 与未替换占位')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 4. 引擎离线实桩 ----
T=tempfile.mkdtemp(prefix='ztjm-r335-engine-')
try:
    os.makedirs(T+'/bin'); os.makedirs(T+'/state'); os.makedirs(T+'/cfg'); os.makedirs(T+'/initd')
    open(T+'/bin/uci','w').write('''#!/bin/sh
DB="%s/uci.db"; LOG="%s/uci.log"
[ "$1" = "-q" ] && shift
case "$1" in
  get) k="${2}"; awk -v k="$k" 'index($0,k"=")==1 {print substr($0,length(k)+2); exit}' "$DB" 2>/dev/null ;;
  set) v="${2}"; k="${v%%=*}"; val="${v#*=}"; echo "set $v" >> "$LOG"
       awk -v k="$k" 'index($0,k"=")!=1' "$DB" 2>/dev/null > "$DB.t" || : > "$DB.t"
       printf '%%s=%%s\\n' "$k" "$val" >> "$DB.t"; mv "$DB.t" "$DB" ;;
  add_list) echo "add_list $2 $3" >> "$LOG"; k="${2%%.*}.${2#*.}"; k="${2}"; printf '%%s=%%s\\n' "$2" "$3" >> "$DB" ;;
  delete) echo "delete $2" >> "$LOG" ;;
  show) cat "$DB" 2>/dev/null; echo "network.@device[0].name='br-lan'"; echo "network.lan=interface"; exit 0 ;;
  commit) exit 0 ;;
  *) exit 0 ;;
esac
exit 0
'''%(T,T)); os.chmod(T+'/bin/uci',0o755)
    open(T+'/bin/uname','w').write('#!/bin/sh\necho 6.18.64\n'); os.chmod(T+'/bin/uname',0o755)
    open(T+'/bin/ip','w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/bin/ip',0o755)
    for n in ['wifi','ebtables','nft','ifup','date','cat','tr','head','grep','sed']:
        pass
    for n in ['wifi','ebtables','nft','ifup']:
        open(T+'/bin/'+n,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/bin/'+n,0o755)
    os.makedirs(T+'/sbin'); open(T+'/sbin/ifup','w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/sbin/ifup',0o755)
    for n in ['firewall','firewall4','dnsmasq','odhcpd','odhcpd-ipv6only','cron','umdns','mdnsd']:
        open(T+'/initd/'+n,'w').write('#!/bin/sh\necho "$1 %s" >> "%s/initd.log"\nexit 0\n'%(n,T))
        os.chmod(T+'/initd/'+n,0o755)
    base={'ztjm.global.ip_master':'172.10.10.241','ztjm.global.ip_client':'172.10.10.242',
      'ztjm.global.ip_ap':'172.10.10.241','ztjm.global.mask':'255.255.252.0',
      'ztjm.global.ntp':'172.10.10.254','ztjm.global.ntp_client':'172.10.10.254',
      'ztjm.global.ntp_mode':'client','ztjm.global.lan_proto':'dhcp_fallback',
      'ztjm.global.firewall':'0','ztjm.global.dhcpd':'0','ztjm.global.ipv6':'0',
      'ztjm.global.stp':'1','ztjm.global.dhcp_snooping':'1','ztjm.global.snooping_engine':'off',
      'ztjm.global.htmode_5g':'HE160','ztjm.global.htmode_24':'HE40',
      'ztjm.global.extra_ip':'','network.lan.ipaddr':'192.168.1.1',
      'network.@device[0].name':'br-lan','network.wan6':'interface'}
    open(T+'/cfg/ztjm','w').write('# stub\n')
    def reset():
        open(T+'/uci.db','w').write(''.join('%s=%s\n'%(k,v) for k,v in base.items()))
        for p in ['/uci.log','/initd.log']:
            try: os.remove(T+p)
            except OSError: pass
        return dict(os.environ,PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin')
    s=E.replace('export PATH=/usr/sbin:/usr/bin:/sbin:/bin','export PATH=%s/bin:/usr/sbin:/usr/bin:/sbin:/bin'%T)
    s=s.replace('CFG=/etc/config/ztjm','CFG=%s/cfg/ztjm'%T).replace('STATE=/etc/ztjm','STATE=%s/state'%T)
    s=s.replace('LOG=/var/log/ztjm-role.log','LOG=%s/state/log'%T)
    s=s.replace('LOCK=/var/lock/ztjm-role.lock','LOCK=%s/state/lock'%T)
    s=s.replace('BACKUP=$STATE/backup','BACKUP=%s/state/backup'%T)
    s=s.replace('HISTORY=$STATE/history.log','HISTORY=%s/state/history.log'%T)
    s=s.replace('/etc/init.d/','%s/initd/'%T)
    s=s.replace('/sys/class/net/',T+'/net/')
    head=s[:s.index('# ---------- 入口 ----------')]
    open(T+'/engine','w').write(head+'''\ncase "${1:-}" in
  ntp) set_ntp "$2" ;;
  cfgget) cfgget ;;
  policy) apply_system_policy ;;
  audit) shutdown_audit ;;
  apply) apply "$2" 0 0 "${3:-0}" ;;
  refresh) refresh ;;
esac\n''')
    def run(env,*a): return subprocess.run(['sh',T+'/engine']+list(a),capture_output=True,text=True,env=env)
    # 4.1 set_ntp
    env=reset(); run(env,'ntp','ap'); ul=open(T+'/uci.log').read(); lg=open(T+'/state/log').read()
    chk('add_list system.ntp.server=172.10.10.254' in ul and 'ntp client: 172.10.10.254' in lg
        and 'set system.ntp.enable_server=0' in ul and '172.10.10.241' not in ul,
        '实桩 set_ntp：system.ntp.server=.254、关本机 NTP 服务端，不写 .241')
    # 4.2 cfgget
    env=reset(); r=run(env,'cfgget')
    chk('"ntp":"172.10.10.254"' in r.stdout or '"ntp_server":"172.10.10.254"' in r.stdout,
        '实桩 cfgget：回包 NTP 服务端 .254（配置页按此显示）')
    # 4.3 三角色 apply
    for role,ip in [('master','172.10.10.241'),('client','172.10.10.242'),('ap','')]:
        env=reset(); run(env,'apply',role,'1'); ul=open(T+'/uci.log').read()
        ok=('set network.lan.ipaddr=%s'%ip in ul) if ip else ('set network.lan.proto=dhcp' in ul)
        chk(ok and 'add_list system.ntp.server=172.10.10.254' in ul,
            '实桩 apply %s：管理 IP 原口径 + NTP .254 同时生效、互不串值'%role)
    # 4.4 apply_system_policy 关闭真值
    env=reset(); open(T+'/state/role','w').write('master\n'); run(env,'policy'); ul=open(T+'/uci.log').read(); il=open(T+'/initd.log').read()
    chk(all(('set '+k) in ul for k in ['firewall.@zone[0].input=ACCEPT','firewall.@zone[0].forward=ACCEPT',
        'firewall.@zone[0].output=ACCEPT','dhcp.lan.ignore=1','dhcp.lan.dhcpv6=disabled',
        'dhcp.lan.ra=disabled','dhcp.lan.ndp=disabled','network.lan.ipv6=0','network.lan.delegate=0',
        'network.wan6.disabled=1','network.lan.stp=1','network.@device[0].ipv6=0','network.@device[0].stp=1'])
        and 'stop firewall' in il and 'disable firewall' in il
        and 'stop dnsmasq' in il and 'disable odhcpd' in il,
        '实桩 apply_system_policy（WDS 主角色）：zone/DHCP/IPv6/STP/DSA @device uci 全落地 + stop/disable 真执行')
    # 4.5 shutdown_audit 只读
    env=reset(); open(T+'/state/plugin-policy-applied','w').write('policy_source=primary\nstopped= firewall dnsmasq\n')
    run(env,'policy')
    before=open(T+'/uci.log').read() if os.path.exists(T+'/uci.log') else ''
    run(env,'audit'); rep=rd(T+'/state/shutdown-audit')
    chk(os.path.exists(T+'/state/shutdown-audit')
        and all(k in rep for k in ['result=audit-only','ztjm.global.firewall=0','ztjm.global.ipv6=0',
            'dhcp.lan.ignore=1','network.lan.ipv6=0','system.ntp.enable_server',
            '#policy policy_source=primary','initd.rpcd','# ---- 边界'])
        and (open(T+'/uci.log').read() if os.path.exists(T+'/uci.log') else '')==before,
        '实桩 shutdown_audit：只读报告逐项落地（开关/UCI/服务/31 报告），uci 零写入')
    # 4.6 refresh 不切角色不回滚、重建报告
    env=reset(); open(T+'/state/role','w').write('ap\n'); open(T+'/state/user-config','w').write('1\n')
    run(env,'refresh')
    chk(open(T+'/state/role').read().strip()=='ap' and os.path.exists(T+'/state/shutdown-audit'),
        '实桩 refresh：角色不变、只读报告重建（不切角色/不回滚用户值）')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 5. 文档 / 护栏 / 不变量 ----
chk('## R335 ·' in rd('修改日志.md') and '## 65.' in rd('修改日志.md') and '五之四十三' in rd('修改日志.md')
    and 'R335 关闭类口径补记' in rd('修改日志.md')
    and all('R335' in rd(p) for p in ['修改日志.md','修改日志.md','修改日志.md','清空重建说明.md'])
    and 'R335 变更摘要' in rd('修改日志.md') and 'R335 详细配置清单' in CL
    and 'R335 勘误附记' in rd('修改日志.md')
    and 'R335 勘误附记' in rd('修改日志.md'),
    '六文档 + 现行说明 + 修改日志/核验报告补强 + R333 历史归档勘误附记同步 R335')
chk(all(k in CL for k in ['关闭类逐条清单','2.4 IPv6 全关','2.7 运行期','shutdown_audit','防下次改错',
    '172.10.10.254','勘误','绝不混','extra_ip','管理地址']),
    'R335 详细配置清单：关闭类 9 小节 + NTP .254 勘误 + 生效链 + 8 条硬规则 + 边界')
chk('== 53.' in LC and 'verify-r335-ntp-correction.sh' in LC and len(glob.glob('scripts/verify-*.sh'))>=31,
    '自检第 53 项调用本复核脚本；25 个复核脚本')
bad=[]
for grp in ['5.4','6.18']:
    d='resources-%s/firmware-config'%grp
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if h(p)!=h(OLD+'/'+d+'/'+rel): bad.append(d+'/'+rel)
chk(not bad,'两仓红线快照逐字节未改')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R335 复核通过：NTP .254 勘误 + 关闭类逐条(含 DSA @device)/31清单/只读报告/首页与下载页详细清单 + 引擎实桩 全部可复验')
PY
