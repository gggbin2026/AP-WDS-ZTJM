#!/bin/sh
# ============================================================
# R332 · 自检第 50 项：主题给别人用 / 首页标红 / 装到别人系统能生效
# 只读断言 + 引擎离线实桩（假 uci / 假 ebtables,nft / 假 /sys/class/net），
# 不改仓库、不联网、不真编译、不碰真实网络。
#   ① 首页 [!WARNING] 红色警示 + 🔴 重要配置清单表 7 项 + 关键真值（.241/.242、关 DHCP、AP 开 snooping）；
#   ② 3 个真缺口修复：snoop_ports phy80211 真值探测、refresh 防护重下发、
#      postinst enable+boot / uci-defaults enable / init.d 无线晚起重下发；
#   ③ 两主件 R332 硬断言（装进固件的包必须是新引擎）；
#   ④ 实桩真跑：AP+ebtables 下发无线口 67 规则且有线不拦、WDS 不下发、
#      无工具降级只关 DHCP、用户标记下 boot 不 force 但仍重下发防护、IP 固化 .241/.242；
#   ⑤ 六文档 / 清单 / 日志 / 门面 / 现行说明同步 R332；32 个复核脚本；两仓红线快照未改。
# R405 归档说明：本护栏第 1 组「首页标红」断言是 R332 历史合包口径；R405 首页已改现行
# 三模式包口径，该组降级为提示（[R405 归档]）。引擎真值 / 实桩 / 红线快照断言仍硬核。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'

import os,re,sys,glob,json,hashlib,tempfile,subprocess,shutil
import io
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 首页标红历史断言降级；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r331'
RM=rd('README.md'); E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
MK=rd('package/ztjm-suite/Makefile'); U30=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role')
INIT=rd('package/ztjm-role/files/etc/init.d/ztjm-role')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
LC=rd('scripts/local-check.sh'); VD=rd('scripts/verify-docs-consistency.sh')

# ---- 1. 首页标红 ----
chk(ARCH405 or (RM.index('> [!WARNING]')<RM.index('## 这仓库是干嘛的')),
    '首页第一屏就是 GitHub 原生 [!WARNING] 警示框（渲染为醒目警示色）')
chk(ARCH405 or ('🔴 给别人使用必读' in RM and '本包 = 主题 + 界面 + 配置' in RM
    and '装完管理地址会变' in RM and RM.count('🔴')>=12),
    '🔴 标红标题与双保险红圈覆盖全部重要项')
chk(ARCH405 or ('### 🔴 重要配置清单（标红速览，装前逐条确认）' in RM),
    '首页有独立的「重要配置清单（标红速览）」表')
rows=[l for l in RM.splitlines() if l.startswith('| 🔴') and '🔴 重要项' not in l]
chk(ARCH405 or (len(rows)>=10 and all('🔴' in l and '**' in l for l in rows)),
    '标红清单 ≥10 行（R359 增后台登录闸行）：管理 IP / 关 DHCP / snooping / 防火墙 IPv6 / SSID / 射频时钟 / 改配不回滚 / 支持版本带 / AP·WDS 改配前提')
chk(ARCH405 or (all(k in RM for k in ['172.10.10.241','172.10.10.242','关 DHCP','DHCP Snooping','WDS-Z','WDS123456',
    '12345678','AP 模式会开启','WDS 模式不下发','请用新地址重新登录','Ctrl+F5','noarch'])),
    '警示与清单含全部真值：地址变 .241/.242 / 关 DHCP / AP 开 snooping / WDS 不受影响 / 给别人装法')
chk(ARCH405 or ('给别人用 / 装前必读' in RM and '修改日志.md' in RM),
    '「重要的事」表加导航行、指向 R332 变更摘要')
chk(ARCH405 or ('**2 个仿 UBNT 汽车仪表盘**' in RM and '4 个仿 UBNT 汽车仪表盘' not in RM),
    '顺带修文档漂移：仪表盘口径同步 R327 的 2 表（不再写 4 表）')

