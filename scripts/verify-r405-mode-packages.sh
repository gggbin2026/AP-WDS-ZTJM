#!/bin/sh
# R405 · 自检第 113 项：每内核三模式主题包 / 无切换无配置 / 界面与后台互进 / 六包发布链 / 全仓去歧义
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,re,glob,subprocess,tempfile,shutil
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
PKGS=['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']
PAGES={'ztjm-theme-ap':'ap.htm','ztjm-theme-wds-master':'wds.htm','ztjm-theme-wds-client':'wds.htm'}
BACK={'ztjm-theme-ap':'返回 AP 界面','ztjm-theme-wds-master':'返回 WDS 主界面','ztjm-theme-wds-client':'返回 WDS 客界面'}
W=rd('.github/workflows/release.yml'); GN=rd('scripts/gen-release-notes.sh'); RM=rd('README.md'); LG=rd('修改日志.md')
# ---- 1. 三模式包自身 ----
for p in PKGS:
    mk='package/%s/Makefile'%p
    chk(os.path.isfile(mk), '%s Makefile 存在'%p)
    t=rd(mk)
    chk('PKG_NAME:=%s'%p in t and 'DEPENDS:=' not in t and '零运行期包依赖' in t and 'PKG_ARCH:=all' in t,
        '%s 包名/R413 零运行期包依赖/noarch 正确'%p)
    body=t[t.index('define Package/%s/install'%p):t.index('\nendef',t.index('define Package/%s/install'%p))]
    chk(all((not l.strip()) or l.startswith('\t') for l in body.splitlines()[1:]),
        '%s install 块每行 TAB 开头（R401 口径）'%p)
    cmds=[l for l in body.splitlines() if l.lstrip().startswith(('$(INSTALL_','$(CP)','ln -sf'))]
    chk(cmds and not any(k in '\n'.join(cmds) for k in ['/etc/uci-defaults','/etc/init.d','/etc/hotplug.d',
                                    '/etc/config/','ztjm-role','postinst','plugin-policy','/www/index.html']),
        '%s 不装配置/引擎/uci-defaults/init.d/hotplug/postinst/index.html（%d 条装机命令）'%(p,len(cmds)))
    chk('$(TOPDIR)/package/ztjm/ztjm-theme-common/files/' in body and './files/www/cgi-bin/ztjm-entry' in body,
        '%s 引用共享源码树与包固化入口 CGI'%p)
    # 装机源逐项存在
    miss=[]
    for src in re.findall(r'\$\(TOPDIR\)/package/ztjm/[^ ]+',body):
        # SDK 布局 $D/package/ztjm/<包>/；本仓布局 package/<包>/
        f=src.replace('$(TOPDIR)/package/ztjm/','./package/')
        if not os.path.exists(f): miss.append(f)
    for src in re.findall(r'\./files/[^ ]+',body):
        f='package/'+p+'/'+src[2:]
        if not os.path.exists(f): miss.append(f)
    chk(not miss,'%s 装机引用源全部存在（缺 %s）'%(p,miss))
    # 页面
    d='package/%s/files/www/luci-static/ztjm/'%p
    mode=rd(d+PAGES[p]); adm=rd(d+'admin.htm')
    chk(mode.count('/luci-static/ztjm/admin.htm')>=1 and adm.count('/luci-static/ztjm/'+PAGES[p])>=1,
        '%s 模式界面 ↔ 系统后台互相进入'%p)
    chk(BACK[p] in adm and 'data-icon="⚙"' in adm,
        '%s 系统后台侧栏有「%s」'% (p,BACK[p]))
    chk('data-ztjm-role' not in mode and 'data-ztjm-role' not in adm,
        '%s 两页均无模式切换按钮'%p)
    chk('ztjm-role.js' not in mode and 'ztjm-role.js' not in adm,
        '%s 两页均不加载切换 JS'%p)
    chk('data-pane="cfg"' not in adm and 'data-pane="mode"' not in adm and 'data-pane="svc"' not in adm,
        '%s 系统后台无 配置/切换模式/服务 页签'%p)
    chk('cfg-in' not in adm and 'cfg-dirty' not in adm and 'pwd-guard' not in adm,
        '%s 系统后台无配置表单/未保存徽标/改密提示'%p)
    tabs=re.findall(r'data-tab="([^"]+)"',adm); panes=re.findall(r'data-pane="([^"]+)"',adm)
    chk(set(tabs)==set(panes) and len(tabs)==6 and set(tabs)=={'ov','net','wl','sys','log','adv'},
        '%s 六只读页签 data-tab ↔ data-pane 一一配对：%s'%(p,tabs))
    chk('没有模式切换' in adm and '固件仓出厂固化' in adm,
        '%s 系统后台顶栏写明无切换、配置归固件仓'%p)
