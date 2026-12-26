#!/bin/sh
# R376 · 5.4 仓 R256 建议 A/B/C/E 护栏（含端到端实桩）
set -u
cd "$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)" || exit 1
fail=0
chk(){ if [ "$1" = 0 ]; then echo "OK  $2"; else echo "FAIL $2"; fail=1; fi; }
E=package/ztjm-role/files/usr/sbin/ztjm-role
H=package/ztjm-suite/files/etc/hotplug.d/iface/99-ztjm-lan-fallback
T30=package/ztjm-role/files/etc/uci-defaults/30_ztjm-role
G=scripts/gen-release-notes.sh
LG=修改日志.md
# A
grep -q 'R376 LAN 落地自愈' "$E" && grep -q 'sync_lan_runtime' "$E"; chk $? "A 落地日志 runtime=空 时复用 sync_lan_runtime 自愈一次（不新增写者）"
grep -q 'if \[ -z "\$_r" \] && \[ "$(uci -q get network.lan.proto 2>/dev/null)" = "static" \]' "$E"; chk $? "A 仅 proto=static 且运行态无 inet 才动作（不抢 DHCP）"
# B
sed -n '/^\trefresh)/,/^\t\*)/p' "$E" | grep -q 'lan_landing_log'; chk $? "B refresh) 分支补落地自检，覆盖 init.d sleep20 与 hotplug 全部调用点"
! grep -q 'sleep 20.*lan_landing_log' package/ztjm-role/files/etc/init.d/ztjm-role; chk $? "B 未新起进程 / 未改 init.d 短时后台口径"
# C
grep -q 'R376 / 5.4 仓 R256 建议 C' "$H" && grep -q 'printf .runtime=%s' "$H" && grep -q '\[ -s /etc/ztjm/boot-trigger \]' "$H"; chk $? "C hotplug 标记改记运行态结果、空 runtime 再 boot（幂等）"
grep -q 'printf .runtime=%s' "$T30"; chk $? "C 30 脚本同口径写真值标记，不再'跑过就算成功'"
# E
grep -q 'R376 入口就绪自检：cgi_prefix 补 /cgi-bin' "$E" && grep -q '与 34 同口径、仅补缺' "$E"; chk $? "E entry_ready_check 与 34 同口径仅补缺 cgi_prefix（不抢唯一写者）"
# D/F
grep -q '5G 出厂口径' "$G" && grep -q 'R353「radio 真值 = 能力上限」' "$G"; chk $? "D 发版说明写明 R384 首刷默认 AP 下发双频 / HE80 有依据降级 / 不硬灌 160M"
grep -q "R373 LAN 基线落地|R376 LAN 落地自愈" "$G" && grep -q '本机不发 DHCP：客户端须手动设' "$G"; chk $? "F 验收串含落地日志 grep + 手动设同段说明（设计行为与落地失败分开）"
# 不变量
grep -q 'themes/ztjm/header.htm' package/ztjm-suite/Makefile; chk $? "R374 LuCI 主题模板未在 R376 回退（与 5.4 R253 互补）"
! grep -q 'uci set luci.main.mediaurlbase' package/luci-theme-ap-wds-ztjm/files/etc/uci-defaults/30_luci-theme-ap-wds-ztjm; chk $? "R190/R292 单写者契约不破"
grep -q '## R376 ·' "$LG" && grep -q '| R376 | 现行 |' "$LG" && grep -q '## R387 · 唯一日志（现行）' "$LG"; chk $? "唯一日志 R376 段保留 / 现行节按轮次推进到 R387"
grep -q 'verify-r376-lan-landing-selfheal.sh' scripts/local-check.sh; chk $? "第 84 项护栏已挂 local-check"
# ---- 实桩：真跑 lan_landing_log 自愈 ----
python3 - <<'PY'
import os,sys,tempfile,subprocess,shutil
R=os.getcwd()
def func(name):
    s=open(R+'/package/ztjm-role/files/usr/sbin/ztjm-role',encoding='utf-8').read()
    a=s.index(name+'() {'); b=s.index('\n}',a)+2
    return s[a:b]
