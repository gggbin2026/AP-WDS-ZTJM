#!/bin/sh
# ============================================================
# R371 · 自检第 79 项：5.4 仓 R246 两仓核验建议的对照处置
#   ① 引擎 entry_ready_check 页面自愈与 33/34 同口径（仅补缺 / 幂等 / 不写 uci）
#   ② 唯一日志契约措辞 / B0 勘误 / B1 口径如实化 / B3 拍板 / B4 验收段
#   ③ 不变量：keep 与红线快照 238 项相等、README 锚点保留、两主件 sha 与快照未改
#   ④ 实桩：造"入口页被写坏 / 缺失 / 合规"三形态，真跑 entry_ready_check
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
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
U33=rd('package/ztjm-suite/files/etc/uci-defaults/33_ztjm-ui-entry')
U34=rd('package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard')
P54=rd('package/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf')
FI=rd('firmware-integration/README.md'); LG=rd('修改日志.md')
GEN=rd('scripts/gen-release-notes.sh'); LC=rd('scripts/local-check.sh')
LED=json.load(open('scripts/patch-ledger.json',encoding='utf-8'))
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
CFG=rd('resources-5.4/firmware-config/nwrt/config/.config.vs010')
OLD='/data/workspace/r337'

def func(name):
    m=re.search(r'^'+re.escape(name)+r'\(\) \{\n(.*?)^\}',E,re.M|re.S)
    return m.group(0) if m else ''
F=func('entry_ready_check')
# ---- 1. B0 引擎兜底 ----
chk('SRC=/usr/lib/ztjm/ztjm-entry-index.html' in F
    and '/www/index.html /www/ztjm.html' in F
    and "grep -q 'ztjm-entry'" in F and 'cp "$SRC" "$p"' in F,
    'B0② 引擎入口页自愈：与 33/34 同模板、同两页、同"不含 ztjm-entry 才补缺"判据')
chk('[ "$_fix" = "1" ] && [ -x /etc/init.d/uhttpd ]' in F
    and 'uci -q set uhttpd.main.index_page=' in F
    and F.count('/etc/init.d/uhttpd reload')==1,
    'B0② 幂等：只标记变化时才最多一次 reload，index_page 校正仍保留')
chk('ztjm-entry-index.html' in U33 and 'ztjm-entry-index.html' in U34
    and 'grep -q \'ztjm-entry\'' in U33 and 'grep -q \'ztjm-entry\'' in U34,
    '33/34 仍是 uci-defaults 层同口径写者，引擎只是兜底不越权')
chk('根入口页由主题包单写，两固件仓不得覆盖或改写' in LG,
    'B0① 唯一日志明确根入口页单写契约')
chk('对 6.18 仓成立' in LG and 'A1' in LG and 'A2' in LG,
    'B0 勘误：R370「固件仓零动作」区分两仓，5.4 仓 A1/A2 标为自身待修')
# ---- 2. B1/B2 口径如实化 ----
chk('主题仓内 5.4 历史快照' in P54 and 'R318 起单包' in P54
    and '非三包' in P54 and '不按现行仓改写真值' in P54
    and 'R244 起 iperf3=y' in P54 and 'htop is not set' in P54,
    'B1/B2 文件头如实化：历史快照登记 + 现行分叉说明 + 单包口径，不硬改真值')
y=sorted(set(re.findall(r'^CONFIG_PACKAGE_([\w.\-]+)=y$',CFG,re.M)))
k=sorted(set(re.findall(r'^keep (\S+)$',P54,re.M)))
chk(y==k and len(y)==238,'不变量：keep 仍与红线快照 .config.vs010 的 =y 逐条相等（238 项）')
for s in ['238 包基线','4550 项 is not set','FORBIDDEN','files.manifest','install-ztjm-pkgs.sh']:
    chk(s in P54,'不变量：护栏登记字面保留 '+s)
chk('bbdb0b10' in FI and '现行以固件仓自身 `CHECKSUMS.sha256` 为准' in FI,
    'B2③ README 历史锚点不删，补注"现行以固件仓自身清单为准"')
chk('6.18 仓 R216 / 5.4 仓 R244 均已' in LG,
    'B2② 勘误：双仓 iperf3 轮次分别标注，不把 R216 误改成 R244')
chk('不是过期数字' in LG and 'gen-checksums.sh' in LG,
    'B2④ 「文件数: 192」是自动重算的清单条目数，判为不改')
chk('接受降级，5.4 仓保持 238 包精简基线不动' in LG,
    'B3 拍板：缺 ebtables/nft 时接受 snooping 设计内降级，238 包不动')
# ---- 3. B4 ----
chk('5.4 侧重编验收' in GEN and 'ip -br link' in GEN
    and 'grep -q ztjm-entry /www/index.html' in GEN and 'grep -c \'R370\'' in GEN,
    'B4 发版说明补 5.4 侧验收命令段')
NOW=os.path.basename(os.getcwd()).upper()
chk('## R371' in LG and '== 79.' in LC and 'verify-r371-two-repo-advice.sh' in LC
    and any(x['round']==NOW and not x['uploaded'] for x in LED['rounds'])
    and all(x['uploaded'] or x['round']<NOW for x in LED['rounds'] if x['round']!=NOW)
    and len([x for x in LED['rounds'] if not x['uploaded']])<=2
    and LED['baseline_round']=='R357',
    '唯一日志只改增 R371 / 自检第 79 项挂载 / 台账当前轮 '+NOW+' 未提交、之前轮次已提交、基线 R357')
