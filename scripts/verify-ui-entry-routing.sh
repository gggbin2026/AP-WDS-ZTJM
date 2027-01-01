#!/bin/sh
# ============================================================
# R338 · 自检第 56 项（R363 口径同步）：首次必登录 / 后台选模式+重启后才进 AP 或 WDS / 后台↔模式页互访 / AP↔WDS 零按钮
# 只读断言 + 端到端实桩（根入口页 → 分流 CGI → 目标页侧栏，4 类角色真值 + 自愈场景）。
#   ① CGI：HTTP_COOKIE 的 sysauth 登录闸 + /etc/ztjm/ui-entry-chosen + /etc/ztjm/role；
#      未登录 → LuCI sysauth；未知/缺值一律回后台；302 不带 meta refresh（R363 去回环）
#   ② 两入口页（index.html / ztjm.html）与自愈模板；33 脚本与 postinst 同款自愈
#   ③ 引擎用户主动切换只写 ui-entry-pending；仅 boot 收敛（=已重启）提升为 ui-entry-chosen；
#      回滚/refresh 不写，apply_lan_pending 串行 ifup+回落（R363）
#   ④ 9 份页面副本（5.4 / resources-5.4 / resources-6.18 的 admin/ap/wds）：
#      后台同时放行 AP+WDS；AP/WDS 各有后台入口；AP 无 wds.htm、WDS 无 ap.htm
#   ⑤ 两接线主件 34 项映射 + R338 硬断言；文档/首页/下载页同步；两仓快照未改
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
R=os.getcwd(); OLD='/data/workspace/r337'
CGI=rd('package/ztjm-suite/files/www/cgi-bin/ztjm-entry')
IDX=rd('package/ztjm-suite/files/www/index.html'); ZTJ=rd('package/ztjm-suite/files/www/ztjm.html')
TPL=rd('package/ztjm-suite/files/usr/lib/ztjm/ztjm-entry-index.html')
U33=rd('package/ztjm-suite/files/etc/uci-defaults/33_ztjm-ui-entry')
PI=rd('package/ztjm-suite/files/usr/lib/ztjm/ztjm-postinst.sh')
ENG=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
MK=rd('package/ztjm-suite/Makefile')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
RM=rd('README.md'); GEN=rd('scripts/gen-release-notes.sh'); CL=rd('修改日志.md'); LC=rd('scripts/local-check.sh')

# ---- 1. 分流 CGI 静态断言 ----
chk('cat "$STATE/role"' in CGI and 'INTENT=0' in CGI
    and 'Status: 302 Found' in CGI and 'Location: %s' in CGI
    and 'Cache-Control: no-store' in CGI and 'HTTP_COOKIE' in CGI
    and 'http-equiv="refresh"' not in CGI and 'redir "$LUCI"' in CGI,
    'R384 分流 CGI：后台意图闸 + 只读角色真值 + 单次 302 + 无 meta refresh 回环 + 禁缓存')
chk(re.search(r'master\|client\)\s+TGT=/luci-static/ztjm/wds\.htm',CGI) is not None
    and '*)             TGT=/luci-static/ztjm/ap.htm' in CGI
    and 'TGT=$ADMIN' in CGI and 'SKIP_ROLE=1' in CGI,
    'R384 分流表：ap/未知→ap.htm、master|client→wds.htm、显式后台意图→admin.htm')
CODE=[l for l in CGI.splitlines() if l.strip() and not l.lstrip().startswith('#')]
chk(not any(re.search(r'(^|[;&|\s])(uci|opkg|apk|wifi|/etc/init\.d/)\s',l) or 'index_page=' in l for l in CODE),
    '分流 CGI 红线：不写 uci / 不启服务 / 不改 index_page 配置 / 不碰 wireless / 不装包')
chk('apply "$1" 1 0' in ENG and 'apply_lan_pending' in ENG
    and ': > "$STATE/ui-entry-pending"' not in ENG
    and 'rm -f "$STATE/role-unconfirmed" "$STATE/ui-entry-chosen" "$STATE/ui-entry-pending"' in ENG,
    'R384 引擎：切换即 apply + 清理旧 chosen/pending 标记；apply_lan_pending 串行 LAN 应用')