T=tempfile.mkdtemp(prefix='ztjm-r376-'); ok=True
def chk(c,m):
    global ok
    print(('OK  ' if c else 'FAIL ')+m)
    if not c: ok=False
try:
    B=T+'/bin'; os.makedirs(B); CFG=T+'/uci.conf'; IPF=T+'/ipstate'; IFL=T+'/ifup.log'; LOG=T+'/log'
    open(B+'/uci','w').write('''#!/bin/sh
q=0; [ "$1" = "-q" ] && { q=1; shift; }
a="$1"; k="${2:-}"
case "$a" in
 get) grep "^$k=" "$CFG" 2>/dev/null | head -1 | cut -d= -f2- ;;
 set) k=${k%%=*}; echo "$k=${2#*=}" >> "$CFG" ;;
 commit) : ;;
esac
exit 0
''')
    open(B+'/ip','w').write('''#!/bin/sh
[ -s "$IPF" ] && echo "    inet $(cat "$IPF")/22 brd 172.10.11.255 scope global br-lan"
exit 0
''')
    open(B+'/ifup','w').write('#!/bin/sh\necho "ifup $*" >> "$IFL"\necho "172.10.10.241" > "$IPF"\nexit 0\n')
    for f in ('uci','ip','ifup'): os.chmod(B+'/'+f,0o755)
    body=func('lan_landing_log')+'\n'+func('sync_lan_runtime')+'\n'
    body=body.replace('/sbin/ifup',B+'/ifup')
    pre='''#!/bin/sh
IPKG_INSTROOT=
log() { echo "$*" >> "$LOG"; }
'''+body+'lan_landing_log\nexit 0\n'
    sp=T+'/run.sh'; open(sp,'w').write(pre); os.chmod(sp,0o755)
    env=dict(os.environ,PATH=B+':'+os.environ['PATH'],CFG=CFG,IPF=IPF,IFL=IFL,LOG=LOG)
    def run(ipstate=''):
        open(CFG,'w').write('network.lan.proto=static\nnetwork.lan.ipaddr=172.10.10.241\nnetwork.lan.netmask=255.255.252.0\n')
        for f in (IFL,LOG): open(f,'w').write('')
        open(IPF,'w').write(ipstate)
        r=subprocess.run(['sh',sp],capture_output=True,text=True,env=env)
        return r,open(LOG).read(),open(IFL).read()
    r,l,f=run()
    chk(r.returncode==0 and 'R373 LAN 基线落地: uci=static/172.10.10.241/255.255.252.0 runtime=空' in l,
        '实桩 ① runtime=空 仍先落一条可验收日志（R373 不丢）')
    chk('R376 LAN 落地自愈' in l and 'runtime=172.10.10.241/22' in l and 'ifup lan' in f and f.count('ifup lan')==1,
        '实桩 ① 复用 sync_lan_runtime 仅 ifup lan 一次，复记已落地真值（无竞态/无双写）')
    r,l,f=run('172.10.10.241')
    chk('R376 LAN 落地自愈' not in l and f.strip()=='',
        '实桩 ② runtime 已有 .241/22 → 零动作（幂等，不误伤已落地态）')
    open(CFG,'w').write('network.lan.proto=dhcp\n')
    open(IPF,'w').write(''); open(IFL,'w').write(''); open(LOG,'w').write('')
    r=subprocess.run(['sh',sp],capture_output=True,text=True,env=env)
    chk('R376 LAN 落地自愈' not in open(LOG).read() and open(IFL).read().strip()=='',
        '实桩 ③ proto=dhcp → 不自愈（不抢上游 DHCP 口径）')
finally: shutil.rmtree(T,ignore_errors=True)
if not ok: sys.exit(1)
print('R376 实桩全过')
PY
[ $? -eq 0 ] || fail=1
[ "$fail" = 0 ] && echo "R376 护栏全过" || echo "R376 护栏有 FAIL"
exit "$fail"
