#!/bin/sh
# ============================================================
# R363 · 自检第 72 项：刷机首次开机三症状护栏
#   ① 34 脚本补 uhttpd.main.cgi_prefix（只补缺）→ 13 段 CGI 可达、型号能读
#   ② requireLogin 只跳一次（sessionStorage 标记）→ 不形成每秒刷新重定向循环
#   ③ board_model 多级只读真值（board.json 的 model.name / 板名）→ 机型不编造
#   ④ 引擎离线实桩真跑 boot：STATE 无条件建、uci 最终 .241/22、ifup 串行 1~2 次（R369 回落后同步）
#   ⑤ 三份 JS 逐字节一致、接线主件 sha 不变
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,tempfile,subprocess,shutil,hashlib,glob
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); G=rd('package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard')
JS=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
D=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh'); E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
LG=rd('修改日志.md'); GN=rd('scripts/gen-release-notes.sh'); RM=rd('README.md')

# ---- 1. CGI 前缀只补缺 ----
chk("CGI=\"$(uci -q get uhttpd.main.cgi_prefix 2>/dev/null)\"" in G
    and "[ -z \"$CGI\" ]" in G and "uhttpd.main.cgi_prefix='/cgi-bin'" in G,
    '34 脚本：cgi_prefix 仅在缺失时补 /cgi-bin，用户/固件仓已设值一律不动')
chk('chmod +x /www/cgi-bin/ztjm-data' in G and 'TARGET=index.html' in G
    and 'uhttpd.main.index_page' in G,
    '34 脚本：CGI 可执行位与根入口唯一写者口径不变')
chk('cgi_prefix' not in rd('package/ztjm-suite/files/etc/uci-defaults/33_ztjm-ui-entry'),
    '33 自愈仍只管静态资源，不与 34 双写 uhttpd 配置')

# ---- 2. 登录跳转只一次 ----
chk("var k = 'ztjm-login-redirect'" in JS
    and "sessionStorage.getItem(k) === '1'" in JS and "sessionStorage.setItem(k, '1')" in JS
    and "sessionStorage.removeItem(k)" in JS and JS.count("location.replace('/luci-static/ztjm/login.htm')")==1,
    'requireLogin：跳转前写标记、跳本仓登录页一次，杜绝每秒刷新重定向循环')
chk('13 段真值照常' in JS and '后台登录闸拦截' in JS,
    'requireLogin 注释写清：停在本页不白屏、写存类仍由后台登录闸拦')
js3=[p for p in ['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
   'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
   'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']]
chk(len(set(h(p) for p in js3))==1,'三份 ztjm.js 逐字节一致（防回归口径不变）')
chk('本界面任何修改保存，需先正确登录系统后台后才能修改和保存。' in JS,
    '统一短句仍在，R359 闸不受本轮影响')

# ---- 3. 型号真值 ----
chk('jsonfilter -i /etc/board.json -e' in D and '@.model.name' in D
    and 'command -v jsonfilter' in D and 'sed -n' in D
    and '/tmp/sysinfo/board_name' in D and '不写死机型常量' in D,
    'R366 型号真值：jsonfilter 优先 + sed 回退 + 板名回退，缺 jsonfilter 也不丢机型')
chk('禁止 echo 示例值' in D and 'null' in D,
    '取数铁律不变：取不到输出 null → 页面 --，不补演示值')