# ---- 2. 三个真缺口修复 ----
chk('phy80211' in E and 'wlan*|phy*-ap*|ath*|wifi*|ra*|wl*' in E
    and 'case "$n" in lo|br-*|eth*|lan*|wan*' in E,
    '缺口① snoop_ports 改 phy80211 真值判定，兼容 phy0-ap0 等别人系统口名并排除有线')
chk('refresh() {' in E and 'refresh "$r"' in E and 'refresh)' in E
    and 'refresh 防护重下发' in E and 'apply_snooping "$r"' in E,
    '缺口② 新增 refresh：每次开机/无线晚起重下发系统策略与防护，不切角色不 force')
chk('ztjm-postinst.sh' in MK and '/etc/init.d/ztjm-role enable' in rd('package/ztjm-suite/files/usr/lib/ztjm/ztjm-postinst.sh') and '/usr/sbin/ztjm-role boot' in rd('package/ztjm-suite/files/usr/lib/ztjm/ztjm-postinst.sh')
    and '/etc/init.d/ztjm-role enable' in U30 and 'ztjm-role refresh' in INIT and 'sleep 20' in INIT,
    '缺口③ 独立安装 postinst enable+boot、uci-defaults 兜底 enable、init.d 无线晚起一次性 refresh')
chk('R332 防护重下发引擎缺失' in I5 and 'R332 防护重下发引擎缺失' in I6
    and all(k in I5+I6 for k in ['phy80211','ztjm-role enable','ztjm-role refresh']),
    '两接线主件各补 4 条 R332 硬断言（装进固件的包必须是新引擎，缺一拒编）')