# ---- 2. 包固化入口 CGI 实桩（一次 302 / 不读角色 / 不写 uci）----
T=tempfile.mkdtemp(prefix='ztjm-r405-cgi-')
try:
    for p in PKGS:
        cgi='package/%s/files/www/cgi-bin/ztjm-entry'%p
        t=rd(cgi)
        chk('/luci-static/ztjm/'+PAGES[p] in t and '$STATE/role' not in t and 'uci ' not in t
            and 'login-pending' not in t and 'ztjm-install-settle' not in t,
            '%s 入口 CGI 固化目标、无角色读取/登录闸/uci 写'%p)
        # 造可达目标树真跑
        root=T+'/'+p; os.makedirs(root+'/www/luci-static/ztjm',exist_ok=True)
        io.open(root+'/www/luci-static/ztjm/'+PAGES[p],'w').write('x')
        code=t.replace('WWW=/www','WWW=%s/www'%root)
        f=T+'/'+p+'.sh'; io.open(f,'w',encoding='utf-8').write(code)
        o=subprocess.run(['sh',f],capture_output=True,text=True)
        chk(o.returncode==0 and 'Status: 302 Found' in o.stdout
            and 'Location: /luci-static/ztjm/'+PAGES[p] in o.stdout
            and o.stdout.count('302 Found')==1 and 'meta http-equiv' not in o.stdout,
            '%s 入口 CGI 实桩：一次 302 到本包模式页、无 meta refresh 回环'%p)
        # R407：登录页 R379 前端接管与 ztjmLuciPathGuard 都跳 ?admin=1，
        #   入口必须分流到本包系统后台，否则「点后台→登录→又回模式页」互进链断。
        io.open(root+'/www/luci-static/ztjm/admin.htm','w').write('x')
        env=dict(os.environ); env['QUERY_STRING']='admin=1'
        o2=subprocess.run(['sh',f],capture_output=True,text=True,env=env)
        chk(o2.returncode==0 and 'Status: 302 Found' in o2.stdout
            and 'Location: /luci-static/ztjm/admin.htm' in o2.stdout
            and o2.stdout.count('302 Found')==1,
            '%s 入口 CGI admin=1 实桩：一次 302 到系统后台、无回环'%p)
        chk('*admin=1*)' in t and 'QUERY_STRING' in t
            and '$STATE/role' not in t and 'sysauth' not in t and 'uci ' not in t,
            '%s admin=1 只做显式分流，不读角色/不鉴权/不写 uci'%p)
finally:
    shutil.rmtree(T,ignore_errors=True)
# ---- 3. 发布链六包口径 ----
chk('MODE_PKGS: ztjm-theme-ap ztjm-theme-wds-master ztjm-theme-wds-client' in W,'release.yml env 声明三模式包')
chk('for p in ${{ env.MODE_PKGS }}; do\n            build_pkg "$p" || exit 1' in W,'release.yml 编译步循环三模式包')
chk('[ "$CNT" -eq 3 ]' in W and 'assert len(ipk)==3 and len(apk)==3' in W,'发布链硬护栏 每内核 3 包 / dist 3+3')
chk("'mode_packages':pkgs" in W and "'single_package':False" in W and "'compat'][ext]['MODE']" not in W,
    'latest-release.json 列 mode_packages / single_package=false')
chk('compat[ext][\'MODE\']={p:assets[ext][p][\'latest_url\'] for p in pkgs}' in W,
    'latest-release.json compat.MODE 按模式给精确 URL')
chk("pkgs=['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']" in W,
    'latest-release.json pkgs 为三模式包名、无合包')
chk("for q in luci-theme-ap-wds-ztjm ztjm-rpcd ztjm-role ztjm-suite ztjm-i18n-zh-cn; do" in W,
    '历史包明确 unselect_cfg 不选中、不编译、不产出')
