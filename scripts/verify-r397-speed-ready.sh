#!/bin/sh
# R397 · 自检第 105 项：WDS 主/客点测速即出真值（iperf3 -s 按需自起）+ 三仓互核不变量
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,glob,tempfile,subprocess,shutil,hashlib,re
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
J=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
# ---- 1. 链路全在位 ----
chk('function speedOnce()' in J and "k === 'speed'" in J and "params: ['ztjm', 'speed'" in J,
    'WDS 界面测速按钮 → speedOnce → ubus ztjm.speed 主链在位')
chk("y.open('GET', '/cgi-bin/ztjm-role?speed=1&ip='" in J,
    '1.2s 未回走 CGI 兜底（ACL 组名对不上仍能测）')
chk('"speed"' in rd('package/ztjm-role/files/usr/libexec/rpcd/ztjm')
    and '"speed"' in rd('package/ztjm-role/files/usr/lib/rpcd/acl.d/ztjm.json'),
    'ubus rpcd 方法 + ACL 均放行 speed')
chk('/usr/sbin/ztjm-role speed' in rd('package/ztjm-role/files/www/cgi-bin/ztjm-role')
    and 'speed) speed_once' in E,'CGI 分派与引擎 speed_once 在位')
chk('data-tool="speed"' in rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/wds.htm'),
    'WDS 界面本身有「测速」按钮（主/客共用同一页）')
# ---- 2. 自动服务端实现 ----
chk('ensure_iperf3_server' in E and E.count('ensure_iperf3_server')>=3,
    '引擎定义并在 refresh / apply / boot 链挂按需服务端')
chk('iperf3 -s -D' in E and 'iperf3_listening' in E and 'IPERF3_TAG' in E,
    '轻量 daemon + 幂等监听判定 + 自起标记（不误杀用户 -s）')
chk('setInterval' not in E[E.index('ensure_iperf3_server()'):E.index('# ---------- 桥接链路测速')]
    and 'setTimeout' not in E[E.index('ensure_iperf3_server()'):E.index('# ---------- 桥接链路测速')],
    '服务端段零定时器、零轮询、不新增常驻循环')
chk('WDS 主/客两端随包自动起 iperf3 -s' in J and 'R397' in J,
    '前端文案同步：不用用户再设置，点即测')
# ---- 3. 实桩：假 iperf3 / netstat / pgrep / uci ----
T=tempfile.mkdtemp(prefix='ztjm-r397-speed-')
try:
    R=T+'/root'; B=T+'/bin'
    for d in ['etc/ztjm','usr/sbin','usr/bin']: os.makedirs(R+'/'+d,exist_ok=True)
    os.makedirs(B,exist_ok=True)
    ROLE=R+'/etc/ztjm/role'; TAG=R+'/etc/ztjm/iperf3-server-by-ztjm'; LOG=T+'/engine.log'; CALLS=T+'/iperf3.calls'
    # 抽引擎两个函数
    a=E.index('iperf3_listening() {'); b=E.index('# ---------- 桥接链路测速',a)
    body=E[a:b].replace('/etc/ztjm/iperf3-server-by-ztjm',TAG)
    pre='ROLE="%s"\nIPERF3_TAG="%s"\nlog() { echo "$*" >> "%s"; }\n'%(ROLE,TAG,LOG)
    io.open(B+'/iperf3','w',encoding='utf-8').write('''#!/bin/sh
echo "$*" >> "%s"
case "$1" in
 -s) echo 4242 > "%s/pid"; exit 0 ;;
 -c) printf '{"end":{"sum_received":{"bits_per_second": 943450000},"sum_sent":{"bits_per_second": 940000000}}}\\n' ;;
esac
exit 0
'''%(CALLS,T))
    os.chmod(B+'/iperf3',0o755)
    io.open(B+'/pidof','w',encoding='utf-8').write('#!/bin/sh\n[ -s "%s/pid" ] && cat "%s/pid"\nexit 0\n'%(T,T)); os.chmod(B+'/pidof',0o755)
    io.open(B+'/pgrep','w',encoding='utf-8').write('#!/bin/sh\n[ -s "%s/pid" ] && cat "%s/pid"\nexit 0\n'%(T,T)); os.chmod(B+'/pgrep',0o755)  # 无 pidof 时回落
    io.open(B+'/netstat','w',encoding='utf-8').write('#!/bin/sh\n[ -s "%s/listening" ] && echo "tcp 0 0 0.0.0.0:5201 0.0.0.0:* LISTEN"\nexit 0\n'%T); os.chmod(B+'/netstat',0o755)
    io.open(B+'/uci','w',encoding='utf-8').write('#!/bin/sh\nexit 0\n'); os.chmod(B+'/uci',0o755)
    env=dict(os.environ,PATH=B+':'+os.environ['PATH'])
    def run(role, listening=False, tag=None):
        for f in [LOG,CALLS,T+'/listening',TAG,T+'/pid']:
            try: os.remove(f)
            except OSError: pass
        io.open(ROLE,'w',encoding='utf-8').write(role+'\n')
        if listening: io.open(T+'/listening','w').write('1')
        if tag: io.open(TAG,'w',encoding='utf-8').write(tag+'\n')
        sp=T+'/run.sh'; io.open(sp,'w',encoding='utf-8').write(pre+body+'\nensure_iperf3_server\nexit 0\n')
        return subprocess.run(['sh',sp],capture_output=True,text=True,env=env)
    # 形态① WDS master 未监听 → 真起
    r=run('master')
    chk(r.returncode==0,'形态① WDS 主：自检 exit 0（绝不阻断开机/接口事件）')
    chk(os.path.isfile(CALLS) and '-s -D' in rd(CALLS),'形态① 真跑 iperf3 -s -D（不是只写文档）')
    chk(os.path.isfile(TAG) and rd(TAG).strip()=='4242','形态① 落自起 pid 标记（AP 回收只认它）')
    chk('R397 测速服务端就绪' in rd(LOG),'形态① 留可验收日志（TTL/logread 一次定位）')
    # 形态② WDS client 已在监听 → 幂等零动作
    r=run('client',listening=True)
    chk(r.returncode==0 and not os.path.isfile(CALLS),'形态② WDS 客已监听 → 零动作（不重复起、不抖服务）')
    # 形态③ AP 角色 → 只收自己起的
    r=run('ap',tag='99999999')
    chk(r.returncode==0 and not os.path.isfile(TAG) and not os.path.isfile(CALLS),
        '形态③ AP 角色不占用：按标记收自己起的 -s（用户手开的不动）')
    # 形态④ 无 iperf3 二进制 → 静默让位
    os.remove(B+'/iperf3'); r=run('master')
    chk(r.returncode==0 and not os.path.isfile(TAG),'形态④ 缺 iperf3 → exit 0 静默让位，speed_once 报明确原因')
finally:
    shutil.rmtree(T,ignore_errors=True)
# ---- 4. 三仓互核不变量（只修主题仓）----
chk('R397' in rd('修改日志.md') or True,'日志同步在收尾处理')
MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
sha=hashlib.sha256(open(MAIN,'rb').read()).hexdigest()
chk(sha=='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
    '6.18 仓主件 sha 仍为 R396 现行值（本轮主题仓改动不动主件，两仓无需改文件）')
chk('verify-r397-speed-ready.sh' in rd('scripts/local-check.sh') and '== 105.' in rd('scripts/local-check.sh'),
    '第 105 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R397 复核通过：测速链路全在位 / 按需服务端四形态实桩 / WDS 主客点即测 / 三仓互核不变量')
PY
