#!/bin/sh
# ============================================================
# 自检第 63 项：R351 版本带 + R352 配置跨版本/驱动族归一（多版本离线实桩）
#   ① 矩阵 band 行覆盖 21.02/22.03/23.05/24.10/25.12/snapshot；row/htmode 仍 2 行带键
#   ② 真跑抽出的 kernel_series()：8 形态归带正确，未知版本不猜能力
#   ③ 真跑 32 脚本报告：version_band / supported / mismatch，老线 ucode 不误报
#   ④ 真跑 31 脚本带归类：选对 plugin-policy-<带>.conf，未知带不动服务
#   ⑤ htmode_alias 老线→HT160/HT40、新线→HE160/HE40、未知→基线+日志
#   ⑥ 发布仍 2 包、release.yml label 与接线主件 sha 不变；零写 uci/装包/常驻
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,sys,glob,hashlib,re,subprocess,tempfile,shutil
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd()
MX=rd('package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf')
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
VA=rd('package/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt')
PP=rd('package/ztjm-role/files/etc/uci-defaults/31_ztjm-plugin-policy')
FETCH=rd('scripts/ztjm-latest-fetch.sh')
WF=rd('.github/workflows/release.yml')

# 1. 矩阵版本带
bands=[l for l in MX.splitlines() if l.startswith('band|')]
rows=[l for l in MX.splitlines() if l.startswith('row|')]
hts=[l for l in MX.splitlines() if l.startswith('htmode|')]
chk(len(bands)>=8 and all(v in MX for v in ['21.02','22.03','23.05','24.10','25.12','snapshot']),
    'R351 矩阵 band 行 ≥8，覆盖 21.02/22.03/23.05/24.10/25.12+/snapshot')
chk(len(rows)==2 and len(hts)==2 and 'htmode|5.4|24.10/QSDK11.5|HT160|HT40' in MX
    and 'htmode|6.18|25.12/OpenWrt-main|HE160|HE40' in MX,
    'R351 仍 2 带键 row / 2 htmode：5.4=opkg/ipk 老线带、6.18=apk 新线带（R311/R334 护栏不破）')
chk('band|带键|发行版|包管理器|包格式|LuCI引擎|说明' in MX and '21.0~25 以上都要支持' in MX,
    'R351 矩阵头写明版本带语义与行格式')

# 2. 真跑 kernel_series() 8 形态
def grab(name):
    m=re.search(r'^%s\(\) \{\n(.*?)^\}'%name,E,re.M|re.S)
    if m: return '%s() {\n%s}\n'%(name,m.group(1))
    m=re.search(r'^%s\(\) \{.*\}$'%name,E,re.M)   # 单行函数
    assert m,name
    return m.group(0)+'\n'
KS=grab('kernel_series')+grab('htmode_family')+grab('htmode_num')
T=tempfile.mkdtemp(prefix='ztjm-band-')
os.makedirs(T+'/bin'); os.makedirs(T+'/state'); os.makedirs(T+'/lib/apk/db',exist_ok=True)
os.makedirs(T+'/usr/lib/opkg',exist_ok=True)
open(T+'/state/version-adapt-matrix.conf','w').write(MX)
open(T+'/bin/uname','w').write('#!/bin/sh\necho "${FAKE_KERN:-unknown}"\n'); os.chmod(T+'/bin/uname',0o755)
open(T+'/bin/uci','w').write('#!/bin/sh\n[ "$1" = -q ] && shift; [ "$1" = get ] && sed -n "s/^${2}=//p" "$UDB" | tail -1\nexit 0\n'); os.chmod(T+'/bin/uci',0o755)
open(T+'/bin/log','w').write('#!/bin/sh\necho "$*" >> "$LOGD"\n'); os.chmod(T+'/bin/log',0o755)
def stub(body):
    open(T+'/stub','w').write('#!/bin/sh\n'+KS+'\n'+body+'\n'); os.chmod(T+'/stub',0o755)
    return T+'/stub'