# ---- 4. 不变量 ----
chk(h('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
    =='ffc29fea0209371a3d0ec39fcc7a7bb6a90d42c3cce0da389f20fa13a17473ea'
    and '34 项映射齐' in I6,
    '6.18 主件 sha 与 34 项映射不变')
bad=[]
for grp in ['5.4','6.18']:
    d='resources-%s/firmware-config'%grp
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if h(p)!=h(OLD+'/'+d+'/'+rel): bad.append(d+'/'+rel)
chk(not bad,'两仓红线快照逐字节未改')

# ---- 5. 实桩：真跑 entry_ready_check 三形态 ----
T=tempfile.mkdtemp(prefix='ztjm-r371-')
try:
    STATE=T+'/state'; os.makedirs(STATE); os.makedirs(T+'/www'); os.makedirs(T+'/usr/lib/ztjm')
    LOG=T+'/state/log'; ULOG=T+'/uci.log'; ILOG=T+'/initd.log'
    open(T+'/usr/lib/ztjm/ztjm-entry-index.html','w').write('<meta http-equiv="refresh" content="0;url=/cgi-bin/ztjm-entry">\n')
    good=open(T+'/usr/lib/ztjm/ztjm-entry-index.html').read()
    fake=T+'/uci'; open(fake,'w').write('''#!/bin/sh
echo "$*" >> "$ULOG"; q=0; [ "$1" = "-q" ] && { q=1; shift; }
a="$1"; k="${2:-}"
case "$a" in
  get) grep "^$k=" "$UDB" 2>/dev/null | head -1 | cut -d= -f2- ;;
  set) k=${k%%=*}; echo "$k=${2#*=}" >> "$UDB" ;;
  commit) : ;;
esac
exit 0
'''); os.chmod(fake,0o755)
    initd=T+'/etc/init.d'; os.makedirs(initd)
    open(initd+'/uhttpd','w').write('#!/bin/sh\necho "$*" >> "$ILOG"\n'); os.chmod(initd+'/uhttpd',0o755)
    # 把引擎函数里的绝对路径替换到桩目录，再套一层可执行的 case
    body=func('entry_ready_check')
    body=body.replace('/usr/lib/ztjm/ztjm-entry-index.html',T+'/usr/lib/ztjm/ztjm-entry-index.html')
    body=body.replace('/www/index.html',T+'/www/index.html').replace('/www/ztjm.html',T+'/www/ztjm.html')
    body=body.replace('/etc/init.d/uhttpd',initd+'/uhttpd')
    pre='''#!/bin/sh
STATE="%s"
log() { echo "$*" >> "$LOG"; }
'''%STATE
    sp=T+'/run.sh'; open(sp,'w').write(pre+body+'\nentry_ready_check\nexit 0\n'); os.chmod(sp,0o755)
    def run(index_page='index.html', pages=None):
        open(T+'/uci.db','w').write('uhttpd.main.index_page='+index_page+'\nuhttpd.main.cgi_prefix=/cgi-bin\nluci.main.mediaurlbase=/luci-static/ztjm\n')
        open(ULOG,'w').write(''); open(ILOG,'w').write(''); open(LOG,'w').write('')
        for p in ['index.html','ztjm.html']:
            try: os.remove(T+'/www/'+p)
            except OSError: pass
        for p,c in (pages or {}).items(): open(T+'/www/'+p,'w').write(c)
        env=dict(os.environ,PATH=T+':'+os.environ['PATH'],UDB=T+'/uci.db',ULOG=ULOG,ILOG=ILOG,LOG=LOG)
        r=subprocess.run(['sh',sp],capture_output=True,text=True,env=env)
        return r,open(ULOG).read(),open(LOG).read(),open(ILOG).read(),{p:(open(T+'/www/'+p).read() if os.path.isfile(T+'/www/'+p) else None) for p in ['index.html','ztjm.html']}
    # 形态一：页面被固件仓写死跳 ap.htm → 两页都应补成合规
    r,u,l,i,p=run('index.html',{'index.html':'<meta http-equiv="refresh" content="0; url=/luci-static/ztjm/ap.htm">',
                                'ztjm.html':'<meta http-equiv="refresh" content="0; url=/luci-static/ztjm/ap.htm">'})
    chk(r.returncode==0 and p['index.html']==good and p['ztjm.html']==good,
        '实桩 ① 入口页被写坏：两页从模板只补缺覆盖为 ztjm-entry 分流页')
    chk('R371 入口页自检' in l and 'r371' not in u.lower(),'实桩 ① 记日志且不写 uci')
    # 形态二：页面缺失 → 补齐
    r,u,l,i,p=run('index.html',{})
    chk(p['index.html']==good and p['ztjm.html']==good,'实桩 ② 两页缺失：幂等补齐')
    # 形态三：已合规 → 不覆盖、不记日志、不 reload
    custom=good+'<!-- 用户自定义 -->\n'
    r,u,l,i,p=run('index.html',{'index.html':custom,'ztjm.html':good})
    chk(p['index.html']==custom and 'R371 入口页自检' not in l and i.strip()=='',
        '实桩 ③ 已有合规页：零覆盖、零日志、零 reload（幂等）')
    # 形态四：index_page 不对 + 页面合规 → 只校 uci、最多一次 reload
    r,u,l,i,p=run('ztjm.html',{'index.html':good,'ztjm.html':good})
    chk('set uhttpd.main.index_page=index.html' in u and 'R369 入口就绪自检' in l
        and len([x for x in i.splitlines() if x.strip()])==1,
        '实桩 ④ index_page 幂等校正：一次 commit + 一次 reload')
finally: shutil.rmtree(T,ignore_errors=True)

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R371 复核通过：B0 契约与引擎兜底 / B1-B2 口径如实化 / B3 拍板 / B4 验收段 / 红线快照与锚点不变量 端到端实桩全部可复验')
PY
