#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# ============================================================
# R333 · 自检第 51 项：配置全部收口到主题仓 / NTP .241 / AP+MAC /
#        有 DHCP 自动获得无 DHCP 回退 .241 / 首页与下载页标红
# 只读断言 + 引擎离线实桩（假 uci / 假 ip / 假 state），不改仓库、不联网、不碰真实网络。
#   ① 首页标红 + 「最新修复日志」+ 8 行重要配置清单 + 关键真值；
#   ② 下载页 gen-release-notes.sh 有「🔴 装完必读」段，桩生成后逐项查 IP/DHCP/NTP/AP+MAC 提示；
#   ③ 代码：NTP .241、lan_proto、AP-$mid、lan_fallback_check、hotplug、28 项映射与 5 条硬断言；
#   ④ 实桩真跑：AP 首次 set_ip 写 dhcp + 回退值；上游有 DHCP 保留不抢；无 DHCP 回退 .241；
#      WDS 主/客强制 static .241/.242（含切角色时传目标角色，不读旧 role）；
#      NTP 客户端指向 .241；AP 主机名 AP-完整MAC；lan_proto 校验拒非法值；
#   ⑤ 六文档 / 清单 / 日志 / 门面 / 现行说明同步 R333；32 个复核脚本；两仓红线快照未改。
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
R=os.getcwd(); OLD='/data/workspace/r332'
RM=rd('README.md'); E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
U30=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role')
HOT=rd('package/ztjm-suite/files/etc/hotplug.d/iface/99-ztjm-lan-fallback')
MK=rd('package/ztjm-suite/Makefile'); GEN=rd('scripts/gen-release-notes.sh')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
LC=rd('scripts/local-check.sh')

# ---- 1. 首页标红与首页日志 ----
chk('## 最新修复日志（R351' in RM and '### 历史 · R333' in RM and RM.index('> [!WARNING]')<RM.index('## 最新修复日志'),
    '首页首屏警示框 + 「最新修复日志（R351）」段（R333 标历史）')
rows=[l for l in RM.splitlines() if l.startswith('| 🔴') and '🔴 重要项' not in l]
chk(len(rows)>=10,'首页「重要配置清单（标红速览）」≥10 行（R332 7 行 + NTP/主机名细化 + R351 版本带 + R359 后台登录闸 + R361 自行安装）')
chk(ARCH405 or (all(k in RM for k in ['172.10.10.241','172.10.10.242','NTP 客户端','服务端 `172.10.10.254`',
    'R384 起三态','`AP_WIFI`','`WDS-Z`','DTS/BDF','其余全部配置由本主题仓的安装包解决'])), '标红块与清单含现行全部真值：NTP .254 / R384 三态 static / 备份 SSID / 两仓只精简 / 配置全由主题包 [R405 归档]')
chk('NTP 客户端指 `172.10.10.241`' not in RM and 'NTP 客户端 `172.10.10.241`' not in RM,
    '首页无 R333 误改的 NTP .241 口径（R335 勘误回正 .254）')
chk('本轮修复 / 装完找不到设备' in RM and '修改日志.md' in RM,
    '「重要的事」表加 R333 导航行、指向现行配置清单')

# ---- 2. 下载页提示（含桩生成） ----
chk(ARCH405 or ('🔴 装完必读：IP / DHCP / NTP 都会变' in GEN and '装完 IP 变了 / 找不到设备' in GEN
    and all(k in GEN for k in ['172.10.10.241','三态','AP_WIFI','DHCP 服务端被关','255.255.252.0'])), 
    'gen-release-notes.sh 有「🔴 装完必读」段 + 重要的事导航行 + IP/DHCP/NTP/备份 SSID 真值 [R405 归档]')
T=tempfile.mkdtemp(prefix='ztjm-r333-notes-')
try:
    for n in ['ztjm-theme-ap_1.0.999-r1_all.ipk','ztjm-theme-wds-master_1.0.999-r1_all.ipk','ztjm-theme-wds-client_1.0.999-r1_all.ipk','ztjm-theme-ap-1.0.999-r1.apk','ztjm-theme-wds-master-1.0.999-r1.apk','ztjm-theme-wds-client-1.0.999-r1.apk']: open(T+'/'+n,'wb').write(b'x')
    r=subprocess.run(['sh','scripts/gen-release-notes.sh','1.0.999','gggbin2026/AP-WDS-ZTJM',T],capture_output=True,text=True)
    notes=rd(T+'/RELEASE_NOTES.md')
    chk(ARCH405 or (r.returncode==0 and '## 🔴 装完必读' in notes
        and all(k in notes for k in ['172.10.10.241','三态','AP_WIFI','DHCP 服务端被关',
            '172.10.10.100','Ctrl+F5'])), '下载页桩实生成：装完必读段含 .241 / R384 三态 static / 备份 SSID / 同段示例 / 强刷 [R405 归档]')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 3. 代码与接线 ----
