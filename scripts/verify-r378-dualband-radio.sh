#!/bin/sh
# R378 · AP 双频全开 / WDS 只开 5G / LED 归固件仓 护栏（含三函数端到端实桩）
set -u
cd "$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)" || exit 1
fail=0
chk(){ if [ "$1" = 0 ]; then echo "OK  $2"; else echo "FAIL $2"; fail=1; fi; }
E=package/ztjm-role/files/usr/sbin/ztjm-role
G=scripts/gen-release-notes.sh
RM=README.md
LG=修改日志.md
grep -q 'radio_enable_of()' "$E" && grep -q 'radio_disable_of()' "$E"; chk $? "引擎新增物理 radio 使能/关闭两函数"
grep -q '"wireless.$1.device"' "$E" && grep -q '"wireless.$r.disabled=0"' "$E" && grep -q '"wireless.$r.disabled=1"' "$E"; chk $? "按 wifi-iface.device 真值动态取名，下发 disabled=0/1"
! grep -q 'uci -q set wireless.radio0.disabled=1' "$E" && ! grep -q 'uci -q delete wireless.radio0.disabled' "$E"; chk $? "旧硬编码 radio0.disabled 两处已清除（不再写死 radio 顺序）"
grep -q 'R378 AP 双频全开' "$E" && grep -q 'R378 WDS 仅 5G' "$E"; chk $? "两条可验收日志（AP 双频 / WDS 仅 5G）"
[ "$(grep -c '_r5=$(radio_enable_of "$w5")' "$E")" = 3 ]; chk $? "三个无线函数都显式开 5G 物理 radio"
[ "$(grep -c '_r24=$(radio_disable_of "$w24")' "$E")" = 2 ]; chk $? "WDS 主/客两函数都关 2.4G 物理 radio"
grep -q '_r24=$(radio_enable_of "$w24")' "$E"; chk $? "AP 函数 2.4G 也开物理 radio"
grep -q 'LED 灯颜色归固件仓（R378 用户拍板）' "$G" && grep -q '不写 `/sys/class/leds' "$G"; chk $? "发版说明明确 LED 归固件仓、主题包不写 brightness/trigger"
grep -q '无线模式口径（R378 确认）' "$G" && grep -q 'AP = 2.4G + 5G 双频全开' "$G" && grep -q '只开 5G' "$G"; chk $? "发版说明写明 AP 双频全开 / WDS 只开 5G"
grep -q 'LED 灯颜色（R378 用户拍板）' "$RM" && grep -q '无线双频口径（R378）' "$RM"; chk $? "README 同款口径"
grep -q "uci show wireless | grep -E" "$G" && grep -q 'disabled|device|htmode' "$G"; chk $? "验收串补 wireless disabled 真值判定"
grep -q "R378 AP 双频全开|R378 WDS 仅 5G" "$G"; chk $? "验收串补两条 R378 日志 grep"
! grep -rq '/sys/class/leds/.*brightness' package/*/files/usr/ package/*/files/etc/ 2>/dev/null; chk $? "主题包零 LED brightness 写者（不新增点灯）"
grep -q '## R378 ·' "$LG" && grep -q '| R378 | 现行 |' "$LG" && grep -q '## R381 · 唯一日志（现行）' "$LG"; chk $? "唯一日志 R378 段保留 / 现行节按轮次推进到 R381（要点/变更历史/现行节）"
grep -q 'verify-r378-dualband-radio.sh' scripts/local-check.sh; chk $? "第 86 项护栏已挂 local-check"
S=$(sha256sum < firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh | cut -d' ' -f1)
[ "$S" = 9f937a9f197ec1bae97308971c3d4fc3bcebb45865d352b25e1916cd5f70b410 ]; chk $? "6.18 接线主件 sha 不变（固件仓 6 处锚点不动）"
# ---- 实桩：真跑三个无线函数（radio 顺序两种形态）----
python3 - <<'PY'
import os,sys,tempfile,subprocess,shutil
R=os.getcwd()
S=open(R+'/package/ztjm-role/files/usr/sbin/ztjm-role',encoding='utf-8').read()
def func(name):
    a=S.index(name+'() {'); b=S.index('\n}',a)+2
    return S[a:b]
