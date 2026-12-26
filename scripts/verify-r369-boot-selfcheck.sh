#!/bin/sh
# ============================================================
# R369 · 自检第 77 项：引擎 boot 自带 LAN 基线自检 / 运行态同步 / 入口就绪兜底
#   ① 静态真值：两个自检函数 + boot 挂载 + apply_lan_pending 运行态同步 + 34 仍唯一 uci-defaults 写者
#   ② 实桩：造「uci-defaults 全缺 + S96 在跑 + 192.168.1.1/24 + index_page 非 index.html」形态，
#      真跑引擎里抽出的两个自检函数（假 uci / 假 ip / 假 ifup）→ .241/22 + index_page=index.html
#   ③ 三形态零改写：用户改过配置 / 上游 DHCP / 已是同段 .99
#   ④ 不变量：6.18 主件 sha 不变 / 34 项映射不变 / 唯一日志只改增 / 台账与自检挂载
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,hashlib,tempfile,subprocess,shutil,json
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd()
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
G34=rd('package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard')
LG=rd('修改日志.md'); LC=rd('scripts/local-check.sh')
LED=json.load(open('scripts/patch-ledger.json',encoding='utf-8'))
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')

def func(name):
    m=re.search(r'^'+re.escape(name)+r'\(\) \{\n(.*?)^\}',E,re.M|re.S)
    return m.group(0) if m else ''

# ---- 1. 静态真值 ----
chk('lan_baseline_selfcheck()' in E and 'entry_ready_check()' in E
    and 'lan_baseline_selfcheck' in E[E.index('\tboot)'):E.index('\trefresh)')]
    and 'entry_ready_check' in E[E.index('\tboot)'):E.index('\trefresh)')],
    '引擎：两个自检函数定义并挂到 boot 段（不依赖 uci-defaults）')
chk('R369 运行态同步：回落后 ifup lan 一次' in E
    and 'ip -4 addr show dev "$_dev"' in E
    and 'apply_lan_pending' in E[E.index('# ---------- R369：开机自检'):],
    'apply_lan_pending 运行态同步：回落后 uci 与 ip a 一致')
chk('[ "$(uci -q get uhttpd.main.index_page 2>/dev/null)" != "index.html" ]' in E
    and "uci -q set uhttpd.main.index_page='index.html'" in E
    and 'R371 入口页自检' in E,
    '入口就绪兜底：index_page 幂等校正 + R371 入口页内容只补缺自愈')
chk('TARGET=index.html' in G34 and 'uhttpd.main.index_page' in G34
    and '## R369' in LG and '== 77.' in LC and 'verify-r369-boot-selfcheck.sh' in LC,
    '34 仍是 uci-defaults 唯一写者 / 唯一日志只改增 R369 / 自检第 77 项挂载')