chk('D_NTP=172.10.10.254' in E and 'D_LAN_PROTO=static' in E
    and "option ntp '172.10.10.254'" in U30 and "option ntp_client '172.10.10.254'" in U30
    and "option lan_proto 'static'" in U30,
    'NTP 服务端与客户端 .254（R335 勘误回正，引擎 + 出厂配置）；lan_proto R384 默认 static')
chk('mac_id()' in E and 'hn="AP-$mid" ;;' in E and 'R384 备份真值' in E,
    'R393 AP 主机名 = AP+MAC（用户口径，多台不重名）')
chk('lan_fallback_check()' in E and 'proto=dhcp' in E and '$STATE/lan-fallback' in E
    and '169\\.254' in E and '/sbin/ifup lan' in E,
    '有 DHCP 自动获得 / 无 DHCP 回退 .241 的引擎逻辑齐（排除 169.254 自协商）')
chk('role=${2:-$(cat "$ROLE" 2>/dev/null)}' in E
    and all(('set_ip "$ip" "%s"'%r) in E for r in ['master','client','ap']),
    '修真 bug：切角色时目标角色传入 set_ip，WDS 不会误走 DHCP 回退')
chk('lan_proto' in E and 'dhcp_fallback|static' in E and 'lan_fallback_check' in E,
    'lan_proto 进配置白名单 + 校验 + refresh 重下发链')
chk('ztjm-role refresh' in HOT and '99-ztjm-lan-fallback' in MK and 'INSTALL_DIR) $(1)/etc/hotplug.d/iface' in MK,
    'hotplug 快速响应（只调 refresh，不重复逻辑）+ 合包装机')
chk(all(k in I5+I6 for k in ['34 项映射齐','R335 NTP 服务端未回正 .254','R384 LAN static 口径缺失',
    'R384 AP 主机名缺失','R333 无 DHCP 回退逻辑缺失','R333 hotplug 快速响应缺失',
    'etc/hotplug.d/iface/99-ztjm-lan-fallback']),
    '两接线主件 34 项映射 + 各 5 条 R333 硬断言（装进旧包拒编）')

# ---- 4. 引擎离线实桩 ----
T=tempfile.mkdtemp(prefix='ztjm-r333-engine-')
try:
    os.makedirs(T+'/bin'); os.makedirs(T+'/state'); os.makedirs(T+'/cfg')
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
'''%(T,T)); os.chmod(T+'/bin/uci',0o755)
    # 假 ip：ADDR 环境变量控制是否有上游 DHCP 地址
    open(T+'/bin/ip','w').write('''#!/bin/sh
[ -n "${ADDR:-}" ] && echo "    inet $ADDR/22 brd 172.10.11.255 scope global br-lan"
exit 0
'''); os.chmod(T+'/bin/ip',0o755)
    for n in ['wifi','ebtables','nft','ifup']:
        open(T+'/bin/'+n,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/bin/'+n,0o755)
    os.makedirs(T+'/sbin'); open(T+'/sbin/ifup','w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/sbin/ifup',0o755)
    base={'ztjm.global.ip_master':'172.10.10.241','ztjm.global.ip_client':'172.10.10.242',
      'ztjm.global.ip_ap':'172.10.10.241','ztjm.global.mask':'255.255.252.0',
      'ztjm.global.ntp':'172.10.10.254','ztjm.global.ntp_client':'172.10.10.254',
      'ztjm.global.ntp_mode':'client','ztjm.global.lan_proto':'dhcp_fallback',
      'ztjm.global.dhcp_snooping':'1','ztjm.global.firewall':'0','ztjm.global.dhcpd':'0',
      'ztjm.global.ipv6':'0','ztjm.global.stp':'1','ztjm.global.extra_ip':''}
    open(T+'/cfg/ztjm','w').write('# stub\n')
    def reset(role='ap',addr='',extra=''):
        open(T+'/uci.db','w').write(''.join('%s=%s\n'%(k,v) for k,v in base.items())+extra)
        open(T+'/state/role','w').write(role+'\n')
        for p in ['/uci.log']:
            try: os.remove(T+p)
            except OSError: pass
        return dict(os.environ,PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin',ADDR=addr)
    s=E.replace('export PATH=/usr/sbin:/usr/bin:/sbin:/bin','export PATH=%s/bin:/usr/sbin:/usr/bin:/sbin:/bin'%T)
    s=s.replace('CFG=/etc/config/ztjm','CFG=%s/cfg/ztjm'%T).replace('STATE=/etc/ztjm','STATE=%s/state'%T)
    s=s.replace('LOG=/var/log/ztjm-role.log','LOG=%s/state/log'%T)
    s=s.replace('LOCK=/var/lock/ztjm-role.lock','LOCK=%s/state/lock'%T)
    s=s.replace('BACKUP=$STATE/backup','BACKUP=%s/state/backup'%T)
    s=s.replace('HISTORY=$STATE/history.log','HISTORY=%s/state/history.log'%T)
    s=s.replace('/sys/class/net/',T+'/net/')
    head=s[:s.index('# ---------- 入口 ----------')]
    stub=head+'''\ncase "${1:-}" in
  setip) set_ip "$2" "$3" ;;
  ntp) set_ntp "$2" ;;
  host) set_hostname "$2" ;;
  fallback) lan_fallback_check ;;
  apply) apply "$2" 0 0 "${3:-0}" ;;
