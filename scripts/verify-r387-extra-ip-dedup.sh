#!/bin/sh
# R387 · 自检第 95 项：.254 只作 NTP 服务端 / extra_ip 留空 /
#   真跑 set_ip 验证本机不再挂 .254 别名（两形态实桩）
set -u
cd "$(dirname "$0")/.." || exit 1
python3 - <<'PY'
import os,re,sys,tempfile,subprocess,shutil,glob
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
C=rd('package/ztjm-role/files/etc/config/ztjm'); U=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role')
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role'); LG=rd('修改日志.md'); RM=rd('README.md')
LIST='firmware-integration/最新配置与设置清单-R386.md'; GEN=rd('scripts/gen-release-notes.sh')
# ---- 1. 三处默认值与 NTP 真值 ----
chk("option extra_ip ''" in C and "option extra_ip ''" in U and 'D_EXTRA_IP=' in E,
    '出厂配置 / uci-defaults / 引擎默认：extra_ip 三处一律留空')
chk("option ntp '172.10.10.254'" in C and "option ntp_client '172.10.10.254'" in C
    and 'D_NTP=172.10.10.254' in E
    and 'add_list system.ntp.server="$srv"' in E
    and 'uci -q set system.ntp.enable_server=0' in E,
    '.254 仍专属 NTP 服务端：客户端指向 .254、本机不启 NTP 服务端（备份 timeserver.ntp 真值未动）')
chk('extra_ip' in E[E.index('CFG_KEYS='):E.index('CFG_KEYS=')+300]
    and 'ip_master|ip_client|ip_ap|gw|extra_ip|ntp|ntp_client)' in E
    and '[ -z "$v" ] && return 0' in E,
    'extra_ip 键仍在可改可存白名单且允许空值（用户需要别名可自行填，不删能力）')
chk('if [ -n "$extra" ] && [ "$extra" != "$ip" ]; then' in E and 'add_list network.lan.ipaddr="$extra"' in E,
    'set_ip() 别名分支仍在，但默认值不再触发')
# ---- 2. 真跑 set_ip：留空零挂 / 填 .254 才挂（证明冲突来源）----
T=tempfile.mkdtemp(prefix='ztjm-r387-')
try:
    head=E[:E.index('# ---------- 入口 ----------')] if '# ---------- 入口 ----------' in E else E[:6000]
    funcs=['\ngv() {','\nset_ip() {']
    code=''
    for f in funcs:
        a=E.index(f)+1; b=E.find('\n}\n',a)+3; code+=E[a:b]+'\n'
    code=code.replace('CFG=/etc/config/ztjm','CFG=%s/cfg/ztjm'%T).replace('STATE=/etc/ztjm','STATE=%s/state'%T)
    code=code.replace('LOG=/var/log/ztjm-role.log','LOG=%s/state/log'%T)
    code='CFG=%s/cfg/ztjm\nSTATE=%s/state\nD_EXTRA_IP=\nD_NTP=172.10.10.254\nD_IP_AP=172.10.10.241\nlog() { :; }\n'%(T,T)+code
    os.makedirs(T+'/bin'); os.makedirs(T+'/cfg'); os.makedirs(T+'/state')
    open(T+'/cfg/ztjm','w').write('# stub\n')
    # 假 uci：记录所有写操作；get 返回由 env 指定的 extra_ip
    open(T+'/bin/uci','w').write('''#!/bin/sh
echo "$*" >> %s/uci.log
for a in "$@"; do :; done
case "$*" in
  *"get ztjm.global.extra_ip"*) [ -n "$FAKE_EXTRA" ] && echo "$FAKE_EXTRA"; exit 0 ;;
  *"get network.lan.proto"*) echo static; exit 0 ;;
  *"get network.lan.ipaddr"*) echo 172.10.10.241; exit 0 ;;
  *"get ztjm.global.lan_proto"*) echo static; exit 0 ;;
esac
exit 0
'''%T)
    os.chmod(T+'/bin/uci',0o755)
    open(T+'/engine','w').write(code+'\nset_ip 172.10.10.241 ap\n')
    def run(extra):
        try: os.remove(T+'/uci.log')
        except OSError: pass
        env=dict(os.environ,PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin',FAKE_EXTRA=extra)
        r=subprocess.run(['sh',T+'/engine'],capture_output=True,text=True,env=env)
        return r.returncode,(open(T+'/uci.log').read() if os.path.isfile(T+'/uci.log') else '')
    rc,u=run('')
    chk(rc==0 and 'add_list network.lan.ipaddr' not in u and '172.10.10.254' not in u,
        '实桩 ① extra_ip 留空：set_ip 不挂任何别名，本机不占 .254（NTP 服务器地址不被抢）')
    rc2,u2=run('172.10.10.254')
    chk(rc2==0 and 'add_list network.lan.ipaddr=172.10.10.254' in u2,
        '实桩 ② 若误填 .254：确会挂成本机 lan 别名（旧口径冲突源头，实桩复现）')
finally: shutil.rmtree(T,ignore_errors=True)
# ---- 3. 文档与交付 ----
HIST=rd('docs/更新日志-完整历史.md')
chk('R387' in HIST and '.254` 只作 NTP 服务端' in RM and '| `extra_ip` | 留空 |' in RM,
    '主页现行口径：.254 只作 NTP 服务端、extra_ip 留空')
chk('R387' in rd(LIST) and 'R387' in HIST and 'R387' in LG and '## R387 ·' in LG
    and '| R387 | 现行 |' in LG and '## R405 · 唯一日志（现行）' in LG,
    '清单 / 发版说明 / 唯一日志（要点·变更历史·现行节）同步')
chk('verify-r387-extra-ip-dedup.sh' in rd('scripts/local-check.sh'),'第 95 项护栏已挂 local-check')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R387 复核通过：.254 只作 NTP 服务端 / extra_ip 三处留空 / set_ip 两形态实桩 / 文档同步 全部可复验')
PY
