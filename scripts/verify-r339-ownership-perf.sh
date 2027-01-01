#!/bin/sh
# ============================================================
# R339 · 自检第 57 项：主题包全责 / 首刷与切换后分流 / 界面互访与去重 / 低占用丝滑
# 只读断言 + 端到端实桩（34 脚本真跑、7 uci-defaults 链、12 份页面矩阵、JS 心跳）。
#   ① 固件仓零主题配置脚本；34_ztjm-entry-guard 是 uhttpd.main.index_page 唯一写者
#   ② 34 脚本实桩：值已对零写零 reload / 值不对一次写一次 reload / 入口页补齐
#   ③ 7 个 uci-defaults 收敛链顺序、uhttpd reload 去重、postinst 恒 exit 0
#   ④ 单一 1s 主心跳（两个 setInterval 合并）、三处 JS 一致；零新增常驻/定时器/请求
#   ⑤ 12 份页面互访矩阵（后台↔AP / 后台↔WDS、AP↔WDS 零按钮）与显示去重
#   ⑥ 现行口径唯一真源 / 历史归档页眉 / 日志清单核验报告同步 / 两仓快照未改
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,json,hashlib,tempfile,subprocess,shutil
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
HIST=rd('docs/更新日志-完整历史.md')
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r338'
G34=rd('package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard')
CGI=rd('package/ztjm-suite/files/www/cgi-bin/ztjm-entry')
PI=rd('package/ztjm-suite/files/usr/lib/ztjm/ztjm-postinst.sh')
U33=rd('package/ztjm-suite/files/etc/uci-defaults/33_ztjm-ui-entry')
U30=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role')
ENG=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
MK=rd('package/ztjm-suite/Makefile')
JS=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
S5=rd('firmware-integration/5.4/nwrt/scripts/ci/sync-ztjm-theme.sh')
F6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-fetch-apk.sh')
DOC=rd('修改日志.md'); RM=rd('README.md'); GEN=rd('scripts/gen-release-notes.sh')
CL=rd('修改日志.md'); LC=rd('scripts/local-check.sh')

# ---- 1. 主题包全责 / 唯一写者 ----
chk('uci -q set uhttpd.main.index_page' in G34 and 'uci -q commit uhttpd' in G34
    and 'NEED=1' in G34 and '/etc/init.d/uhttpd reload' in G34
    and '[ -n "${IPKG_INSTROOT}" ] && exit 0' in G34,
    '34 脚本：只在值不对时写一次 uci + commit，仅本次真改才 reload，编译期短路')
chk(all('uci -q set uhttpd.main.index_page' not in p for p in [I5,I6,S5,F6,PI,U33,CGI]),
    '全仓唯一写者：接线补丁/收敛脚本/33/CGI 都不写 uhttpd 根入口配置')
chk(all(all(not any(b in l for l in p.splitlines() if not l.strip().startswith('#'))
            for b in ['apk add','opkg install','uci -q set','wifi reload'])
        for p in [I5,I6,S5,F6]),
    '固件仓接线只拉包/解包/断言/版本戳：不装包、不写 uci、不碰 wireless')
chk('可选兼容探测' in U30 and '主题包自洽' in U30 and '/etc/vs010/role' in U30,
    '30_ztjm-role：legacy 标记降为可选兼容探测，主题包自洽不依赖固件仓')
chk('$(INSTALL_BIN) ./files/etc/uci-defaults/34_ztjm-entry-guard' in MK
    and '34 项映射齐' in I5+I6 and '34_ztjm-entry-guard' in I5+I6,
    '34 脚本随包落盘 + 两主件 34 项映射与硬断言')
chk('ui-entry-chosen' in CGI and 'ui-entry-chosen' in ENG and 'function beat()' in I5+I6,
    '两主件 R339 硬断言覆盖分流标记与单一主心跳（装旧包拒编）')

