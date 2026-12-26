#!/bin/sh
# R380 · 5.4 根入口运行期自愈 护栏（真跑 entry_ready_check 三形态）
set -u
cd "$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)" || exit 1
fail=0
chk(){ if [ "$1" = 0 ]; then echo "OK  $2"; else echo "FAIL $2"; fail=1; fi; }
E=package/ztjm-role/files/usr/sbin/ztjm-role
C=package/ztjm-suite/files/www/cgi-bin/ztjm-entry
S34=package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard
G=scripts/gen-release-notes.sh
RM=README.md
LG=修改日志.md
# 静态：refresh 分支补自检、boot 分支原有自检仍在、函数定义未动
python3 - <<'PY' || exit 1
import sys
E=open('package/ztjm-role/files/usr/sbin/ztjm-role',encoding='utf-8').read()
a=E.index('\trefresh)'); b=E.index('\n\t*)',a); seg=E[a:b]
ok=True
def chk(c,m):
    global ok
    print(('OK  ' if c else 'FAIL ')+m)
    if not c: ok=False
chk('entry_ready_check' in seg,'静态：ztjm-role refresh) 分支调用 entry_ready_check（运行期自愈）')
chk('lan_landing_log' in seg and 'refresh "$r"' in seg,'静态：refresh 分支原有 refresh+lan_landing_log 链未破')
c=E.index('\tboot)'); d=E.index('\n\trefresh)',c); boot=E[c:d]
chk('entry_ready_check' in boot and 'lan_baseline_selfcheck' in boot,'静态：boot) 分支原有自检仍在（双时序覆盖）')
chk(E.count('entry_ready_check()')==1 and E.count('\t\tentry_ready_check')>=1,'静态：函数唯一、调用点恰在 boot 与 refresh 两分支')
chk('R380 / 5.4 实机' in seg,'静态：refresh 分支注明 5.4 根入口被覆盖真因')
if not ok: sys.exit(1)
PY
[ $? -eq 0 ] || fail=1
grep -q 'R339 · 根入口唯一写者' "$S34" && grep -q 'uhttpd.main.index_page' "$S34"; chk $? "34 仍是 uci-defaults 层唯一写者（本轮不新增配置写者）"
grep -q 'ztjm-entry' "$C" && grep -q '\*sysauth=\*|\*sysauth_http=\*' "$C"; chk $? "入口 CGI 双名 cookie / 分流口径不变"
grep -q '5.4 刷完「IP 正确但只有普通 OpenWrt 界面」（R380）' "$G"; chk $? "发版说明写明 5.4 界面不出的判定、恢复命令与给固件仓建议"
grep -q '5.4 界面不出但 IP 正确（R380）' "$RM"; chk $? "README 同款口径"
grep -q 'uci get uhttpd.main.index_page' "$G" && grep -q 'R371 入口页自检|R369 入口就绪自检' "$G"; chk $? "发版说明含三层定死命令串"
S=$(sha256sum < firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh | cut -d' ' -f1)
[ "$S" = ffc29fea0209371a3d0ec39fcc7a7bb6a90d42c3cce0da389f20fa13a17473ea ]; chk $? "6.18 接线主件 sha 不变（固件仓 6 处锚点不动）"
grep -q '## R380 ·' "$LG" && grep -q '| R380 | 现行 |' "$LG" && grep -q '## R394 · 唯一日志（现行）' "$LG"; chk $? "唯一日志 R380 段保留 / 现行节按轮次推进到 R394（要点/变更历史/现行节）"
grep -q 'verify-r380-entry-runtime-guard.sh' scripts/local-check.sh; chk $? "第 88 项护栏已挂 local-check"
# ---- 实桩：真跑 entry_ready_check ----
python3 - <<'PY' || exit 1
import os,sys,tempfile,subprocess,shutil
R=os.getcwd()
S=open(R+'/package/ztjm-role/files/usr/sbin/ztjm-role',encoding='utf-8').read()
T=tempfile.mkdtemp(prefix='ztjm-r380-'); ok=True
def chk(c,m):
    global ok
    print(('OK  ' if c else 'FAIL ')+m)
    if not c: ok=False