chk(h('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
    =='ffc29fea0209371a3d0ec39fcc7a7bb6a90d42c3cce0da389f20fa13a17473ea',
    '6.18 接线主件 sha 不变（固件仓 6 处锚点不动）')
chk('34 项映射齐' in I6 and 'etc/uci-defaults/34_ztjm-entry-guard' in I6,
    '接线主件 34 项映射不变（不新增解包项）')
NOW=os.path.basename(R).upper()
chk(any(x['round']==NOW and not x['uploaded'] for x in LED['rounds'])
    and all(x['uploaded'] or x['round']<NOW for x in LED['rounds'] if x['round']!=NOW)
    and len([x for x in LED['rounds'] if not x['uploaded']])<=2
    and LED['baseline_round']=='R357',
    '台账：当前轮 '+NOW+' 未提交、之前轮次全部已提交、基线保守保持 R357')
chk(bool(func('lan_baseline_selfcheck')) and bool(func('entry_ready_check')),
    '可复验：两个自检函数体可从引擎完整抽出')

# ---- 2. 实桩：uci-defaults 全缺 + index_page 非 index.html + 192.168.1.1/24 ----
T=tempfile.mkdtemp(prefix='ztjm-r369-')
try:
    STATE=T+'/state'; os.makedirs(STATE)
    ULOG=T+'/uci.log'; IFL=T+'/ifup.log'; ELOG=T+'/engine.log'; CFG=T+'/uci.conf'
    fake=T+'/uci'; open(fake,'w').write('''#!/bin/sh
echo "$*" >> "$ULOG"
q=0; [ "$1" = "-q" ] && { q=1; shift; }
a="$1"; k="${2:-}"
case "$a" in
  get) grep "^$k=" "$CFG" 2>/dev/null | head -1 | cut -d= -f2- ;;
  set) k=${k%%=*}; v=${2#*=}; grep -v "^$k=" "$CFG" > "$CFG.n" 2>/dev/null; mv "$CFG.n" "$CFG"; echo "$k=$v" >> "$CFG" ;;
  delete|del) grep -v "^$k=" "$CFG" > "$CFG.n" 2>/dev/null; mv "$CFG.n" "$CFG" ;;
  commit) : ;;
esac
exit 0
'''); os.chmod(fake,0o755)
    fakeip=T+'/ip'; open(fakeip,'w').write('''#!/bin/sh
a=$(grep "^network.lan.ipaddr=" "$CFG" 2>/dev/null | head -1 | cut -d= -f2-)
[ -n "$a" ] && echo "    inet $a/22 brd 172.10.11.255 scope global br-lan"
exit 0
'''); os.chmod(fakeip,0o755)
    fakeifup=T+'/ifup'; open(fakeifup,'w').write('#!/bin/sh\necho "ifup $*" >> "$IFL"\nexit 0\n'); os.chmod(fakeifup,0o755)
    # 桩前置：真函数体 + 最小依赖（假 uci/ip/ifup 已提供，其余按引擎既有口径模拟）
    PRE='''#!/bin/sh
STATE="%s"
USERCFG="$STATE/user-config"
ROLE="$STATE/role"
D_IP_AP=172.10.10.241
D_MASK=255.255.252.0
D_LAN_PROTO=static
log() { echo "$*" >> "$ELOG"; }
gv() { grep "^ztjm.$1=" "$CFG" 2>/dev/null | head -1 | cut -d= -f2- | grep . || echo "$2"; }
commit_all() { :; }
set_ip_static_baseline() {
  uci -q set network.lan.proto=static
  uci -q set network.lan.ipaddr="$(gv ip_ap "$D_IP_AP")"
  uci -q set network.lan.netmask="$(gv mask "$D_MASK")"
  uci -q commit network
  printf 'ip=%%s\\nmask=%%s\\n' "$(gv ip_ap "$D_IP_AP")" "$(gv mask "$D_MASK")" > "$STATE/lan-fallback"
  log "R370 桩 出厂直落静态 .241/22（不先切 dhcp）"
}
apply_lan_pending() {
  command -v ifup >/dev/null 2>&1 && ifup lan >/dev/null 2>&1
  log "R370 桩 运行态同步：ifup lan 一次"
}
'''%(STATE)
    PRE+=func('lan_baseline_selfcheck')+'\n'+func('entry_ready_check')+'\n'
    PRE+='lan_baseline_selfcheck\nentry_ready_check\nexit 0\n'
    bp=T+'/boot.sh'; open(bp,'w').write(PRE); os.chmod(bp,0o755)
    def run(cfg,usercfg=False):
        open(CFG,'w').write('\n'.join('%s=%s'%(k,v) for k,v in cfg.items())+'\n')
        open(ULOG,'w').write(''); open(IFL,'w').write(''); open(ELOG,'w').write('')
        for f in ['user-config','lan-pending','lan-fallback']:
            p=STATE+'/'+f
            if os.path.exists(p): os.remove(p)
        if usercfg: open(STATE+'/user-config','w').write('')
        open(STATE+'/role','w').write('ap\n')
        env=dict(os.environ,PATH=T+':'+os.environ['PATH'],ULOG=ULOG,IFL=IFL,ELOG=ELOG,CFG=CFG)
        r=subprocess.run(['sh',bp],capture_output=True,text=True,env=env)
        c=dict((k.strip(),v.strip()) for k,v in (l.split('=',1) for l in open(CFG) if '=' in l))
        return c,open(ULOG).read(),open(ELOG).read(),open(IFL).read(),r.returncode,r.stderr
    base={'luci.main.mediaurlbase':'/luci-static/ztjm','network.lan.proto':'static','network.lan.ipaddr':'192.168.1.1',
          'network.lan.netmask':'255.255.255.0','uhttpd.main.index_page':'portal.htm',
          'uhttpd.main.cgi_prefix':'/cgi-bin'}
    c,u,l,f,rc,err=run(dict(base))
    chk(rc==0 and c.get('network.lan.proto')=='static'
        and c.get('network.lan.ipaddr')=='172.10.10.241'
        and c.get('network.lan.netmask')=='255.255.252.0',
        '实桩 uci-defaults 全缺形态：boot 自检把 192.168.1.1/24 收敛为 .241/22')
    chk(c.get('uhttpd.main.index_page')=='index.html',
        '实桩 入口就绪：index_page 由 portal.htm 校正为 index.html')
    chk('R369 boot LAN 基线自检' in l and 'R369 入口就绪自检' in l,
        '实桩 两条自检日志落地（可追溯）')
    chk('set network.lan.proto=static' in u and 'set network.lan.proto=dhcp' not in u
        and 'ifup lan' in f,
        '实桩 走 R370 出厂直落 static → apply_lan_pending 运行态同步（不先切 dhcp、无并发）')
    c2,u2,l2,f2,rc2,err2=run(dict(base),usercfg=True)
    chk(c2.get('network.lan.ipaddr')=='192.168.1.1' and 'R369 boot LAN 基线自检' not in l2
        and c2.get('uhttpd.main.index_page')=='index.html',
        '实桩 用户改过配置（user-config）零改写 LAN；入口就绪仍补一次')
    c3,u3,l3,f3,rc3,err3=run({'luci.main.mediaurlbase':'/luci-static/ztjm','network.lan.proto':'dhcp','network.lan.ipaddr':'10.0.0.55','uhttpd.main.index_page':'index.html','uhttpd.main.cgi_prefix':'/cgi-bin'})
    chk(c3.get('network.lan.proto')=='dhcp' and 'R369 boot LAN 基线自检' not in l3
        and '-q set' not in u3 and 'commit' not in u3,
        '实桩 上游真 DHCP 且运行态有有效地址（proto=dhcp）零改写、index_page 已对则零动作')
    c5,u5,l5,f5,rc5,err5=run({'network.lan.proto':'static','network.lan.ipaddr':'172.10.10.241',
                              'uhttpd.main.index_page':'index.html'})
    chk(c5.get('uhttpd.main.cgi_prefix')=='/cgi-bin' and 'R376 入口就绪自检' in l5,
        '实桩 R376 cgi_prefix 缺失：引擎与 34 同口径仅补缺一次（不抢唯一写者）')
    c4=dict(base); c4['network.lan.ipaddr']='172.10.10.99'; c4['network.lan.netmask']='255.255.252.0'
    c4,u4,l4,f4,rc4,err4=run(c4)
    chk(c4.get('network.lan.ipaddr')=='172.10.10.99' and 'R369 boot LAN 基线自检' not in l4
        and c4.get('uhttpd.main.index_page')=='index.html',
        '实桩 已是同段 .99 零改写；仅入口就绪补一次（幂等不误伤）')
finally: shutil.rmtree(T,ignore_errors=True)

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R369 复核通过：uci-defaults 缺失形态落地 / index_page 幂等校正 / 运行态同步 / 三形态零改写 端到端实桩全部可复验')
PY