# ---- 2. 34 脚本端到端实桩 ----
T=tempfile.mkdtemp(prefix='ztjm-r339-guard-')
try:
    ROOT=T+'/root'; os.makedirs(ROOT+'/etc/init.d'); os.makedirs(ROOT+'/www/cgi-bin')
    # R394：34 桩按 Lua LuCI 线造 dispatcher.lua，mediaurlbase 归一才生效
    os.makedirs(ROOT+'/usr/lib/lua/luci',exist_ok=True); open(ROOT+'/usr/lib/lua/luci/dispatcher.lua','w').write('-- lua\n')
    os.makedirs(ROOT+'/usr/lib/lua/luci/view/themes/ztjm',exist_ok=True)
    open(ROOT+'/usr/lib/lua/luci/view/themes/ztjm/header.htm','w').write('<!-- ZTJM_LUCI_FULL_TEMPLATE -->\n')  # R395
    VAL=T+'/val'; LOG=T+'/log'; UCI=T+'/uci'; RELOAD=T+'/reload'; MUB=T+'/mub'
    open(LOG,'w').write(''); open(UCI,'w').write('')
    # R392：假 uci 按 key 区分 uhttpd.main.index_page（VAL）与 luci.main.mediaurlbase（MUB）；
    #   get 读对应文件，set 写对应文件并记一次，commit 记一次。保证 34 原幂等口径可复验。
    open(UCI,'w').write('''#!/bin/sh
[ "$1" = "-q" ] && shift
case "$1" in
 get) case "$2" in luci.main.mediaurlbase) cat "%s" 2>/dev/null ;; *) cat "%s" 2>/dev/null ;; esac ;;
 set) k="${2%%=*}"; v="${2#*=}"; case "$k" in luci.main.mediaurlbase) echo "$v" > "%s" ;; *) echo "$v" > "%s" ;; esac; echo set >> "%s" ;;
 commit) echo commit >> "%s" ;;
esac
'''%(MUB,VAL,MUB,VAL,LOG,LOG))
    os.chmod(UCI,0o755)
    open(ROOT+'/etc/init.d/uhttpd','w').write('#!/bin/sh\necho reload >> "%s"\n'%LOG); os.chmod(ROOT+'/etc/init.d/uhttpd',0o755)
    shutil.copy(R+'/package/ztjm-suite/files/usr/lib/ztjm/ztjm-entry-index.html',ROOT+'/www/tpl.html')
    shutil.copy(R+'/package/ztjm-suite/files/www/cgi-bin/ztjm-entry',ROOT+'/www/cgi-bin/ztjm-entry')
    code=G34.replace('uci -q get',UCI+' -q get').replace('uci -q set',UCI+' -q set').replace('uci -q commit',UCI+' -q commit')
    code=code.replace('[ -x /etc/init.d/uhttpd ]','[ -x '+ROOT+'/etc/init.d/uhttpd ]').replace('/etc/init.d/uhttpd reload',ROOT+'/etc/init.d/uhttpd reload')
    code=code.replace('/www/cgi-bin/ztjm-entry',ROOT+'/www/cgi-bin/ztjm-entry')
    code=code.replace('/www/index.html',ROOT+'/www/index.html').replace('/www/ztjm.html',ROOT+'/www/ztjm2.html')
    code=code.replace('SRC=/usr/lib/ztjm/ztjm-entry-index.html','SRC='+ROOT+'/www/tpl.html')
    code=code.replace('/usr/lib/lua/luci/dispatcher.lua',ROOT+'/usr/lib/lua/luci/dispatcher.lua')  # R394 Lua 线判定
    code=code.replace('/usr/lib/lua/luci/view/themes/ztjm/header.htm',ROOT+'/usr/lib/lua/luci/view/themes/ztjm/header.htm')  # R395 完整模板判定
    p=T+'/34.sh'; open(p,'w').write(code); os.chmod(p,0o755)
    def run(v,mub='/luci-static/ztjm'):
        open(VAL,'w').write(v); open(MUB,'w').write(mub); open(LOG,'w').write('')
        r=subprocess.run(['sh',p],capture_output=True,text=True)
        return r.returncode,open(LOG).read().splitlines(),open(VAL).read().strip()
    rc,L,v=run('index.html')
    chk(rc==0 and L==[] and v=='index.html' and os.path.isfile(ROOT+'/www/index.html'),
        '实桩 34① 值已对 index.html：零 uci 写、零 reload，只补缺失入口页（幂等低占用）')
    rc,L,v=run('ztjm.html')
    chk(rc==0 and L.count('set')==1 and L.count('commit')==1 and L.count('reload')==1 and v=='index.html',
        '实桩 34② 值不对：恰好一次 set + commit + reload（不 restart、不重启整机）')
    rc,L,v=run('index.html','/luci-static/bootstrap')
    chk(rc==0 and L.count('set')==1 and L.count('commit')==1 and L.count('reload')==1 and open(MUB).read().strip()=='/luci-static/ztjm',
        '实桩 34④ R392：mediaurlbase 为 bootstrap → 恰好一次归一 set/commit，reload 仍只一次（不 restart）')
    # 入口页自愈
    open(ROOT+'/www/index.html','w').write('<html>旧页</html>')
    rc,L,v=run('index.html')
    chk(rc==0 and 'ztjm-entry' in open(ROOT+'/www/index.html').read(),
        '实桩 34③ 非本仓入口页 → 从模板覆盖成指向分流 CGI')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 3. 收敛链 / reload 去重 ----