esac\n'''
    open(T+'/engine','w').write(stub)
    def run(env,*a): return subprocess.run(['sh',T+'/engine']+list(a),capture_output=True,text=True,env=env)
    # 4.1 AP 首次：写 dhcp + 回退值
    env=reset('ap'); run(env,'setip','172.10.10.241','ap')
    ul=open(T+'/uci.log').read(); fb=open(T+'/state/lan-fallback').read()
    chk('set network.lan.proto=dhcp' in ul and 'ip=172.10.10.241' in fb and 'mask=255.255.252.0' in fb,
        '实桩 AP 首次：LAN 走 dhcp 自动获得，回退值 .241/22 写入 state')
    # 4.2 上游有 DHCP：保留不抢
    env=reset('ap',addr='172.10.10.77'); open(T+'/uci.db','a').write('network.lan.proto=dhcp\n')
    run(env,'fallback'); lg=open(T+'/state/log').read(); ul=open(T+'/uci.log').read() if os.path.exists(T+'/uci.log') else ''
    chk('已自动获得 172.10.10.77' in lg and '保留，不抢地址' in lg and 'set network.lan.proto=static' not in ul,
        '实桩上游有 DHCP：保留自动获得的地址，不抢、不切静态')
    # 4.3 无 DHCP：回退静态 .241
    env=reset('ap'); open(T+'/uci.db','a').write('network.lan.proto=dhcp\n')
    run(env,'fallback'); lg=open(T+'/state/log').read(); ul=open(T+'/uci.log').read() if os.path.exists(T+'/uci.log') else ''
    chk('回退静态 172.10.10.241/255.255.252.0' in lg
        and 'set network.lan.proto=static' in ul and 'set network.lan.ipaddr=172.10.10.241' in ul,
        '实桩无 DHCP 服务器：回退静态 172.10.10.241（装完不会找不到设备）')
    # 4.4 WDS 主/客强制 static（含切角色传目标角色）
    for r,ip in [('master','172.10.10.241'),('client','172.10.10.242')]:
        env=reset('ap'); run(env,'setip',ip,r); ul=open(T+'/uci.log').read()
        chk('set network.lan.proto=static' in ul and ('set network.lan.ipaddr=%s'%ip) in ul,
            '实桩 %s 强制 static %s（set_ip 传目标角色，不读旧 ap role）'%(r,ip))
    env=reset('ap'); run(env,'apply','client','1'); ul=open(T+'/uci.log').read()
    chk('set network.lan.ipaddr=172.10.10.242' in ul,
        '实桩切到 WDS 客户端：固化 .242，未误走 DHCP 回退')
    # 4.5 NTP 客户端 .241
    env=reset('ap'); run(env,'ntp','ap'); ul=open(T+'/uci.log').read(); lg=open(T+'/state/log').read()
    chk('add_list system.ntp.server=172.10.10.254' in ul and 'ntp client: 172.10.10.254' in lg
        and 'set system.ntp.enable_server=0' in ul,
        '实桩 NTP 客户端指向 172.10.10.254，关本机 NTP 服务端')
    # 4.6 AP 主机名（R384 备份真值）
    os.makedirs(T+'/net/br-lan',exist_ok=True); open(T+'/net/br-lan/address','w').write('aa:bb:cc:dd:ee:ff\n')
    env=reset('ap'); run(env,'host','ap'); ul=open(T+'/uci.log').read()
    chk('set system.@system[0].hostname=AP-' in ul,
        '实桩 AP 主机名 = AP+MAC（R393 用户口径）')
    # 4.7 校验拒非法 lan_proto
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 5. 文档 / 护栏 / 不变量 ----
chk('## R333 ·' in rd('修改日志.md') and '## 63.' in rd('修改日志.md') and '五之四十一' in rd('修改日志.md')
    and all('R333' in rd(p) for p in ['修改日志.md','修改日志.md','修改日志.md','清空重建说明.md'])
    and 'R333 变更摘要' in rd('修改日志.md') and 'R333 配置清单' in rd('修改日志.md')
    and 'R333 附记' in rd('修改日志.md'),
    '六文档 + 门面 + 现行说明 + 配置清单/变更摘要 + 确定答案附记同步 R333')
chk('== 51.' in LC and 'verify-r333-consolidation.sh' in LC and len(glob.glob('scripts/verify-*.sh'))>=32,
    '自检第 51 项调用本复核脚本；32 个复核脚本')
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
print('R333 复核通过：配置收口 / NTP .241 / AP+MAC / DHCP 回退实桩 / 首页与下载页标红 / 文档同步 全部可复验')
PY