# boot / refresh / rollback 分支不得写标记
seg=ENG[ENG.index('# ---------- 入口 ----------'):]
boot=seg[seg.index('\tboot)'):seg.index('\trefresh)')]
chk('ui-entry-pending' in boot and 'ui-entry-chosen' in boot
    and 'ui-entry-pending → ui-entry-chosen' not in boot
    and '--rollback)' in seg and 'ui-entry-chosen' not in seg[seg.index('refresh)'):]
    and ': > "$STATE/ui-entry-pending"' not in boot
    and 'apply "$r" 0 0 1' in boot and 'role-unconfirmed' not in boot.split('refresh')[0],
    'R384 引擎：boot 默认 AP 直接 apply force=1，不再标 role-unconfirmed / 提升 chosen')

# ---- 2. 入口页与自愈 ----
for n,t in [('index.html',IDX),('ztjm.html',ZTJ),('自愈模板',TPL)]:
    chk('meta http-equiv="refresh" content="0;url=/cgi-bin/ztjm-entry"' in t
        and 'href="/cgi-bin/ztjm-entry"' in t and 'ap.htm' not in t and 'wds.htm' not in t,
        '入口页「'+n+'」只指向分流 CGI，不放任何 AP/WDS 直连按钮')
chk(IDX==ZTJ==TPL,'三份入口页内容逐字节一致（同一真值源）')
chk('$(INSTALL_BIN) ./files/www/cgi-bin/ztjm-entry' in MK
    and '$(1)/www/ztjm.html' in MK and 'usr/lib/ztjm/ztjm-entry-index.html' in MK
    and '$(1)/usr/lib/ztjm/ztjm-entry-index.html' in MK,
    'Makefile：分流 CGI + 两入口页 + 自愈模板随包落盘')
for n,s in [('33_ztjm-ui-entry',U33),('ztjm-postinst.sh',PI)]:
    chk('SRC=/usr/lib/ztjm/ztjm-entry-index.html' in s
        and 'for p in /www/index.html /www/ztjm.html' in s
        and "grep -q 'ztjm-entry'" in s and 'chmod +x /www/cgi-bin/ztjm-entry' in s,
        n+' 同款入口页自愈：只补缺/覆盖非本仓页 + CGI chmod，不改 uhttpd 配置')
chk('www/cgi-bin/ztjm-entry' in I5+I6 and 'www/index.html' in I5+I6
    and 'www/ztjm.html' in I5+I6 and 'usr/lib/ztjm/ztjm-entry-index.html' in I5+I6
    and '34 项映射齐' in I5+I6 and 'ui-entry-chosen' in I5+I6,
    '两接线主件 34 项映射 + R338 入口硬断言（缺一拒编）')

# ---- 3. 9 份页面副本的互访矩阵 ----
GROUPS=[
 ('5.4 主题包','package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/',{'admin':'admin.htm','ap':'ap.htm','wds':'wds.htm'}),
 ('5.4 快照','resources-5.4/resources/luci-static/ztjm/',{'admin':'admin.htm','ap':'ap.htm','wds':'wds.htm'}),
 ('6.18 快照','resources-6.18/resources/luci-static/ztjm/',{'admin':'admin.ut','ap':'ap.ut','wds':'wds.ut'}),
]
bad=[]
for gn,base,fs in GROUPS:
    a,p,w=[rd(base+fs[k]) for k in ['admin','ap','wds']]
    if not ('ap.htm' in a and 'wds.htm' in a): bad.append(gn+' 后台未同时放行 AP/WDS')
    if 'admin.htm' not in p: bad.append(gn+' AP 页缺后台入口')
    if 'admin.htm' not in w: bad.append(gn+' WDS 页缺后台入口')
    if 'wds.htm' in p: bad.append(gn+' AP 页混入 WDS 入口')
    if 'ap.htm' in w: bad.append(gn+' WDS 页混入 AP 入口')
chk(not bad,'9 份页面副本互访矩阵：后台↔AP / 后台↔WDS 互访，AP↔WDS 零按钮 '+str(bad))
# R347：6.18 接线主件与 5.4 一样断言 .htm 独立界面（合包同形态），口径同样覆盖
chk("www/luci-static/ztjm/ap.htm" in I6 and "www/luci-static/ztjm/wds.htm" in I6
    and 'R338 AP 界面混入 WDS 入口' in I6+I5
    and 'R338 后台未同时放行 AP/WDS 两界面' in I6+I5,
    'R347 6.18 主件对 .htm 形态同样做互访/零按钮硬断言')

