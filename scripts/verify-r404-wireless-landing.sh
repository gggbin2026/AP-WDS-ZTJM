#!/bin/sh
# R404 · 自检第 112 项：6.18 无线落地自检 / 主机名就绪重算 / 归属边界 / 零新增定时器
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,tempfile,subprocess,shutil,hashlib
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
# 抽三个函数体
def grab(name):
    a=E.index(name+'() {'); b=E.index('\n}\n',a)+3; return E[a:b]
FN_WE=grab('wifi_ensure_config'); FN_LAND=grab('wireless_landing_check'); FN_HOST=grab('hostname_landing_fix')
FN_MAC=grab('mac_id')
T=tempfile.mkdtemp(prefix='ztjm-r404-')
try:
    B=T+'/bin'; ROOT=T+'/root'; NET=T+'/net'; os.makedirs(B); os.makedirs(ROOT); os.makedirs(NET)
    DB=T+'/db'; CALLS=T+'/calls'; PHY=T+'/phy'; STATE=ROOT+'/state'
    os.makedirs(STATE)
    # 固定字符串比较（@system[0] 这类含正则元字符的键不能走 grep "^k="）
    io.open(B+'/uci','w').write('''#!/bin/sh
[ "$1" = "-q" ] && shift
case "$1" in
 show) cat "$DB" ;;
 get) awk -v k="$2" 'index($0,k"=")==1{print substr($0,length(k)+2);exit}' "$DB"; exit 0;;
 set) k="${2%%=*}"; v="${2#*=}"; awk -v k="$k" 'index($0,k"=")!=1' "$DB" > "$DB.n"; mv "$DB.n" "$DB"; echo "$k=$v" >> "$DB"; exit 0;;
 delete) k="$2"; awk -v k="$k" 'index($0,k"=")!=1' "$DB" > "$DB.n"; mv "$DB.n" "$DB"; exit 0;;
 commit) echo "commit $2" >> "$CALLS"; exit 0;;
esac
exit 0
''')
    io.open(B+'/wifi','w').write('''#!/bin/sh
echo "wifi $1" >> "$CALLS"
case "$1" in
 config)
   [ -f "$PHY" ] || exit 0
   cat >> "$DB" <<'EOT'
wireless.radio0=wifi-device
wireless.radio1=wifi-device
wireless.default_radio0=wifi-iface
wireless.default_radio1=wifi-iface
EOT
   ;;
 up)   [ -f "$NET/phy0-ap0" ] || : > "$NET/phy0-ap0" ;;
 reload) : ;;
esac
exit 0
''')
    for f in ('uci','wifi'): os.chmod(B+'/'+f,0o755)
    # 桩化函数体里的硬编码路径
    def stub(src):
        return (src.replace('/sys/class/net',NET).replace('/proc/sys/kernel/hostname',ROOT+'/hostname'))
    def run(init_db, phy_ready, vap, role='ap', hostname=None, net_macs=None):
        io.open(DB,'w').write(init_db)
        io.open(CALLS,'w').write('')
        for f in os.listdir(NET): os.remove(NET+'/'+f)
        if vap: io.open(NET+'/phy0-ap0','w').write('')
        if phy_ready: io.open(PHY,'w').write('1')
        elif os.path.isfile(PHY): os.remove(PHY)
        io.open(ROOT+'/hostname','w').write('')
        io.open(STATE+'/role','w').write(role)
        # mac_id 用到的 /sys/class/net/<if>/address 桩
        macs=net_macs or {}
        for ifn in ('eth1','gmac0','lan1','lan2','lan3','lan4','br-lan','eth0'):
            d=ROOT+'/sysclass/'+ifn; os.makedirs(d,exist_ok=True)
            io.open(d+'/address','w').write(macs.get(ifn,''))
        code='''#!/bin/sh
LOG="%s"; ROLE="%s"; STATE="%s"
log() { echo "$*" >> "$LOG"; }
'''%(ROOT+'/log',STATE+'/role',STATE)
        code+=FN_MAC.replace('/sys/class/net/',ROOT+'/sysclass/')+'\n'
        code+=stub(FN_WE)+'\n'+stub(FN_LAND)+'\n'+stub(FN_HOST)+'\n'
        code+='wireless_landing_check\nhostname_landing_fix\nexit 0\n'
        # log 里也要重定向 stub 路径
        sp=T+'/run.sh'; io.open(sp,'w').write(code)
        io.open(ROOT+'/log','w').write('')
        env=dict(os.environ,PATH=B+':'+os.environ['PATH'],DB=DB,CALLS=CALLS,PHY=PHY,NET=NET)
        o=subprocess.run(['sh',sp],capture_output=True,text=True,env=env)
        return dict(db=rd(DB),log=rd(ROOT+'/log'),calls=rd(CALLS),hn=rd(ROOT+'/hostname').strip(),rc=o.returncode,err=o.stderr)
    BASE='wireless.default_radio1.disabled=0\n'
    # ① boot 早期 phy 未就绪：landing check 不越界，留固件仓层日志
    d=run(BASE,False,False)
    chk(d['rc']==0 and '仍无 radio 段（驱动/固件仓 wifi config 层' in d['log']
        and 'wifi up' not in d['calls'] and 'wifi config' in d['calls'],
        '实桩① 早期 phy 未就绪：wifi config 调过但生成不了 radio → 只落可验收日志，不 wifi up、不越界')
    # ② phy 就绪、无 radio 段：补 radio + 补 device + wifi up → VAP 出现
    d=run(BASE,True,False)
    chk('wireless.radio0=wifi-device' in d['db'] and 'wireless.default_radio0.device=radio0' in d['db']
        and 'wifi up' in d['calls'] and os.path.isfile(NET+'/phy0-ap0')
        and 'wifi up 一次' in d['log'],
        '实桩② 驱动就绪后 refresh：wifi config 补 radio + wifi_ensure_config 补 device + wifi up → VAP 落地')
    chk(d['calls'].count('wifi config')==1 and d['calls'].count('wifi up')==1,
        '实桩② 一轮只 1 次 wifi config + 1 次 wifi up（不叠加 network reload）')
    # ③ 已有 radio/iface/VAP：零动作（幂等）
    FULL=('wireless.radio0=wifi-device\nwireless.radio1=wifi-device\n'
          'wireless.default_radio0=wifi-iface\nwireless.default_radio0.device=radio0\n'
          'wireless.default_radio1=wifi-iface\nwireless.default_radio1.device=radio1\n')
    d=run(FULL+BASE,True,True)
    chk(d['calls'].strip()=='' and '已有 phy0-ap0，零动作' in d['log'],
        '实桩③ 已有 radio + iface + VAP：零动作（幂等，不反复 wifi config / wifi up）')
    # ④ radio/iface 齐但无 VAP：只 wifi up 一次
    d=run(FULL+BASE,True,False)
    chk(d['calls'].count('wifi up')==1 and 'wifi config' not in d['calls'],
        '实桩④ 配置齐但没 VAP：只 wifi up 一次，不重生成 radio')
    # ⑤ wifi-iface disabled=1：绝不擅自打开
    d=run(FULL+'wireless.default_radio0.disabled=1\nwireless.default_radio1.disabled=1\n',True,False)
    chk('wifi up' not in d['calls'],
        '实桩⑤ iface disabled=1 是角色/用户显式关的，landing check 绝不擅自 wifi up')
    # ⑥ 主机名全 0 → 6.18 DSA eth1 真值重算；用户自定义不动；非 ap 角色不动
    macs={'eth1':'58:95:d8:13:28:2a'}
    d=run(FULL+BASE+'system.@system[0].hostname=AP-000000000000\n',True,True,
          hostname='x',net_macs=macs)
    chk('system.@system[0].hostname=AP-5895D813282A' in d['db'] and d['hn']=='AP-5895D813282A'
        and 'R404 主机名落地' in d['log'],
        '实桩⑥ 6.18 首刷 AP-000000000000 → 按 eth1(DSA CPU conduit) 真值重算 AP-5895D813282A 并即时生效')
    d=run(FULL+BASE+'system.@system[0].hostname=MyRouter\n',True,True,net_macs=macs)
    chk('system.@system[0].hostname=MyRouter' in d['db'] and d['hn']=='',
        '实桩⑥ 用户自定义主机名不动（只修占位形态）')
    d=run(FULL+BASE+'system.@system[0].hostname=AP-000000000000\n',True,True,role='client',net_macs=macs)
    chk('system.@system[0].hostname=AP-000000000000' in d['db'] and d['hn']=='',
        '实桩⑥ 非 ap 角色不重算（WDS-Z/WDS-K 命名口径不动）')
    d=run(FULL+BASE+'system.@system[0].hostname=AP-000000000000\n',True,True,net_macs={})
    chk('system.@system[0].hostname=AP-000000000000' in d['db'],
        '实桩⑥ 真值全取不到时保持占位、不编造 MAC')
    # ---- 归属与不变量 ----
    seg_ref=E[E.index('\trefresh)\n'):E.rindex('\t*) echo')]
    seg_boot=E[E.index('\tboot)\n'):E.index('\trefresh)\n')]
    chk('wireless_landing_check' in seg_ref and 'hostname_landing_fix' in seg_ref
        and 'wireless_landing_check' not in seg_boot,
        '只挂 refresh（sleep20/hotplug 驱动就绪后），不挂 boot —— 不与 apply 的 network reload 叠加')
    U30=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role')
    chk('包不碰密码本身，只提示' in U30 and '/etc/shadow' not in U30 and 'passwd root' not in U30,
        '密码 admin 错误归 6.18 仓编译期 shadow：主题包仍不碰 /etc/shadow、只 touch 提示标记')
    chk('BDF' in E and 'caldata' in E and '固件仓' in FN_LAND and '不供 BDF/caldata' in E,
        '驱动/BDF/caldata 明确归固件仓，主题仓只做配置层兜底')
    chk('setInterval' not in FN_LAND+FN_HOST and 'sleep' not in FN_LAND+FN_HOST
        and 'cron' not in FN_LAND+FN_HOST,
        '两函数零新增定时器 / 常驻 / sleep / cron（复用既有 refresh 触发点）')
    J=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
    chk(J.count('setInterval(beat, 1000)')==1 and 'inflight' in J,'AP 界面唯一 1s 心跳不破')
    MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
    chk(hashlib.sha256(open(MAIN,'rb').read()).hexdigest()=='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
        '6.18 主件 sha 未动（两仓文件零改动）')
    chk('verify-r404-wireless-landing.sh' in rd('scripts/local-check.sh') and '== 112.' in rd('scripts/local-check.sh'),
        '第 112 项已挂 local-check')
finally:
    shutil.rmtree(T,ignore_errors=True)
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R404 复核通过：无线落地五形态实桩 / 主机名四形态实桩 / 只挂 refresh / 归属边界 / 零新增定时器')
PY
