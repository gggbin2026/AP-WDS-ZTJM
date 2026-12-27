#!/bin/sh
# ============================================================
# R364 · 自检第 73 项：首刷登录流程 / 模式未选定 / 保存重启后分流 / 界面按钮分层
#   ① 首刷：登录界面 → 登录正确 → 系统后台；AP/WDS 页无跨模式胶囊与按钮
#   ② 引擎离线实桩真跑 boot / mode 分支：
#      首刷补 ap 基线 + role-unconfirmed、仅 LAN 收敛（不下发无线）、IP .241/22
#      后台选模式 → 删未选定标记 + 写 ui-entry-pending（不立即 chosen）
#      再次 boot → pending 提升 chosen 且按角色下发无线 → 分流 CGI 才进模式页
#   ③ 分流 CGI 端到端实桩串起 chosen/role-unconfirmed/cookie 三真值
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
R=os.getcwd(); E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
CGI=rd('package/ztjm-suite/files/www/cgi-bin/ztjm-entry')
LOGIN=rd('package/ztjm-suite/files/www/luci-static/ztjm/login.htm')
ROLEJS=rd('package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js')
A=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm')
W=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/wds.htm')
ADM=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/admin.htm')
LG=rd('修改日志.md')

# ---- 1. 静态口径 ----
chk('name="redir" value="/cgi-bin/ztjm-entry?admin=1"' in LOGIN and 'admin=1' in CGI
    and 'action="/cgi-bin/luci"' in LOGIN,
    '登录页：交 LuCI sysauth 校验，带 redir 落到 ZTJM 系统后台')
G34=rd('package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard')
chk('/www/luci-static/ztjm/login.htm' in G34 and 'usr/lib/lua/luci/view/ztjm/login.htm' in G34,
    '34 脚本：登录页只补缺，保证首刷 302 目标不会被可达性检查回退成后台')
chk('case "${HTTP_COOKIE:-}" in' in CGI and 'redir "$LUCI"' in CGI
    and 'http-equiv="refresh"' not in CGI and 'INTENT=0' in CGI
    and 'SKIP_ROLE=1' in CGI,
    'R384 根入口：裸根 IP 按 role 分流免登录；仅显式后台意图走 sysauth 登录页（无 meta 回环）')
chk('切换后会自动保存该模式' in ROLEJS and '自动重启一次使其生效' in ROLEJS
    and 'rebootToApply(m)' in ROLEJS and '不自动 reload' not in ROLEJS.split('callRole(m,')[1].split('});')[0],
    'R386 切换提示：自动保存该模式 + 自动重启生效（提示前置，不自动 reload）')
chk('location.reload()' not in ROLEJS.split('callRole(m,')[1].split('});')[0],
    '切换成功后不自动 reload（由 5s 主心跳刷新真值）')
chk('data-mode-pill="AP"' in A and 'data-mode-pill="WDS' not in A
    and 'data-mode-pill="WDS 主模式"' in W and 'data-mode-pill="AP"' not in W,
    '界面按钮分层：AP 页只读 AP 徽章、WDS 页只有主/客胶囊，两界面零跨模式按钮')
chk('data-pane="mode"' in ADM and 'data-tab="mode"' in ADM and 'data-ztjm-role="ap"' in ADM
    and '自动保存并重启' in ADM,
    'R402 系统后台唯一枢纽：「切换模式」页签收三个模式切换钮 + 自动保存并重启生效说明')

