#!/bin/sh
# ============================================================
# R362 · 自检第 71 项：离线安装零外部依赖 + 编译进固件开机 IP 必写
#   ① Makefile：iwinfo 移出 DEPENDS（精简固件没编也能 apk add）、包内自带 S96 软链
#   ② 引擎离线实桩真跑 boot / lan_fallback_check：
#      缺 role 补 ap → set_ip 记旧静态值 + 触发 netifd 切 dhcp
#      旧静态残留 192.168.1.1 不算上游 DHCP → 回退 172.10.10.241/22
#      真·上游 DHCP 地址 != 旧静态值 → 保留、不抢地址
#   ③ 下载页 / 首页 / 唯一日志同口径，接线主件 sha 不变
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,tempfile,subprocess,shutil,hashlib
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd(); MK=rd('package/ztjm-suite/Makefile'); E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
GN=rd('scripts/gen-release-notes.sh'); RM=rd('README.md'); LG=rd('修改日志.md')
LC=rd('scripts/local-check.sh')

# ---- 1. 静态：离线依赖与开机链 ----
D=[l for l in MK.splitlines() if l.strip().startswith('DEPENDS:=')]
chk(len(D)==1 and '+uci' in D[0]
    and all(x not in D[0] for x in ['+rpcd','+uhttpd','+jsonfilter','+iwinfo','+iperf3']),
    'R366 合包 DEPENDS 只 uci（任意 OpenWrt 安装不再因缺可选组件判红）')
chk('iwinfo 改为可选运行期能力' in MK and '显示 --' in MK,
    'Makefile 写清缺 iwinfo 时字段显示 --、不编造、不阻断安装')
chk('ln -sf ../init.d/ztjm-role $(1)/etc/rc.d/S96ztjm-role' in MK and '$(INSTALL_DIR) $(1)/etc/rc.d' in MK,
    '包内自带 S96ztjm-role 软链（5.4 零脚本覆盖也有开机收敛链）')
chk('S96ztjm-role' in rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'),
    '6.18 主件幂等补软链兜底仍在（与包内软链不冲突）')