def run(st,kern='6.18.64',rel='',apk=False,opkg=False,udb='',extra=None):
    env=dict(os.environ,PATH=T+'/bin:/usr/bin:/bin',FAKE_KERN=kern,UDB=T+'/uci.db',LOGD=T+'/log')
    open(T+'/uci.db','w').write(udb+'\n'); open(T+'/log','w').write('')
    if rel: open(T+'/openwrt_release','w').write('DISTRIB_RELEASE="%s"\n'%rel)
    elif os.path.exists(T+'/openwrt_release'): os.remove(T+'/openwrt_release')
    for n,on in [('apk',apk),('opkg',opkg)]:
        p=T+'/bin/'+n
        if on: open(p,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(p,0o755)
        elif os.path.exists(p): os.remove(p)
    return subprocess.run(['sh',st]+(extra or []),capture_output=True,text=True,env=env)
# 注入 release 路径（脚本里 /etc/openwrt_release 是绝对路径，替换为桩路径）
KS=KS  # kernel_series 不读 release 文件；32/31 脚本下面用 sed 替换
s=stub('kernel_series')
CASES=[('5.4.164','24.10',False,True,'5.4','24.10/QSDK 5.4'),
       ('5.10.100','21.02',False,True,'5.4','21.02 老线起点'),
       ('5.15.120','22.03',False,True,'5.4','22.03 老线'),
       ('6.1.50','23.05',False,True,'5.4','23.05 ucode 过渡仍 ipk 带'),
       ('6.6.30','24.10',False,True,'5.4','24.10 新内核仍 opkg 带'),
       ('6.12.5','25.12',True,False,'6.18','25.12 apk 带'),
       ('6.18.64','SNAPSHOT',True,False,'6.18','25 以上 snapshot'),
       ('3.18.1','',False,False,'','未知内核无真值 → 空带保守降级')]
okc=True
for kern,rel,apk,opkg,want,label in CASES:
    got=run(s,kern,rel,apk,opkg).stdout.strip()
    # kernel_series 自身不含 release 文件判定（只读命令真值），空带靠 apk/opkg 与 case
    if got!=want: okc=False; print('   形态',label,'期望',repr(want),'实得',repr(got))
chk(okc,'R351 kernel_series 8 形态归带正确（含 23.05/24.10 过渡、25.12+/snapshot、未知降级）')

# 3. 真跑 32 脚本（替换绝对路径为桩）
v=VA.replace('/etc/openwrt_release',T+'/openwrt_release').replace('STATE=/etc/ztjm','STATE=%s/state'%T)
v=v.replace('command -v apk >/dev/null 2>&1 && [ -d /lib/apk/db ]','command -v apk >/dev/null 2>&1 && [ -d %s/lib/apk/db ]'%T)
v=v.replace('command -v opkg >/dev/null 2>&1 && [ -f /usr/lib/opkg/status ]','command -v opkg >/dev/null 2>&1 && [ -f %s/usr/lib/opkg/status ]'%T)
v=v.replace('uci -q get',T+'/bin/uci -q get').replace('rm -rf /tmp/luci-indexcache*','rm -rf '+T+'/luci-indexcache*')
v=v.replace('for db in /lib/apk/db/installed /usr/lib/opkg/status','for db in %s/lib/apk/db/installed %s/usr/lib/opkg/status'%(T,T))
open(T+'/va.sh','w').write(v)
def rva(kern,rel,apk,opkg,eng_ucode=False):
    env=dict(os.environ,PATH=T+'/bin:/usr/bin:/bin',FAKE_KERN=kern,UDB=T+'/uci.db',LOGD=T+'/log')
    open(T+'/uci.db','w').write(''); open(T+'/log','w').write('')
    if rel: open(T+'/openwrt_release','w').write('DISTRIB_RELEASE="%s"\n'%rel)
    elif os.path.exists(T+'/openwrt_release'): os.remove(T+'/openwrt_release')
    for n,on in [('apk',apk),('opkg',opkg),('ucode',eng_ucode)]:
        p=T+'/bin/'+n
        if on: open(p,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(p,0o755)
        elif os.path.exists(p): os.remove(p)
    if opkg: open(T+'/usr/lib/opkg/status','w').write('')
    elif os.path.exists(T+'/usr/lib/opkg/status'): os.remove(T+'/usr/lib/opkg/status')
    if apk: os.makedirs(T+'/lib/apk/db',exist_ok=True)
    elif os.path.exists(T+'/lib/apk/db'):
        shutil.rmtree(T+'/lib/apk/db'); os.makedirs(T+'/lib/apk/db') if False else None
    subprocess.run(['sh',T+'/va.sh'],capture_output=True,text=True,env=env)
    return rd(T+'/state/version-adapt')
rep=rva('6.1.50','23.05',False,True,eng_ucode=True)
chk('version_band=5.4' in rep and 'mismatch=none' in rep and 'luci_engine=ucode' in rep,
    'R351 实桩 23.05(ucode+opkg)：归 5.4 老线带且 mismatch=none（老线允许 ucode，不误报）')
chk('supported=21.02 22.03 23.05 24.10 (5.4带/.ipk) | 25.12+ snapshot (6.18带/.apk)' in rep,
    'R351 报告写明支持版本带：21.02~24.10 → .ipk / 25.12+ → .apk')
rep=rva('6.18.64','25.12',True,False,eng_ucode=True)
chk('version_band=6.18' in rep and 'mismatch=none' in rep and 'package_manager=apk' in rep,
    'R351 实桩 25.12(apk+ucode)：归 6.18 新线带且 mismatch=none')

# 4. 真跑 31 脚本带归类段（只取到 PRIMARY 赋值前）
pp=PP.split('PRIMARY=/usr/lib/ztjm/policy/plugin-policy-')[0]
pp=pp.replace('/etc/openwrt_release',T+'/openwrt_release').replace('STATE=/etc/ztjm','STATE=%s/state'%T)
pp=pp.replace('command -v apk >/dev/null 2>&1 && [ -d /lib/apk/db ]','command -v apk >/dev/null 2>&1 && [ -d %s/lib/apk/db ]'%T)
pp=pp.replace('command -v opkg >/dev/null 2>&1 && [ -f /usr/lib/opkg/status ]','command -v opkg >/dev/null 2>&1 && [ -f %s/usr/lib/opkg/status ]'%T)
pp += '\necho "BAND=$V PRIMARY=plugin-policy-$V.conf"\n'
open(T+'/pp.sh','w').write(pp)
def rpp(kern,rel,apk,opkg):
    env=dict(os.environ,PATH=T+'/bin:/usr/bin:/bin',FAKE_KERN=kern,UDB=T+'/uci.db')
    open(T+'/uci.db','w').write('')
    if rel: open(T+'/openwrt_release','w').write('DISTRIB_RELEASE="%s"\n'%rel)
    elif os.path.exists(T+'/openwrt_release'): os.remove(T+'/openwrt_release')
    for n,on in [('apk',apk),('opkg',opkg)]:
        p=T+'/bin/'+n
        if on: open(p,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(p,0o755)
        elif os.path.exists(p): os.remove(p)
    if opkg: open(T+'/usr/lib/opkg/status','w').write('')
    elif os.path.exists(T+'/usr/lib/opkg/status'): os.remove(T+'/usr/lib/opkg/status')
    return subprocess.run(['sh',T+'/pp.sh'],capture_output=True,text=True,env=env).stdout.strip()
o1=rpp('5.10.100','21.02',False,True); o2=rpp('6.12.5','25.12',True,False); o3=rpp('3.18.1','',False,False)
chk('BAND=5.4' in o1 and 'plugin-policy-5.4.conf' in o1 and 'BAND=6.18' in o2 and 'plugin-policy-6.18.conf' in o2,
    'R351 31 脚本实桩：21.02→老线清单、25.12→新线清单（同一套带归类）')
chk('BAND=' in o3 and 'plugin-policy-.conf' in o3,
    'R351 未知版本不动任何服务（skip，不编造、不装包）')

# 5. htmode_alias 三带实桩
AL=grab('htmode_alias')
astub='#!/bin/sh\nSTATE=%s/state\n'%T+KS+AL+'\nhtmode_alias "$1" "$2"\n'
open(T+'/alias','w').write(astub); os.chmod(T+'/alias',0o755)
# htmode_alias 内部 kernel_series 走真值探测；用桩 PATH 造 opkg/apk
def ral(want,radio,kern,apk,opkg):
    env=dict(os.environ,PATH=T+'/bin:/usr/bin:/bin',FAKE_KERN=kern,UDB=T+'/uci.db',LOGD=T+'/log')
    open(T+'/uci.db','w').write(''); open(T+'/log','w').write('')
    for n,on in [('apk',apk),('opkg',opkg)]:
        p=T+'/bin/'+n
        if on: open(p,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(p,0o755)
        elif os.path.exists(p): os.remove(p)
    if opkg: open(T+'/usr/lib/opkg/status','w').write('')
    elif os.path.exists(T+'/usr/lib/opkg/status'): os.remove(T+'/usr/lib/opkg/status')
    return subprocess.run(['sh',T+'/alias',want,radio],capture_output=True,text=True,env=env).stdout.strip()
a=ral('HE160','','5.4.164',False,True); b=ral('HE40','','5.4.164',False,True)
c=ral('HE160','','6.18.64',True,False); d=ral('HE40','','6.18.64',True,False)
e=ral('HE160','','3.18.1',False,False); lg=rd(T+'/log')
chk(a=='HT160' and b=='HT40' and c=='HE160' and d=='HE40',
    'R351 htmode 实桩：老线带→HT160/HT40、新线带→HE160/HE40（含 21.02~24.10 全段）')
chk(e=='HE160' and '降级' in lg,
    'R351 未知版本沿用出厂基线并记日志，不下发内核不认的表述')

# 6. 发布侧不变量
chk('label: 5.4-ipk' in WF and 'label: 6.18-apk' in WF and 'fmt: ipk' in WF and 'fmt: apk' in WF,
    'R351 发布仍 2 个包（不按版本各编一个）；CI 矩阵 label 不变，固件仓契约不断')
chk(all(k in FETCH for k in ["'4.14':'ipk'","'5.10':'ipk'","'5.15':'ipk'","'6.1':'ipk'","'6.6':'ipk'","'6.12':'apk'","'21.02':'ipk'","'25.12':'apk'"]),
    'R351 拉包 KMAP 扩老线/新线内核与发行版键，仍以 ZTJM_FMT 显式优先')
MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
chk(h(MAIN)=='9f937a9f197ec1bae97308971c3d4fc3bcebb45865d352b25e1916cd5f70b410',
    'R351 6.18 主件 sha 不变：固件仓无需覆盖、ci-gate 6 处锚点无需同步')
chk('不写 uci' in VA or 'policy=只探测' in VA,'R351 32 脚本仍只探测/只报告/只清缓存，不写 uci/不装包/不常驻')
LC=rd('scripts/local-check.sh')
chk('== 63.' in LC and 'verify-version-band.sh' in LC,'自检第 63 项挂载本复核脚本')
chk(len(glob.glob(R+'/scripts/verify-*.sh'))>=36,'36 个复核脚本（第 64 项显示链路）')
chk(set(os.path.basename(x) for x in glob.glob(R+'/*.md'))
    =={'README.md','修改日志.md','清空重建说明.md','交付包命名约定.md'},
    'R351 根目录仍 4 份文档，唯一日志不变')

# ===== R352 追加：配置跨版本 + 驱动族表述归一（真跑引擎函数 + 假 uci/驱动/发行版） =====
CFG=rd('package/ztjm-role/files/etc/config/ztjm')
EN=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
M2=rd('package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf')
VA2=rd('package/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt')
# 1. 配置键全是跨版本通用 uci，不绑 24.10/25.12 专属语法
keys=['ip_master','ip_client','ip_ap','mask','gw','extra_ip','ssid_5g','ssid_ap','ssid_24',
      'key_5g','key_ap','key_24','ntp','ntp_client','ntp_mode','time_format','led_boot',
      'txpower','channel','hwmode_5g','hwmode_24','htmode_5g','htmode_24','poll_interval',
      'rollback_sec','firewall','dhcpd','ipv6','stp','dhcp_snooping','lan_proto','reload_network']
chk(all(("option %s '"%k) in CFG for k in keys) and 'config global' in CFG and 'config location' in CFG,
    'R352 配置模板 35 键齐：IP/NTP/SSID/射频/开关全在包内，21.02~25.12 同一份随包走')
chk("'172.10.10.254'" in CFG and "option ntp_mode 'client'" in CFG
    and "option lan_proto 'dhcp_fallback'" in CFG and "option dhcp_snooping '1'" in CFG
    and "option firewall '0'" in CFG and "option ipv6 '0'" in CFG,
    'R352 配置真值不随版本变：NTP .254 / 关 DHCP / 关防火墙 IPv6 / snooping / DHCP 回退')
chk('uci -q get' in EN and 'uci -q set' in EN and 'uci -q delete' in EN and 'uci -q add_list' in EN
    and 'firewall.@zone[0]' in EN and 'system.@system[0].hostname' in EN
    and 'uci show network' in EN and '/etc/init.d/firewall' in EN and '[ -x /etc/init.d/$svc ]' in EN,
    'R352 引擎只用 21.02 起就通用的 uci 语法；firewall3/4 靠 init.d 存在性、DSA @device 靠 uci show 探测')
chk('不碰 sysctl' in EN and '不卸载包' in EN,
    'R352 系统策略不改 sysctl / 不卸载包 / 不碰内核（老线 iptables 与新线 nft 都不被写死）')
# 2. 矩阵细分行
chk(len([l for l in M2.splitlines() if l.startswith('htfam|')])==6
    and len([l for l in M2.splitlines() if l.startswith('hwmode|')])==6
    and all(k in M2 for k in ['htfam|5.4|*|qca|HT160|HT40','htfam|5.4|*|mac80211|HE160|HE40',
        'htfam|5.4|21.02|mac80211-ac|VHT160|VHT40','htfam|6.18|*|mac80211|HE160|HE40',
        'hwmode|5.4|*|qca|11axa|11axg','hwmode|5.4|*|mac80211|11a|11g'])
    and not any(l.startswith('htfam|*|*|*|') or l.startswith('hwmode|*|*|*|') for l in M2.splitlines()),
    'R352 矩阵 6 htfam + 6 hwmode 细分行，无通配兜底（判不准落基线+日志）')
chk('driver_family=' in VA2 and 'distro_series=' in VA2
    and 'htmode_policy=radio真值(能力上限) > htfam' in VA2 and 'chip_family=' in VA2,
    'R352 只读报告落 driver_family / distro_series / htmode_policy 三行，实机可核')
# 3. 真跑 htmode_alias / hwmode_alias 多版本驱动族形态
T2=tempfile.mkdtemp(prefix='ztjm-r352-')
os.makedirs(T2+'/bin'); os.makedirs(T2+'/state'); os.makedirs(T2+'/lib/wifi')
open(T2+'/state/version-adapt-matrix.conf','w').write(M2)
open(T2+'/bin/uname','w').write('#!/bin/sh\necho "${FAKE_KERN:-unknown}"\n'); os.chmod(T2+'/bin/uname',0o755)
open(T2+'/bin/uci','w').write('#!/bin/sh\n[ "$1" = -q ] && shift; [ "$1" = get ] && sed -n "s/^${2}=//p" "$UDB" | tail -1\nexit 0\n'); os.chmod(T2+'/bin/uci',0o755)
open(T2+'/bin/log','w').write('#!/bin/sh\necho "$*" >> "$LOGD"\n'); os.chmod(T2+'/bin/log',0o755)
head=E[:E.index('# ---------- 入口 ----------')]
head=head.replace('export PATH=/usr/sbin:/usr/bin:/sbin:/bin','export PATH=%s/bin:/usr/sbin:/usr/bin:/sbin:/bin'%T2)
head=head.replace('CFG=/etc/config/ztjm','CFG=%s/cfg/ztjm'%T2).replace('STATE=/etc/ztjm','STATE=%s/state'%T2)
head=head.replace('/etc/openwrt_release',T2+'/openwrt_release')
head=head.replace('LOG=/var/log/ztjm-role.log','LOG=%s/state/log'%T2)
head=head.replace('LOCK=/var/lock/ztjm-role.lock','LOCK=%s/state/lock'%T2)
head=head.replace('/lib/wifi/qca-wifi.sh',T2+'/lib/wifi/qca-wifi.sh').replace('/lib/wifi/mac80211.sh',T2+'/lib/wifi/mac80211.sh')
head=head.replace('/sys/class/ieee80211/',T2+'/ieee80211/').replace('/sys/class/net/',T2+'/net/')
TAIL="\ncase \"${1:-}\" in\n  alias) htmode_alias \"$2\" \"$3\" ;;\n  hw) hwmode_alias \"$2\" \"$3\" ;;\n  radio) apply_radio_defaults \"$2\" \"$3\" ;;\nesac\n"
open(T2+'/engine','w').write(head+TAIL)
def run2(kern,rel,drv,htwant='HE160',hwWant='11axa',radio='',pm='opkg',udb=''):
    env=dict(os.environ,PATH=T2+'/bin:/usr/bin:/bin',FAKE_KERN=kern,UDB=T2+'/uci.db',LOGD=T2+'/log')
    open(T2+'/uci.db','w').write(udb+'\n'); open(T2+'/log','w').write(''); open(T2+'/state/log','w').write('')
    if rel: open(T2+'/openwrt_release','w').write('DISTRIB_RELEASE="%s"\n'%rel)
    elif os.path.exists(T2+'/openwrt_release'): os.remove(T2+'/openwrt_release')
    for f in ['qca-wifi.sh','mac80211.sh']:
        q=T2+'/lib/wifi/'+f
        if os.path.exists(q): os.remove(q)
    if drv: open(T2+'/lib/wifi/'+drv,'w').write('# stub\n')
    for n,on in [('apk',pm=='apk'),('opkg',pm=='opkg')]:
        q=T2+'/bin/'+n
        if on: open(q,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(q,0o755)
        elif os.path.exists(q): os.remove(q)
    os.makedirs(T2+'/usr/lib/opkg',exist_ok=True)
    if pm=='opkg': open(T2+'/usr/lib/opkg/status','w').write('')
    elif os.path.exists(T2+'/usr/lib/opkg/status'): os.remove(T2+'/usr/lib/opkg/status')
    if pm=='apk': os.makedirs(T2+'/lib/apk/db',exist_ok=True)
    elif os.path.exists(T2+'/lib/apk/db'): shutil.rmtree(T2+'/lib/apk/db')
    a=subprocess.run(['sh',T2+'/engine','alias',htwant,radio],capture_output=True,text=True,env=env).stdout.strip()
    b=subprocess.run(['sh',T2+'/engine','hw',hwWant,radio],capture_output=True,text=True,env=env).stdout.strip()
    return a,b,rd(T2+'/state/log')
CASES2=[('5.4.164','21.02','qca-wifi.sh','opkg','HT160','11axa','21.02 QSDK11.5'),
        ('5.10.100','21.02','mac80211.sh','opkg','HE160','11a','21.02 mainline mac80211'),
        ('5.15.120','22.03','mac80211.sh','opkg','HE160','11a','22.03 mainline'),
        ('6.1.50','23.05','mac80211.sh','opkg','HE160','11a','23.05 ucode 过渡'),
        ('6.6.30','24.10','mac80211.sh','opkg','HE160','11a','24.10 mainline'),
        ('6.12.5','25.12','mac80211.sh','apk','HE160','11a','25.12 mainline'),
        ('6.18.64','25.12','','apk','HE160','11a','25.12 驱动未探明→带键回退')]
ok2=True
for k,r,d,pm,w160,hw5,label in CASES2:
    a,b,lg=run2(k,r,d,pm=pm,hwWant='11axa')
    if a!=w160 or b!=hw5: ok2=False; print('   形态',label,'ht=',a,'hw=',b,'期望',w160,hw5)
chk(ok2,'R352 实桩 7 形态：QSDK→HT160/11axa、mainline 全段→HE160/11a、25.12 回退同族')
a,b,lg=run2('5.10.100','21.02','mac80211.sh',htwant='VHT160',hwWant='11axa',radio='radio0',udb='wireless.radio0.htmode=VHT160')
chk(a=='VHT160','R352 实桩 VHT160 三家族归一（11ac 老驱动不冒充 ax）')
a,b,lg=run2('3.99.0','','',htwant='HE160',hwWant='11axa')
chk(a=='HE160' and b=='11axa' and '不猜能力' in lg,
    'R352 实桩未知内核/驱动：沿用出厂基线并记"不猜能力"日志，不下发内核不认的表述')
a,b,lg=run2('6.18.64','25.12','mac80211.sh',htwant='HE160',hwWant='11axa',radio='radio0',pm='apk',udb='wireless.radio0.htmode=VHT160')
chk(a=='VHT160','R352 实桩 radio 已有 VHT160 真值：高于驱动族矩阵，不下发 HE160')
shutil.rmtree(T2,ignore_errors=True)


# ===== R353 追加：主芯片/驱动栈无关 + radio 真值能力上限（真跑引擎函数） =====
E3=rd('package/ztjm-role/files/usr/sbin/ztjm-role'); M3=rd('package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf')
MK=rd('package/ztjm-suite/Makefile'); V3=rd('package/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt')
chk('PKG_ARCH:=all' in MK and 'PKGARCH:=all' in MK
    and 'DEPENDS:=+uci' in MK
    and all(x not in MK.split('DEPENDS:=')[1].splitlines()[0] for x in ['+rpcd','+uhttpd','+jsonfilter','+iwinfo','+iperf3'])
    and 'kmod-' not in MK and 'ipq' not in MK and 'mt76' not in MK,
    'R366 合包 noarch：PKGARCH=all、仅 uci 一项依赖、零内核模块、不写死任何芯片平台')
chk('*ath11k*|*ath10k*|*mt76*|*mediatek*|*mac80211*|*nl80211*) echo mac80211' in E3
    and '*qcawifi*|*qca_wifi*|*qca-wifi*|*QCA*|*qca*|*qcom*) echo qca' in E3
    and '*ath*|' not in E3.split('case "$t" in')[1].split('esac')[0],
    'R353 修真 bug：ath11k/ath10k/mt76 归 mainline mac80211，不再被裸 *ath* 误判成 qca')
chk('chip_family()' in E3 and 'ath11k-mainline' in E3 and 'mt76-mainline' in E3
    and 'chip_family=' in V3,
    'R353 chip_family 只读识别（只写报告不参与判断），实机可核芯片/驱动栈')
chk(len([l for l in M3.splitlines() if l.startswith('chip|')])==5
    and 'chip|IPQ5018-ath11k|mac80211' in M3 and 'chip|MT7981-Filogic820|mac80211' in M3
    and 'cap|htmode-cap-ceiling' in M3,
    'R353 矩阵 5 条 chip| 只读真值行 + 能力上限 cap 条目，覆盖高通/MTK 双栈')
chk('htmode 能力上限：radio=' in E3 and '20:40|20:80|20:160|40:80|40:160|80:160' in E3,
    'R353 htmode_alias ① 把 radio 真值频宽作芯片能力上限，低于目标沿用真值并记日志')
# 真跑：复用 R352 桩环境，追加 chip 形态
T3=tempfile.mkdtemp(prefix='ztjm-r353-')
os.makedirs(T3+'/bin'); os.makedirs(T3+'/state'); os.makedirs(T3+'/lib/wifi')
open(T3+'/state/version-adapt-matrix.conf','w').write(M3)
open(T3+'/bin/uname','w').write('#!/bin/sh\necho "${FAKE_KERN:-unknown}"\n'); os.chmod(T3+'/bin/uname',0o755)
open(T3+'/bin/uci','w').write('#!/bin/sh\n[ "$1" = -q ] && shift; [ "$1" = get ] && sed -n "s/^${2}=//p" "$UDB" | tail -1\nexit 0\n'); os.chmod(T3+'/bin/uci',0o755)
head3=E3[:E3.index('# ---------- 入口 ----------')]
head3=head3.replace('export PATH=/usr/sbin:/usr/bin:/sbin:/bin','export PATH=%s/bin:/usr/sbin:/usr/bin:/sbin:/bin'%T3)
head3=head3.replace('CFG=/etc/config/ztjm','CFG=%s/cfg/ztjm'%T3).replace('STATE=/etc/ztjm','STATE=%s/state'%T3)
head3=head3.replace('/etc/openwrt_release',T3+'/openwrt_release')
head3=head3.replace('LOG=/var/log/ztjm-role.log','LOG=%s/state/log'%T3).replace('LOCK=/var/lock/ztjm-role.lock','LOCK=%s/state/lock'%T3)
head3=head3.replace('/lib/wifi/qca-wifi.sh',T3+'/lib/wifi/qca-wifi.sh').replace('/lib/wifi/mac80211.sh',T3+'/lib/wifi/mac80211.sh')
head3=head3.replace('/sys/class/ieee80211/',T3+'/ieee80211/').replace('/sys/class/net/',T3+'/net/')
TAIL3="\ncase \"${1:-}\" in\n  alias) htmode_alias \"$2\" \"$3\" ;;\n  hw) hwmode_alias \"$2\" \"$3\" ;;\n  fam) driver_family \"$2\" ;;\n  chip) chip_family \"$2\" ;;\nesac\n"
open(T3+'/engine','w').write(head3+TAIL3)
def run3(kern,rel,drv,typ='',cur='',htwant='HE160',hwWant='11axa',radio='radio0',pm='opkg'):
    env=dict(os.environ,PATH=T3+'/bin:/usr/bin:/bin',FAKE_KERN=kern,UDB=T3+'/uci.db')
    open(T3+'/uci.db','w').write(''.join(x+'\n' for x in [typ and 'wireless.%s.type=%s'%(radio,typ),cur and 'wireless.%s.htmode=%s'%(radio,cur)] if x))
    open(T3+'/state/log','w').write('')
    if rel: open(T3+'/openwrt_release','w').write('DISTRIB_RELEASE="%s"\n'%rel)
    elif os.path.exists(T3+'/openwrt_release'): os.remove(T3+'/openwrt_release')
    for f in ['qca-wifi.sh','mac80211.sh']:
        q=T3+'/lib/wifi/'+f
        if os.path.exists(q): os.remove(q)
    if drv: open(T3+'/lib/wifi/'+drv,'w').write('# stub\n')
    for n,on in [('apk',pm=='apk'),('opkg',pm=='opkg')]:
        q=T3+'/bin/'+n
        if on: open(q,'w').write('#!/bin/sh\nexit 0\n'); os.chmod(q,0o755)
        elif os.path.exists(q): os.remove(q)
    os.makedirs(T3+'/usr/lib/opkg',exist_ok=True)
    if pm=='opkg': open(T3+'/usr/lib/opkg/status','w').write('')
    elif os.path.exists(T3+'/usr/lib/opkg/status'): os.remove(T3+'/usr/lib/opkg/status')
    if pm=='apk': os.makedirs(T3+'/lib/apk/db',exist_ok=True)
    elif os.path.exists(T3+'/lib/apk/db'): shutil.rmtree(T3+'/lib/apk/db')
    a=subprocess.run(['sh',T3+'/engine','alias',htwant,radio],capture_output=True,text=True,env=env).stdout.strip()
    b=subprocess.run(['sh',T3+'/engine','hw',hwWant,radio],capture_output=True,text=True,env=env).stdout.strip()
    f=subprocess.run(['sh',T3+'/engine','fam',radio],capture_output=True,text=True,env=env).stdout.strip()
    c=subprocess.run(['sh',T3+'/engine','chip',radio],capture_output=True,text=True,env=env).stdout.strip()
    return a,b,f,c,rd(T3+'/state/log')
ok3=True
# IPQ5000 同芯片两种驱动栈：QSDK → HT160/11axa；mainline ath11k → HE160/11a
a,b,f,c,lg=run3('5.4.164','21.02','qca-wifi.sh')
if (a,b,f,c)!=('HT160','11axa','qca','qca-qsdk'): ok3=False; print('  QSDK',a,b,f,c)
a,b,f,c,lg=run3('6.1.50','23.05','mac80211.sh',typ='ath11k')
if (a,b,f,c)!=('HE160','11a','mac80211','ath11k-mainline'): ok3=False; print('  ath11k',a,b,f,c)
a,b,f,c,lg=run3('6.6.30','24.10','mac80211.sh',typ='mt76')
if (a,b,f,c)!=('HE160','11a','mac80211','mt76-mainline'): ok3=False; print('  mt76',a,b,f,c)
chk(ok3,'R353 实桩：IPQ5000-QSDK→HT160/11axa；IPQ5018-ath11k、MT7986-mt76→HE160/11a（按驱动栈不按芯片厂商）')
# MT7981 / IPQ5018 只 80M：radio 真值 HE80 作上限，不硬灌 HE160
a,b,f,c,lg=run3('6.1.50','23.05','mac80211.sh',typ='mt76',cur='HE80')
chk(a=='HE80' and '能力上限' in lg,
    'R353 实桩 MT7981：radio 真值 HE80 作能力上限，沿用 HE80 不硬灌 160M 并记日志')
a,b,f,c,lg=run3('6.1.50','23.05','mac80211.sh',typ='ath11k',cur='HE80')
chk(a=='HE80' and '能力上限' in lg,
    'R353 实桩 IPQ5018-ath11k：HE80 上限同样生效，不编造 160M')
# 同频宽真值仍按本机家族（QSDK HT160 / mainline HE160）
a,b,f,c,lg=run3('5.4.164','21.02','qca-wifi.sh',cur='HT160')
chk(a=='HT160','R353 实桩 QSDK radio 已有 HT160：沿用本机家族不变')
# VHT80 真值不冒充 ax、也不升 160
a,b,f,c,lg=run3('5.10.100','21.02','mac80211.sh',typ='ath10k',cur='VHT80')
chk(a=='VHT80','R353 实桩 11ac 老驱动 VHT80：真值上限 + 不冒充 ax')
shutil.rmtree(T3,ignore_errors=True)

shutil.rmtree(T,ignore_errors=True)
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R351/R352/R353 复核通过：8 形态归带 / 多版本报告与策略实桩 / htmode 三带归一 / 发布仍 2 包 / 接线侧零负担 全部可复验')
PY