# ---- 2. 引擎离线实桩 ----
T=tempfile.mkdtemp(prefix='ztjm-r364-')
os.makedirs(T+'/bin'); os.makedirs(T+'/sbin'); os.makedirs(T+'/cfg')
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
open(T+'/bin/ip','w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/bin/ip',0o755)
for n in ['wifi','ebtables','nft','date','logger','ubus','find']:
    open(T+'/bin/'+n,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/bin/'+n,0o755)
open(T+'/sbin/ifup','w').write('#!/bin/sh\necho "$*" >> "%s/ifup.log"\nexit 0\n'%T); os.chmod(T+'/sbin/ifup',0o755)
shutil.copyfile(R+'/package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf',T+'/matrix.conf')
base={'ztjm.global.ip_master':'172.10.10.241','ztjm.global.ip_client':'172.10.10.242',
  'ztjm.global.ip_ap':'172.10.10.241','ztjm.global.mask':'255.255.252.0',
  'ztjm.global.ntp':'172.10.10.254','ztjm.global.ntp_mode':'client',
  'ztjm.global.lan_proto':'static','ztjm.global.htmode_5g':'HE160','ztjm.global.htmode_24':'HE40',
  'ztjm.global.dhcp_snooping':'1','ztjm.global.firewall':'0','ztjm.global.dhcpd':'0',
  'ztjm.global.ipv6':'0','ztjm.global.stp':'1','ztjm.global.extra_ip':'',
  'ztjm.global.ssid_ap':'AP_WIFI','ztjm.global.ssid_24':'AP_WIFI','ztjm.global.ssid_5g':'WDS-Z',
  'ztjm.global.key_ap':'12345678','ztjm.global.key_24':'12345678','ztjm.global.key_5g':'WDS123456',
  'wireless.default_radio0.device':'radio0','wireless.default_radio1.device':'radio1',
  'network.lan.proto':'static','network.lan.ipaddr':'192.168.1.1'}
open(T+'/uci.db','w').write(''.join('%s=%s\n'%(k,v) for k,v in base.items()))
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
# 桩里把会碰真系统的 reload / 看门狗置换为空，apply 其余逻辑完整真跑
s=s.replace('/etc/init.d/network reload >/dev/null 2>&1',':')
s=s.replace('wifi reload >/dev/null 2>&1 || wifi up >/dev/null 2>&1',':')
s=s.replace('/etc/init.d/firewall reload >/dev/null 2>&1',':')
s=s.replace('start_watchdog "$(gv rollback_sec "$D_ROLLBACK")" "$(cat "$PREV" 2>/dev/null)"',':')
open(T+'/engine','w').write(s)
def run(*a):
    return subprocess.run(['sh',T+'/engine']+list(a),capture_output=True,text=True,
        env=dict(os.environ,PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin',FAKE_KERN='6.18.64'))
def U(): return open(T+'/uci.log').read() if os.path.exists(T+'/uci.log') else ''
def L(): return open(T+'/state/log').read() if os.path.exists(T+'/state/log') else ''
def exists(k): return os.path.isfile(T+'/state/'+k)

# 2.1 首刷 boot（STATE 不存在）
r=run('boot')
DB=dict(l.split('=',1) for l in open(T+'/uci.db').read().splitlines() if '=' in l)
chk(r.returncode==0,'实桩 首刷 boot 完整跑完（'+r.stderr[:120]+'）')
chk(not exists('role-unconfirmed') and open(T+'/state/role').read().strip()=='ap',
    '实桩 首刷（R384）：默认 AP，不写 role-unconfirmed')
chk(DB.get('network.lan.proto')=='static' and DB.get('network.lan.ipaddr')=='172.10.10.241'
    and DB.get('network.lan.netmask')=='255.255.252.0',
    '实桩 首刷：仅 LAN 收敛仍写出 172.10.10.241/22（IP 不留 192.168.1.1）')
chk('set wireless.radio1.htmode' in U() and 'set system.@system[0].hostname=AP' in U()
    and 'set wireless.default_radio1.ssid=AP_WIFI' in U()
    and 'set wireless.default_radio1.encryption=psk2+ccmp' in U(),
    '实桩 首刷（R384）：默认 AP 即下发双频无线/SSID/加密/主机名')
chk('boot 收敛(出厂首次 force，默认 AP 界面)' in L(),
    '实桩 首刷：日志明确记录默认 AP 界面强制收敛')
chk(not exists('ui-entry-chosen') and not exists('ui-entry-pending'),
    '实桩 首刷（R384）：无 chosen/pending，输 IP 直接进 AP 界面')

# 2.2 后台选模式（模拟用户点 WDS 主模式）
open(T+'/uci.log','w').write('')
r=run('master')
chk(r.returncode==0,'实桩 后台选模式 master 完整跑完')
chk(not exists('role-unconfirmed') and not exists('ui-entry-pending') and not exists('ui-entry-chosen'),
    '实桩 后台选模式（R384）：切即生效，不写 pending/chosen（无需重启才分流）')
chk('set wireless.radio0.htmode' in U(),
    '实桩 后台选模式：按角色下发无线配置（模式此刻才生效）')

# 2.3 重启后 boot 提升 chosen
r=run('boot')
chk(r.returncode==0 and not exists('ui-entry-chosen') and not exists('ui-entry-pending'),
    '实桩 重启后 boot（R384）：不提升 chosen，按 role 真值分流')
chk('boot 收敛' in L(),'实桩 重启后 boot：日志明确记录收敛')

# ---- 3. 分流 CGI 串联 ----
WWW=T+'/www'; os.makedirs(WWW+'/luci-static/ztjm')
for pg in ['ap','wds','admin','login']:
    open(WWW+'/luci-static/ztjm/'+pg+'.htm','w').write('<html>ztjm</html>')
c=CGI.replace('STATE=/etc/ztjm','STATE='+T+'/state').replace('WWW=/www','WWW='+WWW)
cp=T+'/ztjm-entry'; open(cp,'w').write(c); os.chmod(cp,0o755)
C='sysauth=stub'
def loc(cookie=C):
    r=subprocess.run(['sh',cp],capture_output=True,text=True,env=dict(os.environ,HTTP_COOKIE=cookie))
    m=re.search(r'Location: (\S+)',r.stdout); return (m.group(1) if m else ''),r.stdout
loc0,out0=loc()
chk(loc0=='/luci-static/ztjm/wds.htm',
    '实桩 分流：角色已选定且重启后 → 输 IP 进 WDS 界面')
open(T+'/state/role','w').write('ap\n')
loc1,_=loc(); chk(loc1=='/luci-static/ztjm/ap.htm','实桩 分流：角色 ap → 输 IP 进 AP 界面')
_an,ao=loc('')
chk(_an=='/luci-static/ztjm/ap.htm' and 'http-equiv="refresh"' not in ao,
    '实桩 分流（R384）：裸根 IP 未登录 → 默认 AP 界面，无 meta 回环')
adm=subprocess.run(['sh',cp],capture_output=True,text=True,
    env=dict(os.environ,HTTP_COOKIE='',QUERY_STRING='admin=1')).stdout
chk('Location: /cgi-bin/luci' in adm,
    '实桩 分流（R384）：显式后台意图 ?admin=1 → LuCI sysauth 登录页')
ok=subprocess.run(['sh',cp],capture_output=True,text=True,
    env=dict(os.environ,HTTP_COOKIE='sysauth_http=stub',QUERY_STRING='admin=1')).stdout
chk('Location: /luci-static/ztjm/admin.htm' in ok,
    '实桩 分流（R384）：sysauth_http + admin=1 → 系统后台，不卡登录页')

# ---- 4. 文档与不变量 ----
chk('## R384' in LG and 'role-unconfirmed' in LG and '默认 AP 界面' in LG,
    '唯一日志 R384 写清备份对齐与默认 AP 界面口径')
chk(hashlib.sha256(open('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh','rb').read()).hexdigest()
    =='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
    '6.18 主件 sha 不变（接线补丁锚点不动，固件仓零动作）')
shutil.rmtree(T,ignore_errors=True)
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R384 复核通过：首刷默认 AP 界面 / 后台才登录 / 切即生效 / 按 role 分流 / AP↔WDS 零按钮 全部可复验')
PY