# ---- 2. 引擎离线实桩 ----
T=tempfile.mkdtemp(prefix='ztjm-r362-')
os.makedirs(T+'/bin'); os.makedirs(T+'/sbin'); os.makedirs(T+'/state'); os.makedirs(T+'/cfg')
open(T+'/bin/uci','w').write('''#!/bin/sh
DB="%s/uci.db"; LOG="%s/uci.log"
[ "$1" = "-q" ] && shift
case "$1" in
  get) k="${2}"; sed -n "s/^${k}=//p" "$DB" 2>/dev/null | tail -1 ;;
  set) v="${2}"; k="${v%%=*}"; val="${v#*=}"; echo "set $v" >> "$LOG"
       grep -v "^${k}=" "$DB" 2>/dev/null > "$DB.t" || : > "$DB.t"
       printf '%%s=%%s\\n' "$k" "$val" >> "$DB.t"; mv "$DB.t" "$DB" ;;
  add_list) echo "add_list $2 $3" >> "$LOG" ;;
  delete) k="${2}"; echo "delete $k" >> "$LOG"
       grep -v "^${k}=" "$DB" 2>/dev/null > "$DB.t" || : > "$DB.t"; mv "$DB.t" "$DB" ;;
  commit|show) [ "$1" = show ] && cat "$DB" 2>/dev/null; exit 0 ;;
  *) exit 0 ;;
esac
exit 0
'''%(T,T)); os.chmod(T+'/bin/uci',0o755)
open(T+'/bin/uname','w').write('#!/bin/sh\necho "${FAKE_KERN:-6.18.64}"\n'); os.chmod(T+'/bin/uname',0o755)
open(T+'/bin/ip','w').write('''#!/bin/sh
[ -n "${FAKE_ADDR:-}" ] && echo "    inet ${FAKE_ADDR}/24 brd 255.255.255.255 scope global br-lan"
exit 0
'''); os.chmod(T+'/bin/ip',0o755)
for n in ['wifi','ebtables','nft','date','logger']:
    open(T+'/bin/'+n,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/bin/'+n,0o755)
open(T+'/sbin/ifup','w').write('#!/bin/sh\necho "$*" >> "%s/ifup.log"\nexit 0\n'%T); os.chmod(T+'/sbin/ifup',0o755)
shutil.copyfile(R+'/package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf',T+'/state/version-adapt-matrix.conf')
base={'ztjm.global.ip_master':'172.10.10.241','ztjm.global.ip_client':'172.10.10.242',
  'ztjm.global.ip_ap':'172.10.10.241','ztjm.global.mask':'255.255.252.0',
  'ztjm.global.ntp':'172.10.10.254','ztjm.global.ntp_mode':'client',
  'ztjm.global.lan_proto':'dhcp_fallback','ztjm.global.htmode_5g':'HE160','ztjm.global.htmode_24':'HE40',
  'ztjm.global.dhcp_snooping':'1','ztjm.global.firewall':'0','ztjm.global.dhcpd':'0',
  'ztjm.global.ipv6':'0','ztjm.global.stp':'1','ztjm.global.extra_ip':'',
  'wireless.default_radio0.device':'radio0','wireless.default_radio1.device':'radio1',
  'network.lan.proto':'static','network.lan.ipaddr':'192.168.1.1'}
open(T+'/cfg/ztjm','w').write('# stub\n')
s=E.replace('export PATH=/usr/sbin:/usr/bin:/sbin:/bin','export PATH=%s/bin:/usr/sbin:/usr/bin:/sbin:/bin'%T)
s=s.replace('CFG=/etc/config/ztjm','CFG=%s/cfg/ztjm'%T).replace('STATE=/etc/ztjm','STATE=%s/state'%T)
s=s.replace('LOG=/var/log/ztjm-role.log','LOG=%s/state/log'%T)
s=s.replace('LOCK=/var/lock/ztjm-role.lock','LOCK=%s/state/lock'%T)
s=s.replace('BACKUP=$STATE/backup','BACKUP=%s/state/backup'%T)
s=s.replace('HISTORY=$STATE/history.log','HISTORY=%s/state/history.log'%T)
s=s.replace('/sbin/ifup',T+'/sbin/ifup')
s=s.replace('/sys/class/net/',T+'/net/').replace('/lib/wifi/qca-wifi.sh',T+'/lib/wifi/qca-wifi.sh')
s=s.replace('/lib/wifi/mac80211.sh',T+'/lib/wifi/mac80211.sh').replace('/sys/class/ieee80211/',T+'/ieee80211/')
head=s[:s.index('# ---------- 入口 ----------')]
open(T+'/engine','w').write(head+'''\ncase "${1:-}" in
  boot) boot_stub ;;
  setip) set_ip "$(gv ip_ap "$D_IP_AP")" ap; apply_lan_pending ;;
  fallback) lan_fallback_check ;;
esac\n''')
# boot_stub = 入口 case 里 boot 分支同款逻辑（只截取该分支，避免整段 case 的其它分支）
bootbody=E[E.index('\tboot)'):E.index('\trefresh)')]
bootbody=bootbody.replace('\tboot)','boot_stub() {').replace('\t\t','  ')
bootbody='\n'.join(l for l in bootbody.splitlines() if l.strip()!=';;')+'\n}\n'
open(T+'/engine','w').write(head+'\n'+bootbody+'\ncase "${1:-}" in boot) boot_stub ;; setip) set_ip "$(gv ip_ap "$D_IP_AP")" ap; apply_lan_pending ;; fallback) lan_fallback_check ;; esac\n')
def reset(addr='192.168.1.1',with_role=False):
    open(T+'/uci.db','w').write(''.join('%s=%s\n'%(k,v) for k,v in base.items()))
    for p in ['/uci.log','/ifup.log','/state/log','/state/role','/state/lan-fallback','/state/lan-prev-ip','/state/user-config']:
        try: os.remove(T+p)
        except OSError: pass
    if with_role: open(T+'/state/role','w').write('ap\n')
    return dict(os.environ,PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin',FAKE_KERN='6.18.64',FAKE_ADDR=addr)
def run(env,*a): return subprocess.run(['sh',T+'/engine']+list(a),capture_output=True,text=True,env=env)
ul=lambda: open(T+'/uci.log').read() if os.path.exists(T+'/uci.log') else ''
lg=lambda: open(T+'/state/log').read() if os.path.exists(T+'/state/log') else ''

# 2.1-a boot 缺 role → 补 ap → R370 首刷直落 static .241/22 + 运行态同步
env=reset()
# R385：出厂 ztjm.global.lan_proto=static（备份真值），boot 不再先切 dhcp 再回落；
#       2.1-b 的 dhcp_fallback 链路实桩仍用 base 里的 dhcp_fallback 单独复验。
open(T+'/uci.db','a').write('ztjm.global.lan_proto=static\n')
r=run(env,'boot'); U=ul(); L=lg()
chk(r.returncode==0 and open(T+'/state/role').read().strip()=='ap',
    '实桩 boot：/etc/ztjm/role 缺失时补默认 ap（与 30_ztjm-role 同口径）')
chk('set network.lan.proto=static' in U and 'set network.lan.ipaddr=172.10.10.241' in U
    and 'set network.lan.proto=dhcp' not in U,
    '实桩 boot：R370 首刷直落 static .241/22（不经 dhcp_fallback 先切 dhcp）')
chk(os.path.isfile(T+'/ifup.log'),
    '实桩 boot：运行态同步触发 /sbin/ifup lan，netifd 立刻配上地址')
# 2.1-b R362 dhcp_fallback 链路仍完好（用户显式改 lan_proto / 切角色时走）
env=reset(); r=run(env,'setip'); U=ul(); L=lg()
chk('set network.lan.proto=dhcp' in U and 'delete network.lan.ipaddr' in U,
    '实桩 set_ip：真的把 uci 切到 dhcp、删掉旧静态 ipaddr（不再留 192.168.1.1 配置）')
chk(not os.path.isfile(T+'/state/lan-prev-ip') and '旧静态残留' in L,
    '实桩 回落：旧静态残留真值用完即清，下次开机不会误判上游 DHCP')
chk('set network.lan.ipaddr=172.10.10.241' in U,
    '实桩 回落：lan_fallback_check 已回退 172.10.10.241/22')
chk('旧静态残留' in L and '回退静态' in L,
    '实桩 回落：明确记录"旧静态残留不保留 → 回退静态"，不再误判成上游 DHCP')

# 2.2 真·上游 DHCP 地址 != 旧静态值 → 保留，不抢地址
env=reset(addr='10.20.30.40'); open(T+'/state/lan-fallback','w').write('ip=172.10.10.241\nmask=255.255.252.0\n')
open(T+'/state/lan-prev-ip','w').write('192.168.1.1\n')
def setproto(v):
    ls=[l for l in open(T+'/uci.db').read().splitlines() if not l.startswith('network.lan.proto=')]
    open(T+'/uci.db','w').write('\n'.join(ls)+'\nnetwork.lan.proto=%s\n'%v)
setproto('dhcp')
run(env,'fallback'); U=ul(); L=lg()
chk('set network.lan.proto=static' not in U and 'set network.lan.ipaddr=' not in U,
    '实桩 fallback：上游 DHCP 给 10.20.30.40（≠旧静态值）→ 保留、不抢地址')
chk('已自动获得 10.20.30.40' in L,'实桩 fallback：日志写清自动获得的真实地址')

# 2.3 169.254 自协商不认作 DHCP 地址
env=reset(addr='169.254.3.4'); open(T+'/state/lan-fallback','w').write('ip=172.10.10.241\nmask=255.255.252.0\n')
setproto('dhcp')
run(env,'fallback')
chk('set network.lan.ipaddr=172.10.10.241' in ul(),
    '实桩 fallback：169.254 自协商不算 DHCP，仍回退 .241')

# ---- 3. 文档与不变量 ----
chk('iwinfo' in GN and '离线' in GN,'下载页仍写明手动命令与离线口径')
chk('## R362' in LG and '192.168.1.1' in LG and 'iwinfo' in LG,
    '唯一日志 R362 写清两个真因（可选依赖 / 旧静态残留）')
chk('sh /tmp/ztjm-install-offline.sh' in RM,'首页保留一行安装命令')
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
chk(h('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
    =='28e2f7206a6b349081cafe96c0089278c80aedaf35108aaad7c00bae476ede9f',
    '6.18 主件 sha 不变（接线补丁 5 条目锚点不动，固件仓零动作）')
shutil.rmtree(T,ignore_errors=True)
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R362 复核通过：iwinfo 可选依赖 + 包内 S96 + boot 缺 role 补 ap + 旧静态残留不误判 全部可复验')
PY