try:
    B=T+'/bin'; os.makedirs(B); DB=T+'/uci.conf'; LOG=T+'/log'; WWW=T+'/www'; os.makedirs(WWW)
    TPL=T+'/tpl.html'; open(TPL,'w').write('<meta http-equiv="refresh" content="0;url=/cgi-bin/ztjm-entry">\n')
    a=S.index('entry_ready_check() {'); b=S.index('\n}',a)+2
    FN=S[a:b].replace('SRC=/usr/lib/ztjm/ztjm-entry-index.html','SRC=%s'%TPL)
    open(B+'/uci','w').write('''#!/bin/sh
echo "$*" >> "$DB.calls"
q=0; [ "$1" = "-q" ] && { q=1; shift; }
a="$1"; k="${2:-}"
case "$a" in
 get) grep "^$k=" "$DB" 2>/dev/null | head -1 | cut -d= -f2- ;;
 set) kk=${k%%=*}; grep -v "^$kk=" "$DB" > "$DB.n" 2>/dev/null; mv "$DB.n" "$DB"; echo "$kk=${k#*=}" >> "$DB" ;;
 commit) : ;;
esac
exit 0
'''); os.chmod(B+'/uci',0o755)
    # 抽出的函数内用 cp / grep / mkdir，用真实文件与真实命令；仅 log/uci/路径桩化
    PRE='''#!/bin/sh
log() { echo "$*" >> "$LOG"; }
SRC="%s"
''' % TPL + FN.replace('/www/index.html',WWW+'/index.html').replace('/www/ztjm.html',WWW+'/ztjm.html') + '''
entry_ready_check
exit 0
'''
    sp=T+'/run.sh'; open(sp,'w').write(PRE); os.chmod(sp,0o755)
    env=dict(os.environ,PATH=B+':'+os.environ['PATH'],DB=DB,LOG=LOG)
    def run(index_page,page,ztjm_page,prefix='cgi-bin'):
        open(DB,'w').write('uhttpd.main.index_page=%s\nuhttpd.main.cgi_prefix=%s\nluci.main.mediaurlbase=/luci-static/ztjm\n'%(index_page,prefix))
        open(DB+'.calls','w').write('')
        open(LOG,'w').write('')
        for p,v in ((WWW+'/index.html',page),(WWW+'/ztjm.html',ztjm_page)):
            if v is None: os.path.exists(p) and os.remove(p)
            else: open(p,'w').write(v)
        r=subprocess.run(['sh',sp],capture_output=True,text=True,env=env)
        d=dict((k.strip(),v.strip()) for k,v in (l.split('=',1) for l in open(DB) if '=' in l))
        return r,d,open(LOG).read(),open(DB+'.calls').read()
    GOOD='<meta http-equiv="refresh" content="0;url=/cgi-bin/ztjm-entry">\n'
    LUCIPAGE='<meta http-equiv="refresh" content="0;url=/cgi-bin/luci">\n'
    # 形态 1：开机后期被写成 luci-base 普通页 + index_page 被改 → 自愈
    r,d,l,c=run('cgi-bin/luci',LUCIPAGE,None)
    chk(r.returncode==0,'实桩 ① 运行期自检退出 0')
    chk(d.get('uhttpd.main.index_page')=='index.html','实桩 ① index_page 被开机脚本改 → 校正为 index.html')
    chk(open(WWW+'/index.html').read()==GOOD,'实桩 ① /www/index.html 被换成普通 LuCI 页 → 从模板覆盖回本仓入口页')
    chk(os.path.isfile(WWW+'/ztjm.html') and open(WWW+'/ztjm.html').read()==GOOD,'实桩 ① /www/ztjm.html 缺失 → 只补缺')
    chk('R371 入口页自检' in l and 'R369 入口就绪自检' in l,'实桩 ① 两条可验收日志齐（实机可 grep）')
    # 形态 2：已合规 → 零动作、不 reload、不写 uci
    r,d,l,c=run('index.html',GOOD,GOOD)
    chk('uci -q set' not in c and 'uci -q commit' not in c,'实桩 ② 已合规：零 uci 写（幂等，不反复写 flash）')
    chk(l.strip()=='','实桩 ② 已合规：零日志（不产生噪音）')
    chk(open(WWW+'/index.html').read()==GOOD,'实桩 ② 已合规：合规页一字不动（不覆盖用户/本仓页）')
    # 形态 3：仅 cgi_prefix 缺失 → 只补缺，不动合规页
    r,d,l,c=run('index.html',GOOD,GOOD,prefix='')
    chk(d.get('uhttpd.main.cgi_prefix')=='/cgi-bin' and 'R376 入口就绪自检' in l,'实桩 ③ cgi_prefix 缺 → 仅补缺（与 34 同口径）')
    chk(open(WWW+'/index.html').read()==GOOD,'实桩 ③ cgi_prefix 形态不动合规入口页')
finally: shutil.rmtree(T,ignore_errors=True)
if not ok: sys.exit(1)
print('R380 实桩全过')
PY
[ $? -eq 0 ] || fail=1
[ "$fail" = 0 ] && echo "R380 护栏全过" || echo "R380 护栏有 FAIL"
exit "$fail"