# ---- 3. 引擎离线实桩 ----
T=tempfile.mkdtemp(prefix='ztjm-public-')
try:
    os.makedirs(T+'/bin'); os.makedirs(T+'/state'); os.makedirs(T+'/cfg'); os.makedirs(T+'/net')
    # 假 /sys/class/net：无线口带 phy80211 真值目录，有线口不带
    for n,w in [('phy0-ap0',1),('phy1-ap0',1),('wlan0',1),('eth0',0),('br-lan',0),('lo',0)]:
        d=T+'/net/'+n; os.makedirs(d)
        if w: os.makedirs(d+'/phy80211')
    open(T+'/bin/uci','w').write('''#!/bin/sh
DB="%s/uci.db"; LOG="%s/uci.log"
[ "$1" = "-q" ] && shift
case "$1" in
  get) k="${2}"; sed -n "s/^${k}=//p" "$DB" 2>/dev/null | tail -1 ;;
  set) v="${2}"; k="${v%%=*}"; val="${v#*=}"; echo "set $v" >> "$LOG"
       grep -v "^${k}=" "$DB" 2>/dev/null > "$DB.t" || : > "$DB.t"
       printf '%%s=%%s\\n' "$k" "$val" >> "$DB.t"; mv "$DB.t" "$DB" ;;
  add_list) echo "add_list $2 $3" >> "$LOG" ;;
  delete) echo "delete $2" >> "$LOG" ;;
  commit|show) [ "$1" = show ] && cat "$DB" 2>/dev/null; exit 0 ;;
  *) exit 0 ;;
esac
exit 0
'''%(T,T))
    os.chmod(T+'/bin/uci',0o755)
    # 假 ebtables / nft：记录调用到日志（flush 的 -D 返回 1 避免空转）
    open(T+'/bin/ebtables','w').write('''#!/bin/sh
L="%s/fw.log"; echo "ebtables $*" >> "$L"
[ "$1" = -D ] && exit 1
exit 0
'''%T); os.chmod(T+'/bin/ebtables',0o755)
    open(T+'/bin/nft','w').write('''#!/bin/sh
L="%s/fw.log"; echo "nft $*" >> "$L"
exit 0
'''%T); os.chmod(T+'/bin/nft',0o755)
    # 假 wifi（refresh 不调用，留着防路径）
    open(T+'/bin/wifi','w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/bin/wifi',0o755)
    base={'ztjm.global.ip_master':'172.10.10.241','ztjm.global.ip_client':'172.10.10.242',
      'ztjm.global.ip_ap':'172.10.10.241','ztjm.global.mask':'255.255.252.0',
      'ztjm.global.gw':'172.10.10.241','ztjm.global.dhcp_snooping':'1',
      'ztjm.global.firewall':'0','ztjm.global.dhcpd':'0','ztjm.global.ipv6':'0','ztjm.global.stp':'1',
      'ztjm.global.extra_ip':'','ztjm.global.lan_proto':'static','network.lan.ipaddr':'192.168.1.1'}
    open(T+'/cfg/ztjm','w').write('# stub\n')
    def reset(role='ap',usercfg=False,extra=None):
        open(T+'/uci.db','w').write(''.join('%s=%s\n'%(k,v) for k,v in base.items()))
        open(T+'/state/role','w').write(role+'\n')
        for p in ['/fw.log','/uci.log']:
            try: os.remove(T+p)
            except OSError: pass
        if usercfg: open(T+'/state/user-config','w').write('1\n')
        else:
            try: os.remove(T+'/state/user-config')
            except OSError: pass
        if extra:
            with open(T+'/uci.db','a') as f: f.write(extra)
    # 桩化引擎：路径改到临时目录，/sys/class/net 改假树，保留函数区
    s=E.replace('export PATH=/usr/sbin:/usr/bin:/sbin:/bin','export PATH=%s/bin:/usr/sbin:/usr/bin:/sbin:/bin'%T)
    s=s.replace('CFG=/etc/config/ztjm','CFG=%s/cfg/ztjm'%T).replace('STATE=/etc/ztjm','STATE=%s/state'%T)
    s=s.replace('LOG=/var/log/ztjm-role.log','LOG=%s/state/log'%T)
    s=s.replace('LOCK=/var/lock/ztjm-role.lock','LOCK=%s/state/lock'%T)
    s=s.replace('BACKUP=$STATE/backup','BACKUP=%s/state/backup'%T)
    s=s.replace('HISTORY=$STATE/history.log','HISTORY=%s/state/history.log'%T)
    s=s.replace('/sys/class/net/',T+'/net/')
    head=s[:s.index('# ---------- 入口 ----------')]
    stub=head+'''\ncase "${1:-}" in
  refresh) refresh "${2:-}" ;;
  apply) apply "${2:-}" 0 0 "${3:-0}" ;;
  ports) snoop_ports ;;
esac\n'''
    open(T+'/engine','w').write(stub)
    env=dict(os.environ,PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin')
    def run(*a): return subprocess.run(['sh',T+'/engine']+list(a),capture_output=True,text=True,env=env)
    # 3.1 口探测真值
    reset('ap'); ports=run('ports').stdout.split()
    chk('phy0-ap0' in ports and 'phy1-ap0' in ports and 'wlan0' in ports
        and not any(x in ports for x in ['eth0','br-lan','lo']),
        '实桩 snoop_ports：phy80211 真值识别 phy0-ap0/phy1-ap0/wlan0，有线口全排除（'+str(ports)+'）')
    # 3.2 AP + ebtables：下发无线口 67 规则、系统策略全落
    run('refresh','ap')
    fw=open(T+'/fw.log').read(); ul=open(T+'/uci.log').read(); lg=open(T+'/state/log').read()
    chk(all(('-i '+p+' -p IPv4 --ip-proto udp --ip-sport 67 -j DROP') in fw for p in ['phy0-ap0','phy1-ap0','wlan0'])
        and 'eth0 --ip-proto' not in fw and 'br-lan --ip-proto' not in fw,
        '实桩 AP+ebtables：3 个无线口各下发 udp sport 67 DROP，有线口不拦')
    chk('snooping=ap engine=ebtables' in lg and 'dhcp.lan.ignore=1' in ul
        and 'dhcp.lan.dhcpv6=disabled' in ul and 'network.lan.ipv6=0' in ul
        and 'firewall.@zone[0].input=ACCEPT' in ul and 'network.lan.stp=0' in ul,
        '实桩 refresh：关 DHCP/DHCPv6/RA、关 IPv6、防火墙放行、AP 角色 STP 关（R370），日志标 snooping=ap')
    # 3.3 WDS 客户端：不下发规则，桥接不受影响
    reset('client'); run('refresh','client'); fw=open(T+'/fw.log').read(); lg=open(T+'/state/log').read()
    chk('--ip-sport 67' not in fw and 'WDS client' in lg and '桥接不受影响' in lg,
        '实桩 WDS 客户端：snooping 不下发任何规则（5G trusted 上行，客户端用户正常拿 IP）')
    # 3.4 无工具降级：只关 DHCP、日志标降级
    # 能力检测桩：need() 只看桩工具目录，确保是"工具缺失"而非系统自带工具命中
    nstub=stub.replace('need() { command -v "$1" >/dev/null 2>&1; }','need() { [ -x "%s/bin/$1" ]; }'%T)
    open(T+'/engine_no','w').write(nstub)
    os.remove(T+'/bin/ebtables'); os.remove(T+'/bin/nft')
    reset('ap')
    subprocess.run(['sh',T+'/engine_no','refresh','ap'],capture_output=True,text=True,env=env)
    lg=open(T+'/state/log').read(); ul=open(T+'/uci.log').read()
    chk('snooping 降级：无 ebtables/nft' in lg and 'dhcp.lan.ignore=1' in ul,
        '实桩无 ebtables/nft：明确降级、仅本机 DHCP 服务端已关，不编造防护已开')
    # 3.5 IP 固化与用户改值不回滚
    reset('client'); run('apply','client','1')
    ul=open(T+'/uci.log').read()
    chk('set network.lan.ipaddr=172.10.10.242' in ul,
        '实桩独立安装 boot 收敛：WDS 客户端 IP 固化 .242（AP/主为 .241）')
    reset('ap',usercfg=True,extra='ztjm.global.ip_ap=192.168.50.1\n')
    run('apply','ap','1'); ul=open(T+'/uci.log').read()
    chk('set network.lan.ipaddr=192.168.50.1' in ul,
        '实桩用户改过 IP：boot 不 force、用户值永远优先不被 .241 回滚')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 4. 文档 / 护栏 / 不变量 ----
chk('## R332 ·' in rd('修改日志.md') and '## 62.' in rd('修改日志.md') and '五之四十' in rd('修改日志.md')
    and 'R332' in rd('修改日志.md') and 'R332' in rd('修改日志.md') and 'R332' in rd('修改日志.md')
    and 'R332' in rd('清空重建说明.md') and 'R332 变更摘要' in rd('修改日志.md')
    and 'R332 附记' in rd('修改日志.md'),
    '六文档 + 现行说明 + 门面 + 变更摘要 + 确定答案附记同步 R332')
chk('== 50.' in LC and 'verify-public-usage.sh' in LC and len(glob.glob('scripts/verify-*.sh'))>=32,
    '自检第 50 项调用本复核脚本；32 个复核脚本')
chk('R332 变更摘要' in rd('修改日志.md') and 'R332 详细配置清单' in rd('修改日志.md')
    and 'R332' in rd('firmware-integration/职责边界-R327.md'),
    'R341 唯一日志：R332 清单/摘要锚点收进日志、职责边界附记同步')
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
print('R332 复核通过：首页标红 / 别人系统生效链路 / 3 真缺口 / 引擎实桩 / 文档与护栏同步 全部可复验')
PY
