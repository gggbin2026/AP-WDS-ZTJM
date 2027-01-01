#!/bin/sh
# R394 · 自检第 102 项：6.18 ucode 不强套皮 / 无线 wifi config 兜底 / 固件仓归属不变量
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,glob,tempfile,subprocess,shutil,re
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
S34=rd('package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard')
# ---- 1. 6.18 ucode 不强套皮 ----
chk('[ -f /usr/lib/lua/luci/dispatcher.lua ]' in S34 and '[ -f /usr/lib/lua/luci/dispatcher.lua ]' in E,
    '34 与引擎 mediaurlbase 归一均按 Lua dispatcher 真值判定（6.18 ucode 零归一）')
chk('themes/<basename>/header.ut' in S34 or 'header.ut' in S34,
    '34 注释写明 6.18 ucode 主题契约是 header.ut（不强套皮的依据可追溯）')
chk('R394' in E and 'R394' in S34,'两处均带 R394 口径标记')
# ---- 2. 无线配置兜底实桩 ----
body=E[E.index('wifi_ensure_config() {'):]
body=body[:body.index('\n}\n')+3]
T=tempfile.mkdtemp(prefix='ztjm-r394-wifi-')
R=T+'/root'; B=T+'/bin'
os.makedirs(R+'/etc/config'); os.makedirs(B)
io.open(R+'/etc/config/wireless','w').write('')
# 假 uci：读 key=value 行式配置；set 追加
DB=T+'/db'; io.open(DB,'w').write('')
io.open(B+'/uci','w').write('''#!/bin/sh
[ "$1" = "-q" ] && shift
case "$1" in
 show) cat "%s" ;;
 get) grep "^${2}=" "%s" 2>/dev/null | head -1 | cut -d= -f2- ; exit 0;;
 set) k="${2%%=*}"; v="${2#*=}"; grep -v "^$k=" "%s" > "%s.n" 2>/dev/null; mv "%s.n" "%s"; echo "$k=$v" >> "%s"; exit 0;;
 commit) exit 0;;
esac
exit 0
'''%(DB,DB,DB,DB,DB,DB,DB))
os.chmod(B+'/uci',0o755)
WIFI=T+'/wifi.log'
io.open(B+'/wifi','w').write('''#!/bin/sh
echo "wifi-config" >> "%s"
cat >> "%s" <<'EOT'
wireless.radio0=wifi-device
wireless.radio1=wifi-device
wireless.default_radio0=wifi-iface
wireless.default_radio1=wifi-iface
EOT
exit 0
'''%(WIFI,DB)); os.chmod(B+'/wifi',0o755)
code=body.replace('/etc/config/wireless',R+'/etc/config/wireless')
code='STATE="%s"\nlog() { echo "$*" >> "%s"; }\n'%(R,R+'/log')+code+'\nwifi_ensure_config\nexit 0\n'
sp=T+'/run.sh'; io.open(sp,'w').write(code)
env=dict(os.environ,PATH=B+':'+os.environ['PATH'],DB=DB,WIFI=WIFI)
subprocess.run(['sh',sp],capture_output=True,text=True,env=env)
db=rd(DB); lg=rd(R+'/log') if os.path.isfile(R+'/log') else ''
chk(os.path.isfile(WIFI) and 'wifi-config' in rd(WIFI),'实桩① 无 radio 段 → 真跑 wifi config（系统自带，不编驱动）')
chk('wireless.radio0=wifi-device' in db and 'wireless.radio1=wifi-device' in db,
    '实桩① wifi config 生成 radio 段真值')
chk('R394 无线配置兜底：wifi config 生成 radio 段' in lg,'实桩① 留可验收日志')
chk('wireless.default_radio0.device=radio0' in db and 'wireless.default_radio1.device=radio0' in db,
    '实桩② wifi-iface 缺 device → 按首个 radio 真值补齐（不再是无 device 残段）')
# 幂等：已有 radio 段不再跑 wifi config
io.open(WIFI,'w').write('')
subprocess.run(['sh',sp],capture_output=True,text=True,env=env)
chk(rd(WIFI).strip()=='','实桩③ 二次执行零动作（幂等，不反复 wifi config）')
shutil.rmtree(T,ignore_errors=True)
for fn in ('wireless_master()','wireless_client()','wireless_ap()'):
    seg=E[E.index(fn+' {\n'):E.index(fn+' {\n')+200]
    chk('wifi_ensure_config' in seg,'%s 开头调用兜底（三模式共用）'%fn)
# ---- 3. 固件仓归属不变量（主题仓不该碰的都没碰）----
U30=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role')
chk('包不碰密码本身，只提示' in U30 and '/etc/shadow' not in U30 and 'passwd root' not in U30,
    '出厂默认密码 admin 归 6.18 仓 shadow 编译期（主题包只 touch 提示标记）')
MK=rd('package/ztjm-suite/Makefile')
chk('DEPENDS:=+uci' in MK and 'filetransfer' not in MK.lower(),
    '合包唯一硬依赖 uci、不装机文件传输插件（归 6.18 仓编译期选包）')
chk('wifi config' in E and 'BDF' in E and 'caldata' in E,
    '无线兜底注明不编驱动、不供 BDF/caldata（驱动侧归固件仓）')
J=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
chk(J.count('setInterval(beat, 1000)')==1 and 'inflight' in J and 'document.hidden' in J,
    'AP 界面唯一 1s 心跳 + inflight 闸 + 隐藏页停表口径不变（不新增定时器）')
chk('verify-r394-618-runtime.sh' in rd('scripts/local-check.sh') and '== 102.' in rd('scripts/local-check.sh'),
    '第 102 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R394 复核通过：6.18 ucode 零归一 / wifi config 三形态实桩 / 三模式共用 / 固件仓归属不变量 / 心跳口径不变')
PY