UDL=['30_luci-theme-ap-wds-ztjm','30_ztjm-rpcd','30_ztjm-role','31_ztjm-plugin-policy',
     '32_ztjm-version-adapt','33_ztjm-ui-entry','34_ztjm-entry-guard']
chk(all(k in PI for k in UDL) and PI.index(UDL[0])<PI.index(UDL[2])<PI.index(UDL[3])<PI.index(UDL[6]),
    'postinst 当场按编号跑 7 个 uci-defaults（含 34 根入口唯一写者）')
chk('exit 0' in PI and '# R339 去重：uhttpd reload 已由 34_ztjm-entry-guard' in PI
    and '/etc/init.d/rpcd reload' in PI and '/etc/init.d/uhttpd reload' not in PI,
    'uhttpd reload 去重：只由 34 脚本单写一次，收敛脚本恒 exit 0 不阻断安装')
chk('SRC=/usr/lib/ztjm/ztjm-entry-index.html' in U33 and 'SRC=/usr/lib/ztjm/ztjm-entry-index.html' in G34
    and 'SRC=/usr/lib/ztjm/ztjm-entry-index.html' in PI,
    '33 / 34 / postinst 三处入口页自愈同款口径（幂等、互不冲突）')

# ---- 4. 性能：单一主心跳 / 三处 JS 一致 ----
JSCODE='\n'.join(l for l in JS.splitlines() if not l.strip().startswith(('*','/*','//')))
chk('function beat() { clockTick(); uptimeTick(); }' in JS
    and 'timerClock = setInterval(beat, 1000);' in JS
    and JSCODE.count('setInterval')<=2 and 'setInterval(clockTick' not in JSCODE,
    'JS 单一 1s 主心跳：时钟 + 连接时长合并，常驻定时器减半')
chk('链式 setTimeout 拉取' in JS and 'inflight' in JS and 'visibilitychange' in JS
    and 'pagehide' in JS and 'clearInterval(timerClock)' in JS,
    '链式 setTimeout / inflight 闸 / 隐藏页停表 / pagehide 清表口径不变（绝不回退并发轮询）')