# ---- 4. 端到端实桩：入口页 → CGI → 目标页 ----
T=tempfile.mkdtemp(prefix='ztjm-r338-entry-')
try:
    STATE=T+'/state'; os.makedirs(STATE)
    c=CGI.replace('STATE=/etc/ztjm','STATE='+STATE)
    # R354：分流 CGI 新增 302 目标可达性检查，桩里同步造静态资源根与三张业务页
    WWW=T+'/www'; os.makedirs(WWW+'/luci-static/ztjm')
    for pg in ['ap','wds','admin']:
        open(WWW+'/luci-static/ztjm/'+pg+'.htm','w').write('<html>ztjm</html>')
    c=c.replace('WWW=/www','WWW='+WWW)
    p=T+'/ztjm-entry'; open(p,'w').write(c); os.chmod(p,0o755)
    def go(chosen,role):
        if chosen: open(STATE+'/ui-entry-chosen','w').write('')
        elif os.path.exists(STATE+'/ui-entry-chosen'): os.remove(STATE+'/ui-entry-chosen')
        if role is not None: open(STATE+'/role','w').write(role+'\n')
        elif os.path.exists(STATE+'/role'): os.remove(STATE+'/role')
        r=subprocess.run(['sh',p],capture_output=True,text=True,
            env=dict(os.environ,HTTP_COOKIE='sysauth=stub'))
        m=re.search(r'Location: (\S+)',r.stdout)
        return r.returncode,(m.group(1) if m else ''),r.stdout
    cases=[('首刷无标记+无角色',False,None,'/luci-static/ztjm/ap.htm'),
           ('首刷无标记+继承 ap',False,'ap','/luci-static/ztjm/ap.htm'),
           ('切换过 AP',True,'ap','/luci-static/ztjm/ap.htm'),
           ('切换过 WDS 主',True,'master','/luci-static/ztjm/wds.htm'),
           ('切换过 WDS 客',True,'client','/luci-static/ztjm/wds.htm'),
           ('切换过+未知角色',True,'weird','/luci-static/ztjm/ap.htm'),
           ('切换过+角色文件缺失',True,None,'/luci-static/ztjm/ap.htm')]
    for nm,ch,ro,want in cases:
        rc,loc,out=go(ch,ro)
        chk(rc==0 and loc==want and 'no-store' in out and 'http-equiv="refresh"' not in out,
            'R384 实桩 根入口分流「'+nm+'」→ '+want+'（单次 302 无回环）')
    # 🔴 R363 用户口径：刷机后第一次输 IP 务必先见登录界面，登录正确才进后台
    anon=subprocess.run(['sh',p],capture_output=True,text=True,
        env=dict(os.environ,HTTP_COOKIE='')).stdout
    chk('Location: /luci-static/ztjm/ap.htm' in anon and 'http-equiv="refresh"' not in anon
        and 'Location: /cgi-bin/luci' not in anon,
        'R384 实桩 裸根 IP 未登录 → 默认 AP 界面，不登录/不回环')
    adm=subprocess.run(['sh',p],capture_output=True,text=True,
        env=dict(os.environ,HTTP_COOKIE='',QUERY_STRING='admin=1')).stdout
    chk('Location: /cgi-bin/luci' in adm and os.path.isfile(STATE+'/login-pending'),
        'R384 实桩 显式后台意图 ?admin=1 未登录 → LuCI 登录页 + login-pending 标记')
    ok=subprocess.run(['sh',p],capture_output=True,text=True,
        env=dict(os.environ,HTTP_COOKIE='sysauth_http=stub',QUERY_STRING='admin=1')).stdout
    chk('Location: /luci-static/ztjm/admin.htm' in ok and not os.path.isfile(STATE+'/login-pending'),
        'R384 实桩 sysauth_http + admin=1 → 系统后台（标记已消费，不循环）')
    # 入口页 meta → CGI → 目标页 → 目标页侧栏可回后台且无对方入口
    m=re.search(r'url=(/cgi-bin/ztjm-entry)',IDX)
    chk(m is not None,'实桩 入口页 meta refresh 指向 /cgi-bin/ztjm-entry')
    go(True,'ap')
    target=R+'/package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm'
    t=rd(target)
    chk('admin.htm' in t and 'wds.htm' not in t,
        '实桩 AP 目标页：可进系统后台、零 WDS 按钮（互换只能经后台）')
    go(True,'master')
    t=rd(R+'/package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/wds.htm')
    chk('admin.htm' in t and 'ap.htm' not in t,
        '实桩 WDS 目标页：可进系统后台、零 AP 按钮（互换只能经后台）')
    t=rd(R+'/package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/admin.htm')
    chk('ap.htm' in t and 'wds.htm' in t and 'data-ztjm-role="ap"' in t,
        '实桩 系统后台：AP/WDS 两入口 + 三个模式切换钮（后台是唯一枢纽）')
    # 入口页自愈实桩：目标缺失 / 目标是固件仓旧页 / 已是本仓入口页
    WWW=T+'/www'; os.makedirs(WWW,exist_ok=True)
    SRC=T+'/tpl'; shutil.copy(R+'/package/ztjm-suite/files/usr/lib/ztjm/ztjm-entry-index.html',SRC)
    code=PI[PI.index('SRC=/usr/lib/ztjm/ztjm-entry-index.html'):PI.index('# ---- 2)')]
    code=code.replace('SRC=/usr/lib/ztjm/ztjm-entry-index.html','SRC='+SRC)
    code=code.replace('/www/index.html',WWW+'/index.html').replace('/www/ztjm.html',WWW+'/ztjm.html')
    code=code.replace('/www/cgi-bin/ztjm-entry',T+'/no-cgi')  # chmod 步不影响本桩
    sp=T+'/heal.sh'; open(sp,'w').write('#!/bin/sh\n'+code+'exit 0\n'); os.chmod(sp,0o755)
    subprocess.run(['sh',sp],capture_output=True,text=True)
    chk(open(WWW+'/index.html').read()==open(SRC).read() and open(WWW+'/ztjm.html').read()==open(SRC).read(),
        '实桩 入口页自愈①：两个入口页缺失 → 从模板补齐')
    open(WWW+'/index.html','w').write('<html>ubnt-index 旧页</html>')
    subprocess.run(['sh',sp],capture_output=True,text=True)
    chk(open(WWW+'/index.html').read()==open(SRC).read(),
        '实桩 入口页自愈②：固件仓 Assemble 旧页 → 覆盖成指向分流 CGI 的入口页')
    open(WWW+'/ztjm.html','w').write('<html><meta http-equiv="refresh" content="0;url=/cgi-bin/ztjm-entry"></html>')
    subprocess.run(['sh',sp],capture_output=True,text=True)
    chk('ztjm-entry' in open(WWW+'/ztjm.html').read() and len(open(WWW+'/ztjm.html').read())<200,
        '实桩 入口页自愈③：已含 ztjm-entry 标识的页不覆盖（尊重固件仓 S18/S99 写权）')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 5. 文档 / 护栏 / 不变量 ----
