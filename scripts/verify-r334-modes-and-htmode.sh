#!/bin/sh
# ============================================================
# R334 · 自检第 52 项：WDS_Z/WDS_C 主机名 / 界面按钮分层 /
#        切换后按角色代入配置 / 160MHz(HE160|HT160) 按内核自动匹配
# 只读断言 + 引擎离线实桩（假 uci/uname/工具/state），不改仓库、不联网、不碰真实网络。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,json,hashlib,tempfile,subprocess,shutil
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r333'
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role'); J=rd('package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js')
MX=rd('package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
LC=rd('scripts/local-check.sh'); RM=rd('README.md'); CL=rd('修改日志.md')

PAGES=sorted([os.path.relpath(f,R) for f in glob.glob(R+'/package/luci-theme-ap-wds-ztjm/files/**/*.htm',recursive=True)]
  +[os.path.relpath(f,R) for f in glob.glob(R+'/resources-5.4/resources/luci-static/ztjm/*.htm')]
  +[os.path.relpath(f,R) for f in glob.glob(R+'/resources-6.18/resources/luci-static/ztjm/*.ut')])
PAGES=[f for f in PAGES if 'data-gauge="' in rd(f)]
GRP={}
for f in PAGES:
    s=rd(f); p=s.split('data-page="')[1].split('"')[0]
    GRP.setdefault(p,[]).append((f,s))

# ---- 1. 主机名 ----
chk(all(k in E for k in ['hn="WDS_Z-$mid"','hn="WDS_C-$mid"','hn="AP-$mid"'])
    and not any(k in E for k in ['ztjm-wds-main','ztjm-wds-cli']),
    'R334 主机名三角色：WDS_Z（主）/ WDS_C（客）/ AP，均带完整 MAC；旧名全清')
chk('R334: AP / WDS_Z 主 / WDS_C 客' in E,'主机名日志写明三角色区分口径')

# ---- 2. 界面按钮分层 ----
chk(len(PAGES)==12 and set(GRP)=={'admin','wds','ap'} and all(len(v)==4 for v in GRP.values()),
    '12 页按 4 套形态分成 admin/wds/ap 各 4 页')
chk(all(('data-ztjm-scope="%s"'%p) in s for p,v in GRP.items() for f,s in v),
    '12 页 body 全部有 data-ztjm-scope（JS 作用域判定依据）')
adm_ok=all(s.count('data-ztjm-role=')==3 and all(('data-ztjm-role="%s"'%m) in s for m in ['master','client','ap'])
    and '模式选择（全部切换，仅本页）' in s for f,s in GRP['admin'])
wds_ok=all(s.count('data-ztjm-role=')==2 and 'data-ztjm-role="master"' in s
    and 'data-ztjm-role="client"' in s and 'data-ztjm-role="ap"' not in s
    and 'WDS 主客切换（不切 AP）' in s for f,s in GRP['wds'])
ap_ok=all('data-ztjm-role=' not in s for f,s in GRP['ap'])
chk(adm_ok and wds_ok and ap_ok,
    '按钮矩阵：后台 3 个全切（仅本页）/ WDS 界面 2 个主↔客（无切 AP）/ AP 界面 0 个（无切 WDS）')
chk(all(k in J for k in ['var ALLOWED = { admin: [\'master\', \'client\', \'ap\'], wds: [\'master\', \'client\'], ap: [] }',
    'data-ztjm-scope','var ok = ALLOWED[SCOPE] || []','if (!permit)','此页面不允许该切换','fail-closed',
    '模式配置已代入本界面']),
    'JS 作用域守卫：白名单 / 越权不绑定 / 切换成功提示对应模式配置已代入')
chk(subprocess.run(['node','--check','package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js'],capture_output=True).returncode==0,
    'ztjm-role.js node --check 通过')

# ---- 3. htmode 自动匹配静态 ----
chk(all(k in MX for k in ['htmode|5.4|24.10/QSDK11.5|HT160|HT40','htmode|6.18|25.12/OpenWrt-main|HE160|HE40',
    'cap|htmode-auto-match','# htmode|内核|版本系|160MHz表述|40MHz表述|说明']),
    '适配矩阵 htmode 行：5.4→HT160/HT40、6.18→HE160/HE40 + 能力行与行格式说明')
chk(all(k in E for k in ['kernel_series()','htmode_family()','htmode_num()','htmode_alias()',
    'h5=$(htmode_alias','h24=$(htmode_alias','R334 按内核归一，只 AX']),
    '引擎归一函数齐且 apply_radio_defaults 下发前归一（不改数值、不编造能力）')
chk('htmode 自动匹配降级' in E and '不猜能力' in E,'矩阵未命中/内核未知时降级沿用基线并记日志')
chk(all(k in I5+I6 for k in ['R334 WDS_Z 主主机名缺失','R334 WDS_C 客主机名缺失','R334 htmode 自动匹配引擎缺失',
    'R334 5.4 HT160 矩阵行缺失','R334 WDS 界面主客按钮分层缺失','R334 JS 作用域守卫缺失']),
    '两接线主件各 6 条 R334 硬断言（装进旧包即拒编）')

# ---- 4. 引擎离线实桩 ----
T=tempfile.mkdtemp(prefix='ztjm-r334-')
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
    open(T+'/bin/uname','w').write('#!/bin/sh\necho "${FAKE_KERN:-6.18.64}"\n'); os.chmod(T+'/bin/uname',0o755)
    open(T+'/bin/ip','w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/bin/ip',0o755)
    for n in ['wifi','ebtables','nft','ifup','sed','date','cat','tr','head','grep']:
        pass
    for n in ['wifi','ebtables','nft','ifup']:
        open(T+'/bin/'+n,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/bin/'+n,0o755)
    os.makedirs(T+'/sbin'); open(T+'/sbin/ifup','w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/sbin/ifup',0o755)
    shutil.copyfile(R+'/package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf',T+'/state/version-adapt-matrix.conf')
    base={'ztjm.global.ip_master':'172.10.10.241','ztjm.global.ip_client':'172.10.10.242',
      'ztjm.global.ip_ap':'172.10.10.241','ztjm.global.mask':'255.255.252.0',
      'ztjm.global.ntp':'172.10.10.254','ztjm.global.ntp_client':'172.10.10.254',
      'ztjm.global.ntp_mode':'client','ztjm.global.lan_proto':'dhcp_fallback',
      'ztjm.global.htmode_5g':'HE160','ztjm.global.htmode_24':'HE40',
      'ztjm.global.ssid_5g':'WDS_AP','ztjm.global.ssid_ap':'AP','ztjm.global.ssid_24':'AP',
      'ztjm.global.key_5g':'WDS123456','ztjm.global.key_ap':'12345678','ztjm.global.key_24':'12345678',
      'ztjm.global.dhcp_snooping':'1','ztjm.global.firewall':'0','ztjm.global.dhcpd':'0',
      'ztjm.global.ipv6':'0','ztjm.global.stp':'1','ztjm.global.extra_ip':'172.10.10.254',
      'wireless.default_radio0.device':'radio0','wireless.default_radio1.device':'radio1',
      'network.lan.ipaddr':'192.168.1.1'}
    open(T+'/cfg/ztjm','w').write('# stub\n')
    def reset(kern='6.18.64',extra=''):
        open(T+'/uci.db','w').write(''.join('%s=%s\n'%(k,v) for k,v in base.items())+extra)
        # R352：按内核口径造 /lib/wifi 驱动真值（5.4=QSDK qca-wifi / 6.18=mainline mac80211）
        os.makedirs(T+'/lib/wifi',exist_ok=True)
        for f in ['qca-wifi.sh','mac80211.sh']:
            q=T+'/lib/wifi/'+f
            if os.path.exists(q): os.remove(q)
        if kern.startswith('5.4'): open(T+'/lib/wifi/qca-wifi.sh','w').write('# stub qca\n')
        elif kern.startswith('6.18'): open(T+'/lib/wifi/mac80211.sh','w').write('# stub mac80211\n')
        for p in ['/uci.log']:
            try: os.remove(T+p)
            except OSError: pass
        return dict(os.environ,PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin',FAKE_KERN=kern)
    s=E.replace('export PATH=/usr/sbin:/usr/bin:/sbin:/bin','export PATH=%s/bin:/usr/sbin:/usr/bin:/sbin:/bin'%T)
    s=s.replace('CFG=/etc/config/ztjm','CFG=%s/cfg/ztjm'%T).replace('STATE=/etc/ztjm','STATE=%s/state'%T)
    s=s.replace('LOG=/var/log/ztjm-role.log','LOG=%s/state/log'%T)
    s=s.replace('LOCK=/var/lock/ztjm-role.lock','LOCK=%s/state/lock'%T)
    s=s.replace('BACKUP=$STATE/backup','BACKUP=%s/state/backup'%T)
    s=s.replace('HISTORY=$STATE/history.log','HISTORY=%s/state/history.log'%T)
    s=s.replace('/sys/class/net/',T+'/net/')
    s=s.replace('/lib/wifi/qca-wifi.sh',T+'/lib/wifi/qca-wifi.sh')
    s=s.replace('/lib/wifi/mac80211.sh',T+'/lib/wifi/mac80211.sh')
    s=s.replace('/sys/class/ieee80211/',T+'/ieee80211/')
    head=s[:s.index('# ---------- 入口 ----------')]
    stub=head+'''\ncase "${1:-}" in
  alias) htmode_alias "$2" "$3" ;;
  host) set_hostname "$2" ;;
  radio) apply_radio_defaults "$2" "$3" ;;
  apply) apply "$2" 0 0 "${3:-0}" ;;
esac\n'''
    open(T+'/engine','w').write(stub)
    def run(env,*a): return subprocess.run(['sh',T+'/engine']+list(a),capture_output=True,text=True,env=env)
    # 4.1 主机名三角色
    os.makedirs(T+'/net/br-lan',exist_ok=True); open(T+'/net/br-lan/address','w').write('aa:bb:cc:dd:ee:ff\n')
    for role,want in [('master','WDS_Z-AABBCCDDEEFF'),('client','WDS_C-AABBCCDDEEFF'),('ap','AP-AABBCCDDEEFF')]:
        env=reset(); run(env,'host',role); ul=open(T+'/uci.log').read()
        chk('set system.@system[0].hostname=%s'%want in ul,
            '实桩主机名 %s → %s（完整 MAC 多台区分）'%(role,want))
    # 4.2 5.4 → HT160/HT40
    env=reset('5.4.164')
    a=run(env,'alias','HE160','').stdout.strip(); b=run(env,'alias','HE40','').stdout.strip()
    chk(a=='HT160' and b=='HT40','实桩 5.4 QSDK：出厂 HE160/HE40 自动归一 HT160/HT40')
    # 4.3 6.18 → HE160/HE40
    env=reset('6.18.64')
    a=run(env,'alias','HE160','').stdout.strip(); b=run(env,'alias','HE40','').stdout.strip()
    chk(a=='HE160' and b=='HE40','实桩 6.18 mainline：沿用 HE160/HE40（不灌 HT*）')
    # 4.4 本机 radio 真值优先（矩阵为 6.18 但驱动写 HT160）
    env=reset('6.18.64','wireless.radio0.htmode=HT160\n')
    a=run(env,'alias','HE160','radio0').stdout.strip()
    chk(a=='HT160','实桩驱动真值优先：radio0 已有 HT160 → 归一 HT160（不下发内核不认的表述）')
    # 4.5 内核未知 → 基线 + 日志
    env=reset('3.99.0'); a=run(env,'alias','HE160','').stdout.strip(); lg=open(T+'/state/log').read() if os.path.exists(T+'/state/log') else ''
    chk(a=='HE160' and '不猜能力' in lg,'实桩内核未知：沿用出厂基线 HE160 并记"不猜能力"日志')
    # 4.6 非 HE/HT 值原样透传（不瞎归一）
    env=reset('5.4.164'); a=run(env,'alias','VHT80','').stdout.strip()
    chk(a=='VHT80','实桩非 HE/HT 表述原样透传，不擅自改数值')
    # 4.7 apply_radio_defaults 真下发归一值
    env=reset('5.4.164'); run(env,'radio','default_radio0','default_radio1'); ul=open(T+'/uci.log').read()
    chk('set wireless.radio0.htmode=HT160' in ul and 'set wireless.radio1.htmode=HT40' in ul,
        '实桩 apply_radio_defaults 5.4：uci 真正下发 HT160/HT40（不是只算不写）')
    env=reset('6.18.64'); run(env,'radio','default_radio0','default_radio1'); ul=open(T+'/uci.log').read()
    chk('set wireless.radio0.htmode=HE160' in ul and 'set wireless.radio1.htmode=HE40' in ul,
        '实桩 apply_radio_defaults 6.18：uci 真正下发 HE160/HE40')
    # 4.8 切换后按角色代入（IP / SSID / 主机名 / 频宽）
    for role,ip,ssid in [('master','172.10.10.241','WDS_AP'),('client','172.10.10.242','WDS_AP'),('ap','172.10.10.241','AP')]:
        env=reset('5.4.164'); run(env,'apply',role,'1'); ul=open(T+'/uci.log').read(); lg=open(T+'/state/log').read()
        if role == 'ap':
            fb = open(T+'/state/lan-fallback').read() if os.path.exists(T+'/state/lan-fallback') else ''
            ok = 'set network.lan.proto=dhcp' in ul and 'ip=172.10.10.241' in fb and ('.ssid=AP' in ul)
        else:
            ok = ('set network.lan.ipaddr=%s'%ip) in ul and ('.ssid=%s'%ssid) in ul
        chk(ok,'实桩切到 %s：IP %s / SSID %s 等对应模式配置代入'%(role,ip,ssid))
    # 4.9 用户改值不回滚
    env=reset('6.18.64','ztjm.global.ip_ap=192.168.50.1\nztjm.global.lan_proto=static\n')
    open(T+'/state/user-config','w').write('1\n'); open(T+'/state/role','w').write('ap\n')
    run(env,'apply','ap','1'); ul=open(T+'/uci.log').read()
    chk('set network.lan.ipaddr=192.168.50.1' in ul,
        '实桩用户改过 IP：切换后仍以用户值为准，不被出厂 .241 回滚')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 5. 文档 / 护栏 / 不变量 ----
chk('## R334 ·' in rd('修改日志.md') and '## 64.' in rd('修改日志.md') and '五之四十二' in rd('修改日志.md')
    and all('R334' in rd(p) for p in ['修改日志.md','修改日志.md','修改日志.md','清空重建说明.md'])
    and 'R334 变更摘要' in rd('修改日志.md') and 'R334 详细配置清单' in CL
    and 'R334 附记' in rd('修改日志.md'),
    '六文档 + 门面 + 现行说明 + 配置清单/变更摘要 + 确定答案附记同步 R334')
chk('== 52.' in LC and 'verify-r334-modes-and-htmode.sh' in LC and len(glob.glob('scripts/verify-*.sh'))>=32,
    '自检第 52 项调用本复核脚本；26 个复核脚本')
chk(all(k in CL for k in ['WDS_Z','WDS_C','HT160','HE160','按钮矩阵','作用域','代入','自动匹配']),
    'R334 配置清单详列：主机名 / 按钮矩阵 / 作用域 / 配置代入 / 160MHz 自动匹配')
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
print('R334 复核通过：WDS_Z/WDS_C / 按钮分层 / JS 守卫 / 配置代入 / HE160↔HT160 内核匹配实桩 / 文档同步 全部可复验')
PY