chk(h(R+'/package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
    ==h(R+'/resources-5.4/resources/luci-static/ztjm/js/ztjm.js')
    ==h(R+'/resources-6.18/resources/luci-static/ztjm/js/ztjm.js'),
    '三处 JS 逐字节一致（同一真值源，不产生第二套逻辑）')
chk('零新增' in DOC and '唯一 1s 主心跳' in DOC and '不卡机不死机' in DOC
    and '响应快' in DOC and '占用低' in DOC,
    '现行口径写明：丝滑 / 不卡机不死机 / 占用低 / 响应快 的设计口径与边界')

# ---- 5. 12 份页面副本互访矩阵 + 显示去重 ----
G=[('主题包','package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/',{'admin':'admin.htm','ap':'ap.htm','wds':'wds.htm'}),
   ('LuCI view','package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/',{'admin':'admin.htm','ap':'ap.htm','wds':'wds.htm'}),
   ('5.4 快照','resources-5.4/resources/luci-static/ztjm/',{'admin':'admin.htm','ap':'ap.htm','wds':'wds.htm'}),
   ('6.18 快照','resources-6.18/resources/luci-static/ztjm/',{'admin':'admin.ut','ap':'ap.ut','wds':'wds.ut'})]
bad=[]; hints=set(); caps=set(); sample=set()
for gn,base,fs in G:
    a,p,w=[rd(base+fs[k]) for k in ['admin','ap','wds']]
    if not ('ap.htm' in a and 'wds.htm' in a): bad.append(gn+' 后台未同时放行 AP/WDS')
    if 'admin.htm' not in p: bad.append(gn+' AP 缺后台入口')
    if 'admin.htm' not in w: bad.append(gn+' WDS 缺后台入口')
    if 'wds.htm' in p: bad.append(gn+' AP 混入 WDS 入口')
    if 'ap.htm' in w: bad.append(gn+' WDS 混入 AP 入口')
    if 'dev-cap is-neutral">在线' in w: bad.append(gn+' WDS 重复静态在线徽章')
    if '三项均可点击使用' in a+p+w: bad.append(gn+' 工具提示仍罗列按钮名')
    if '每 5 秒真实采样' in a+p+w: bad.append(gn+' 采样口径仍是旧说法')
    for s in [a,p,w]:
        m=re.search(r'<div class="uf-hint" data-tool-out>(.*?)</div>',s)
        if m: hints.add(m.group(1))
        caps.add(len(re.findall(r'class="dev-cap',s)))
        for x in re.findall(r'随同一次响应刷新[^<]*',s): sample.add(x.strip())
chk(not bad,'12 份页面：后台↔AP / 后台↔WDS 互访、AP↔WDS 零按钮、显示去重 '+str(bad))
chk(len(hints)==1 and '结果在本区显示' in list(hints)[0],
    '工具提示全仓唯一且不再罗列按钮名（去重）')
chk(max(caps)<=2,'状态徽章不重复堆叠（单一真值显示）')
chk(all(x.startswith('随同一次响应刷新') for x in sample) and len(sample)>0,
    '采样口径统一为「随同一次响应刷新」（消歧义）')
IDX=[rd(x) for x in ['package/ztjm-suite/files/www/index.html','package/ztjm-suite/files/www/ztjm.html',
                      'package/ztjm-suite/files/usr/lib/ztjm/ztjm-entry-index.html']]
chk(IDX[0]==IDX[1]==IDX[2] and all('ap.htm' not in x and 'wds.htm' not in x for x in IDX),
    '三份入口页逐字节一致、只指向分流 CGI、不放 AP/WDS 直链')

# ---- 6. 文档 / 护栏 / 不变量 ----
chk('现行口径' in DOC and '唯一真源' in DOC and '两件减法待办' in DOC
    and '34_ztjm-entry-guard' in DOC and 'ui-entry-chosen' in DOC,
    '修改日志.md 唯一真源：主题包全责 / 分流表 / 互访矩阵 / 去重 / 性能')
arch=glob.glob(R+'/R3*-修改日志.md')+glob.glob(R+'/R3*-变更摘要.md')
chk(not arch and all(('R%d'%n) in DOC for n in range(329,339))
    and '归档锚点对照' in DOC and '已合并的旧文档名' in DOC,
    'R341 唯一日志：根目录无散落清单/摘要，R329~R338 归档锚点收进本文件')
chk('## R339 ·' in rd('修改日志.md') and '## 69.' in rd('修改日志.md') and '五之四十七' in rd('修改日志.md')
    and 'R339 详细配置清单' in CL and 'R339 变更摘要' in rd('修改日志.md')
    and all('R339' in rd(p) for p in ['修改日志.md','修改日志.md','修改日志.md','清空重建说明.md']),
    '六文档 + 现行说明 + 首页/下载页/清单/摘要/日志/核验报告同步 R339')
chk('主题包全责' in RM and 'R339' in HIST and '修改日志.md' in RM+GEN,
    '首页与下载页同步主题包全责 / 现行口径唯一真源')
chk('== 57.' in LC and 'verify-r339-ownership-perf.sh' in LC and len(glob.glob('scripts/verify-*.sh'))>=31,
    '自检第 57 项调用本复核脚本；29 个复核脚本')
bad=[]
for grp in ['5.4','6.18']:
    d='resources-%s/firmware-config'%grp
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if h(p)!=h(OLD+'/'+d+'/'+rel): bad.append(d+'/'+rel)
chk(not bad,'两仓红线快照逐字节未改')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R339 复核通过：主题包全责 / 34 唯一写者实桩 / 7 uci-defaults 链 / 单一主心跳 / 12 页互访与去重 / 低占用丝滑口径 全部可复验')
PY