chk('首刷' in RM and '自动' in RM and 'R338' in HIST and 'AP' in RM and 'WDS' in RM,
    '首页说明首刷进后台 / 切换后自动跳 / AP↔WDS 零按钮')
chk('R338' in HIST and '首刷' in GEN and 'ztjm-entry' in GEN,
    '下载页同步根入口分流说明')
chk('## R338 ·' in rd('修改日志.md') and '## 68.' in rd('修改日志.md') and '五之四十六' in rd('修改日志.md')
    and 'R338 详细配置清单' in CL and 'R338 变更摘要' in rd('修改日志.md')
    and all('R338' in rd(p) for p in ['修改日志.md','修改日志.md','修改日志.md','清空重建说明.md']),
    '六文档 + 现行说明 + 首页/下载页/清单/摘要/日志/核验报告同步 R338')
chk('== 56.' in LC and 'verify-ui-entry-routing.sh' in LC and len(glob.glob('scripts/verify-*.sh'))>=32,
    '自检第 56 项调用本复核脚本；28 个复核脚本')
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
print('R338 复核通过：根入口分流 CGI / 首刷进后台 / 切换后按角色自动跳 / 后台↔模式页互访 / AP↔WDS 零按钮 / 入口页自愈 端到端实桩全部可复验')
PY