chk('for d in package/*/; do' in W,'准备步自动拷全部 package/* 源码树')
# ---- 4. 下载页与全仓去歧义 ----
chk('MODES=[\'ztjm-theme-ap\',\'ztjm-theme-wds-master\',\'ztjm-theme-wds-client\']' in GN
    and 'if len(ipk)!=3 or len(apk)!=3' in GN,'gen-release-notes 校验 3+3 模式包')
chk('## 🟢 R405 · 现行架构' in GN and '历史归档口径' in GN,'下载页有 R405 现行段与历史归档声明')
chk('## 🟢 R405 · 现行架构' in RM.replace('## 🟢 现行架构（R405 起）','## 🟢 R405 · 现行架构') or '现行架构（R405 起）' in RM,
    'README 顶部 R405 现行架构段')
chk('🗄 **以下 R1~R404' in RM and '历史归档' in RM,'README 历史轮次块标归档')
chk('归档声明（R405）' in LG and '## R405 · 唯一日志（现行）' in LG,'修改日志现行标题与归档声明')
chk(os.path.isfile('docs/三包分模式架构-现行口径.md') and os.path.isfile('firmware-integration/R405-分模式三包对接意见.md'),
    '现行总纲(docs/)与两固件仓对接意见单齐')
chk('R405 起主题仓不打包配置' in rd('firmware-integration/最新配置与设置清单-R386.md'),
    '历史配置清单加归档声明')
# ---- 4b. 取数契约：页面 data-k 必须落在真实 CGI 的 13 段字段内（R405 总览表固化） ----
CGI=rd('package/ztjm-theme-common/files/www/cgi-bin/ztjm-data')
sec={}; cur=None
for line in CGI.splitlines():
    m=re.search(r"printf '\"([a-z0-9_]+)\":\{'",line)
    if m: cur=m.group(1); sec[cur]=set(); continue
    if cur and line.strip()=="printf '},'": cur=None
    if not cur: continue
    for k in re.findall(r"kv_[sn] ([a-z_0-9]+) ",line): sec[cur].add(k)
    if '"_if":"' in line: sec[cur].add('_if')
    if '"coord":%s' in line: sec[cur].add('coord')
    if '"ports":[' in line: sec[cur].add('ports')
chk(len(sec)==7 and all(x in sec for x in ['wireless','w24','traffic','self','peer','system','network'])
    and all(('"'+x+'"') in CGI for x in ['time','links','interfaces','routes','leases','log']),
    '取数契约可静态解析：7 个对象段 + time/5 个数组段 = 13 段')
dk=set()
for f in glob.glob('package/ztjm-theme-*/files/www/luci-static/ztjm/*.htm'):
    dk|=set(re.findall(r'data-k="([^"]+)"',rd(f)))
miss=[k for k in sorted(dk) if (lambda a: a[0] not in sec or a[1] not in sec[a[0]])(k.split('.'))]
chk(not miss and len(dk)>=30,
    '页面 %d 个 data-k 全部落在真实 CGI 字段内（无永显 -- 的错配键）%s'%(len(dk),'，缺:'+','.join(miss) if miss else ''))
chk('peer_host()' in CGI and 'kv_s hostname "$(peer_host)"' in CGI,
    'peer.hostname 由租约按对端 MAC 反查真值，不编造、不写机型常量')
chk('data-k="wireless.rate_mbps"' in rd('package/ztjm-theme-wds-master/files/www/luci-static/ztjm/wds.htm'),
    'WDS 连接速率取 station dump 真值字段')
# ---- 5. 不变量 ----
J=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')
chk(J.count('setInterval(beat, 1000)')==1 and 'inflight' in J and 'document.hidden' in J and 'sigCache' in J,
    '共享 JS 唯一 1s 心跳 / inflight 闸 / 隐藏页停表 / sigCache 不破')
chk('ZTJM_FILETRANSFER_PATHS' in J and J.count("'/cgi-bin/luci/admin")==4,
    '文件传输能力探测 4 条候选（R403 真值）随包')
lc=rd('scripts/local-check.sh')
chk('verify-r405-mode-packages.sh' in lc and '== 113.' in lc,'第 113 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R405 复核通过：三模式包 / 无切换无配置 / 互进 / 入口 CGI 实桩 / 六包发布链 / 全仓去歧义 / 不变量')
PY