# ---- 4. 引擎离线实桩：boot 全流程 ----
T=tempfile.mkdtemp(prefix='ztjm-r363-')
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
for n in ['wifi','ebtables','nft','date','logger','ubus']:
    open(T+'/bin/'+n,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/bin/'+n,0o755)
open(T+'/sbin/ifup','w').write('#!/bin/sh\necho "$*" >> "%s/ifup.log"\nexit 0\n'%T); os.chmod(T+'/sbin/ifup',0o755)
# 故意不建 STATE，模拟 uci-defaults 被跳过的首次开机
shutil.copyfile(R+'/package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf',T+'/matrix.conf')
base={'ztjm.global.ip_master':'172.10.10.241','ztjm.global.ip_client':'172.10.10.242',
  'ztjm.global.ip_ap':'172.10.10.241','ztjm.global.mask':'255.255.252.0',
  'ztjm.global.ntp':'172.10.10.254','ztjm.global.ntp_mode':'client',
  'ztjm.global.lan_proto':'dhcp_fallback','ztjm.global.htmode_5g':'HE160','ztjm.global.htmode_24':'HE40',
  'ztjm.global.dhcp_snooping':'1','ztjm.global.firewall':'0','ztjm.global.dhcpd':'0',
  'ztjm.global.ipv6':'0','ztjm.global.stp':'1','ztjm.global.extra_ip':'172.10.10.254',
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
head=s[:s.index('# ---------- 入口 ----------')]
bb=E[E.index('\tboot)'):E.index('\trefresh)')].replace('\tboot)','boot_stub() {').replace('\t\t','  ')
bb='\n'.join(l for l in bb.splitlines() if l.strip()!=';;')+'\n}\n'
open(T+'/engine','w').write(head+'\n'+bb+'\ncase "${1:-}" in boot) boot_stub ;; esac\n')
env=dict(os.environ,PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin',FAKE_KERN='6.18.64')
r=subprocess.run(['sh',T+'/engine','boot'],capture_output=True,text=True,env=env)
U=open(T+'/uci.log').read() if os.path.exists(T+'/uci.log') else ''
L=open(T+'/state/log').read() if os.path.exists(T+'/state/log') else ''
IF=open(T+'/ifup.log').read().splitlines() if os.path.exists(T+'/ifup.log') else []
DB=dict(l.split('=',1) for l in open(T+'/uci.db').read().splitlines() if '=' in l)
chk(r.returncode==0,'实桩 boot：uci-defaults 被跳过、STATE 不存在时仍完整跑完（'+r.stderr[:120]+'）')
chk(os.path.isdir(T+'/state') and open(T+'/state/role').read().strip()=='ap',
    '实桩 boot：无条件建 STATE 并补默认角色 ap')
chk('set network.lan.proto=static' in U and 'set network.lan.proto=dhcp' not in U,
    '实桩 boot：R370 出厂直落 static（不经 dhcp_fallback 先切 dhcp），uci 链路真跑')
chk(DB.get('network.lan.proto')=='static' and DB.get('network.lan.ipaddr')=='172.10.10.241'
    and DB.get('network.lan.netmask')=='255.255.252.0',
    '实桩 boot：uci 最终 = 静态 172.10.10.241/22（不再停在 192.168.1.1）')
chk(1 <= len(IF) <= 3 and all(x.strip()=='lan' for x in IF),
    '实桩 boot：ifup lan 串行 1~3 次（R363 标记去重 + R369 运行态同步 + R376 落地自愈仅 runtime 空时补一次，无并发）')
chk(not os.path.isfile(T+'/state/lan-pending')
    and ('串行完成' in L or '运行态同步' in L),
    '实桩 boot：无 lan-pending 残留，运行态同步已跑，hotplug refresh 不重复抖网络')
chk('apply_lan_pending()' in E and '$STATE/lan-pending' in E and 'apply_lan_baseline' in E,
    'R365 引擎：apply_lan_pending 串行应用 + apply_lan_baseline 首刷仅 LAN 收敛')

# ---- 5. 文档与不变量 ----
chk('## R363' in LG and 'cgi_prefix' in LG and '每秒' in LG,
    '唯一日志 R363 写清三症状与修复口径')
chk('sh /tmp/ztjm-install-offline.sh' in RM,'首页一行安装命令不变')
chk(h('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
    =='9f937a9f197ec1bae97308971c3d4fc3bcebb45865d352b25e1916cd5f70b410',
    '6.18 主件 sha 不变（接线补丁 5 条目锚点不动，固件仓零动作）')
shutil.rmtree(T,ignore_errors=True)
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R363 复核通过：CGI 前缀补缺 / 登录跳转只一次 / 型号真值回退 / boot 单次 ifup 收敛 .241 全部可复验')
PY