T=tempfile.mkdtemp(prefix='ztjm-r378-'); ok=True
def chk(c,m):
    global ok
    print(('OK  ' if c else 'FAIL ')+m)
    if not c: ok=False
try:
    B=T+'/bin'; os.makedirs(B); DB=T+'/uci.conf'; LOG=T+'/log'
    open(B+'/uci','w').write('''#!/bin/sh
echo "$*" >> "$DB.calls"
q=0; [ "$1" = "-q" ] && { q=1; shift; }
a="$1"; k="${2:-}"
case "$a" in
 get) grep "^$k=" "$DB" 2>/dev/null | head -1 | cut -d= -f2- ;;
 set) k=${k%%=*}; grep -v "^$k=" "$DB" > "$DB.n" 2>/dev/null; mv "$DB.n" "$DB"; echo "$k=${2#*=}" >> "$DB" ;;
 delete|del) grep -v "^$k=" "$DB" > "$DB.n" 2>/dev/null; mv "$DB.n" "$DB" ;;
 commit) : ;;
esac
exit 0
'''); os.chmod(B+'/uci',0o755)
    BODY=''.join(func(n)+'\n' for n in ('radio_enable_of','radio_disable_of','wireless_master','wireless_client','wireless_ap'))
    PRE='''#!/bin/sh
D_SSID_5G=WDS_AP
D_SSID_AP=AP
D_SSID_24=AP
log() { echo "$*" >> "$LOG"; }
gv() { echo "$2"; }
apply_radio_defaults() { :; }
detect_wifi() { echo "$W5"; }
detect_wifi24() { echo "$W24"; }
''' + BODY + '''
case "$1" in
 ap) wireless_ap ;;
 master) wireless_master ;;
 client) wireless_client ;;
esac
exit 0
'''
    sp=T+'/run.sh'; open(sp,'w').write(PRE); os.chmod(sp,0o755)
    env=dict(os.environ,PATH=B+':'+os.environ['PATH'],DB=DB,LOG=LOG)
    def run(role,r5,r24,w5='default_radio1',w24='default_radio0'):
        # r5/r24 为物理 radio 名；开局上游默认全部 disabled=1（正是实机 5G 关闭形态）
        open(DB,'w').write('wireless.%s.device=%s\nwireless.%s.device=%s\nwireless.%s.disabled=1\nwireless.%s.disabled=1\n'%(w5,r5,w24,r24,r5,r24))
        open(LOG,'w').write('')
        e=dict(env,W5=w5,W24=w24)
        r=subprocess.run(['sh',sp,role],capture_output=True,text=True,env=e)
        d=dict((k.strip(),v.strip()) for k,v in (l.split('=',1) for l in open(DB) if '=' in l))
        return r,d,open(LOG).read()
    for order in [('radio1','radio0'),('radio0','radio1')]:
        r5,r24=order
        tag='顺序 %s=5G / %s=2.4G'%(r5,r24)
        r,d,l=run('ap',r5,r24)
        chk(r.returncode==0 and d.get('wireless.%s.disabled'%r5)=='0' and d.get('wireless.%s.disabled'%r24)=='0',
            '实桩 AP '+tag+'：双频物理 radio 均 disabled=0（双频全开）')
        chk('R378 AP 双频全开' in l and r5 in l and r24 in l,'实桩 AP '+tag+'：日志写明两 radio 真值')
        r,d,l=run('master',r5,r24)
        chk(d.get('wireless.%s.disabled'%r5)=='0' and d.get('wireless.%s.disabled'%r24)=='1' and 'R378 WDS 仅 5G' in l,
            '实桩 WDS 主 '+tag+'：只 5G 开、2.4G 关')
        r,d,l=run('client',r5,r24)
        chk(d.get('wireless.%s.disabled'%r5)=='0' and d.get('wireless.%s.disabled'%r24)=='1' and 'R378 WDS 仅 5G' in l,
            '实桩 WDS 客 '+tag+'：只 5G 开、2.4G 关')
finally: shutil.rmtree(T,ignore_errors=True)
if not ok: sys.exit(1)
print('R378 实桩全过')
PY
[ $? -eq 0 ] || fail=1
[ "$fail" = 0 ] && echo "R378 护栏全过" || echo "R378 护栏有 FAIL"
exit "$fail"
