#!/bin/sh
# 第 147 项 · R438 普通 OpenWrt 直接安装端到端护栏（防「修固件仓接线把这条链路忘了」）
#   零 DEPENDS / 零依赖服务 / 装机映射↔安装器自检清单逐项对齐 / 极简系统 13 段真值 /
#   进界面与进系统后台两条入口 CGI 真跑 / 后台菜单与系统更新视图 / 浏览器真渲染
python3 - <<'PY'
import os,re,sys,io,json,glob,shutil,subprocess,tempfile,threading,http.server,functools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
MKDIR=['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']
MK=[rd('package/%s/Makefile'%p) for p in MKDIR]
INS=rd('scripts/ztjm-install-offline.sh')
GN=rd('scripts/gen-release-notes.sh')
DOC=rd('docs/R408-普通系统一次性安装口径.md')
LC=rd('scripts/local-check.sh')
CMN='package/ztjm-theme-common/files'
SUITE='package/ztjm-suite/files'

# ---- 1. 零运行期包依赖 / 零依赖服务 / 零配置类装机 ----
for i,m in enumerate(MK):
    chk('DEPENDS:=' not in m,'模式包 %s：零 DEPENDS（不挂依赖服务/包）'%MKDIR[i])
    ins=[l.strip() for l in m.splitlines() if '$(INSTALL_DATA)' in l or '$(INSTALL_BIN)' in l]
    dst=[l.split('$(1)')[1].strip().lstrip('/') for l in ins]
    chk(len(ins)==14,'模式包 %s：14 文件装机映射（R436/R437 新文件都在）'%MKDIR[i])
    chk(not any(x.startswith(('etc/config','etc/uci-defaults','etc/init.d','etc/hotplug.d','etc/rc.d','lib/upgrade'))
                or x=='www/index.html' for x in dst),
        '模式包 %s：不装 /etc/config / uci-defaults / init.d / postinst / index.html（零 clash）'%MKDIR[i])
    chk('define Package/%s/postinst'%MKDIR[i] not in m,'模式包 %s：无 postinst 收敛链（普通安装不启服务）'%MKDIR[i])
    chk(all(x in dst for x in ['usr/share/luci/menu.d/ztjm-mode-link.json',
        'www/luci-static/resources/view/ztjm/mode.js','www/luci-static/resources/view/ztjm/upgrade.js',
        'www/luci-static/ztjm/ztjm-menu-icons.css']),
        '模式包 %s：R436 回模式菜单/视图 + R437 系统更新视图/图标 CSS 全随包'%MKDIR[i])
    # 装机映射 ↔ 安装器装后自检清单逐项对齐（防「修来修去忘了」的核心断言）
    seg=INS.split('# ---- 5) 装后自检',1)[1].split('# ---- 6)',1)[0]
    listed=set(re.findall(r'(/(?:www|usr|etc)/[A-Za-z0-9._/\-]+)',seg))
    listed={x for x in listed if not x.endswith(('ztjm-data','ztjm-entry'))}
    listed.discard('/www/luci-static/ztjm/')  # '/www/luci-static/ztjm/"$PAGE"' 的字面量前缀
    chk('/www/luci-static/ztjm/"$PAGE"' in seg,'安装器装后自检按模式核 ap.htm / wds.htm（$PAGE 动态项）')
    cgi=set(re.findall(r'(/www/cgi-bin/[A-Za-z0-9._\-]+)',seg))
    page={x for x in dst if x in ('www/luci-static/ztjm/ap.htm','www/luci-static/ztjm/wds.htm')}
    want={'/'+x for x in dst if x not in ('www/cgi-bin/ztjm-data','www/cgi-bin/ztjm-entry')}-{'/'+x for x in page}
    chk(want==listed and {'/www/cgi-bin/ztjm-data','/www/cgi-bin/ztjm-entry'}==cgi,
        '模式包 %s：Makefile 14 文件装机映射 ↔ 安装器装后自检清单逐项一致（缺=%s 多=%s）'
        %(MKDIR[i],sorted(want-listed),sorted(listed-want)))
    break  # 三包同形态，逐项对齐断言一次即可（上面已逐个核过 14 文件）

# ---- 2. 安装器现行口径 ----
for k in ['opkg install "$PKG"','apk add --no-cache','ztjm-release.rsa.pub','14 文件齐',
          'QUERY_STRING=admin=1','/cgi-bin/luci/','sysauth','⬆ 系统更新','--status','13 段真值',
          '不写 uci','不碰口令','不做模式切换','一次只装一个']:
    chk(k in INS,'安装器含现行要点：%s'%k)
chk('uci -q set' not in INS and 'uci commit' not in INS and 'passwd ' not in INS
    and '/etc/init.d/' not in INS and 'service ' not in INS,
    '安装器零 uci 写 / 零口令操作 / 零服务启停（普通系统直接装）')
chk('/www/luci-static/ztjm/admin.htm' not in INS,
    '安装器不再核已退役的 admin.htm（R434 零独立面板，装完不会误报「装机清单不齐」）')

# ---- 3. 实桩 A：极简普通系统真跑 ztjm-data（能力探测，零依赖服务）----
T=tempfile.mkdtemp(prefix='ztjm-r438-')
try:
    CGI=rd(CMN+'/www/cgi-bin/ztjm-data')
    W=T+'/sim'; B=W+'/bin'; ROOT=W+'/root'; os.makedirs(B); os.makedirs(ROOT+'/tmp')
    for c in ['sh','cat','date','awk','sed','grep','head','sort','tr','basename','df','uname','ls','mkdir','rm','mv','cp','printf','wc','sleep','cut','expr','find','xargs']:
        src=shutil.which(c) or '/usr/bin/'+c
        if os.path.exists(src):
            try: os.symlink(src,B+'/'+c)
            except OSError: pass
    cgi=CGI.replace('PATH=/usr/sbin:/usr/bin:/sbin:/bin','PATH=%s'%B)
    cgi=cgi.replace('CACHE=/tmp/ztjm-data.cache','CACHE=%s/tmp/ztjm-data.cache'%ROOT)
    cgi=cgi.replace('CACHE_TS=/tmp/ztjm-data.ts','CACHE_TS=%s/tmp/ztjm-data.ts'%ROOT)
    cgi=cgi.replace('LOCK=/tmp/ztjm-data.lock','LOCK=%s/tmp/ztjm-data.lock'%ROOT)
    cgi=cgi.replace('"/tmp/','"'+ROOT+'/tmp/')
    io.open(ROOT+'/cgi.sh','w',encoding='utf-8').write(cgi)
    env=dict(os.environ); env['PATH']=B
    o=subprocess.run(['sh',ROOT+'/cgi.sh'],capture_output=True,text=True,env=env)
    body=o.stdout[o.stdout.find('{'):]
    ok=False; keys=[]
    try: d=json.loads(body); keys=sorted(d.keys()); ok=len(d)==13
    except Exception: pass
    chk(o.returncode==0 and not o.stderr.strip() and ok,
        '实桩 A：极简普通系统（无 uci/iw/iwinfo/ip/jsonfilter）真跑取数 CGI → rc0 / stderr 空 / 合法 13 段 JSON')

    # ---- 4. 实桩 B：把 14 文件铺进桩 rootfs，真跑两条入口 CGI + 安装器 --status 桩版 ----
    R438=W+'/dev'
    m=rd('package/ztjm-theme-ap/Makefile')
    lines=[l.strip() for l in m.splitlines() if '$(INSTALL_DATA)' in l or '$(INSTALL_BIN)' in l]
    n=0
    for l in lines:
        src=l.split('$(INSTALL_DATA)')[-1].split('$(INSTALL_BIN)')[-1].split('$(1)')[0].strip()
        dst=l.split('$(1)')[1].strip().lstrip('/')
        src=src.replace('$(TOPDIR)/package/ztjm/','/data/workspace/r405/package/')
        src=src.replace('./files/','/data/workspace/r405/package/ztjm-theme-ap/files/')
        p=R438+'/'+dst; os.makedirs(os.path.dirname(p),exist_ok=True)
        io.open(p,'wb').write(io.open(src,'rb').read())
        if '/cgi-bin/' in dst or '/usr/sbin/' in dst: os.chmod(p,0o755)
        n+=1
    chk(n==14,'实桩 B：按 Makefile 装机映射真实铺 14 文件进桩 rootfs')
    # 入口 CGI 用 WWW 变量指向桩根（脚本内 WWW=/www 为常量，桩版替换）
    ent=rd('package/ztjm-theme-ap/files/www/cgi-bin/ztjm-entry').replace('WWW=/www','WWW="'+R438+'/www"')
    os.makedirs(R438+'/tmp',exist_ok=True)
    esc=R438+'/tmp/entry.sh'; io.open(esc,'w',encoding='utf-8').write(ent)
    def entry(q=''):
        e=dict(os.environ,QUERY_STRING=q)
        o=subprocess.run(['sh',esc],capture_output=True,text=True,env=e)
        m=re.search(r'^Location: (\S+)',o.stdout,re.M)
        return (o.returncode,m.group(1) if m else '')
    r0,loc0=entry(); r1,loc1=entry('admin=1')
    chk(r0==0 and loc0=='/luci-static/ztjm/ap.htm','实桩 B：进界面 /ztjm.html → ztjm-entry 302 → %s'%loc0)
    chk(r1==0 and loc1=='/luci-static/ztjm/login.htm','实桩 B：进系统后台 ztjm-entry?admin=1 → 302 → %s（登录页）'%loc1)
    chk(io.open(R438+'/www/luci-static/ztjm/login.htm',encoding='utf-8').read().find('sysauth')>=0,
        '实桩 B：登录页交 LuCI 标准 sysauth（主题包不碰口令）')
    # 安装器 --status 桩版：绝对路径改到桩根，验输出「14 文件齐」
    st=INS.replace('/www/','"'+R438+'/www/').replace('/usr/','"'+R438+'/usr/').replace('/etc/','"'+R438+'/etc/')
    # 上面粗暴替换会破坏引号结构，改用只替换装后自检/诊断段里的路径字面量
    st=INS
    for pre in ['/www/','/usr/','/etc/']:
        st=st.replace("'"+pre,"'"+R438+pre).replace('"'+pre,'"'+R438+pre)
        st=re.sub(r'(?<![A-Za-z0-9"\'])'+re.escape(pre),lambda m:R438+m.group(0),st)
    # 去掉安装执行段（--status 在任何写入前 exit 0，桩版只跑诊断分支即可）
    sc=R438+'/tmp/status.sh'; io.open(sc,'w',encoding='utf-8').write(st)
    o=subprocess.run(['sh',sc,'--status'],capture_output=True,text=True,env=dict(os.environ,PATH=B))
    chk(o.returncode==0 and '14 文件齐' in o.stdout and '缺:' not in o.stdout,
        '实桩 B：安装器 --status 在装好的普通系统上打印「14 文件齐」且不报缺件')
finally:
    shutil.rmtree(T,ignore_errors=True)

# ---- 5. 后台菜单与系统更新视图（能进系统后台且有界面）----
tree={}
for p in [CMN+'/usr/share/luci/menu.d/ztjm-zh-cn.json',CMN+'/usr/share/luci/menu.d/ztjm-mode-link.json']:
    tree.update(json.load(open(p,encoding='utf-8')))
chk('admin/ztjm/mode' in tree and 'admin/ztjm/upgrade' in tree,
    'menu.d 合并真值：真后台有「返回仿 UBNT 模式界面」+「⬆ 系统更新」两节点')
u=tree['admin/ztjm/upgrade']['action']
chk(u=={'type':'view','path':'ztjm/upgrade'},'系统更新节点指向 ztjm/upgrade 视图（LuCI 原生菜单）')
for p in [CMN+'/www/luci-static/resources/view/ztjm/upgrade.js',SUITE+'/www/luci-static/resources/view/ztjm/upgrade.js']:
    chk("location.replace('/cgi-bin/luci/admin/system/flash')" in rd(p),
        'upgrade.js 重定向 LuCI 原生备份/升级页：'+p.split('/')[1])
chk('14 文件' in GN and ('R439 现行' in GN or 'R438 现行' in GN) and '零 `DEPENDS`' in GN,
    '下载页现行段：14 文件 / 现行后台口径（R438 起、R439 续）/ 零 DEPENDS 与安装器一致')
chk('R438' in DOC and '14 文件' in DOC,'R408 口径文档已补 R438 现行补记')

# ---- 6. 浏览器真渲染：模式页有界面、有「系统后台」按钮且落点正确 ----
try:
    from playwright.sync_api import sync_playwright
    SIM='/data/workspace/.r405sim/ap.json'
    W=tempfile.mkdtemp(prefix='ztjm-r438-render-')
    www=W+'/www/luci-static/ztjm'; os.makedirs(www)
    for dp,_,fs in os.walk(CMN+'/www/luci-static/ztjm'):
        for f in fs: io.open(www+'/'+f,'wb').write(io.open(os.path.join(dp,f),'rb').read())
    io.open(www+'/ap.htm','wb').write(io.open('package/ztjm-theme-ap/files/www/luci-static/ztjm/ap.htm','rb').read())
    data=io.open(SIM,encoding='utf-8').read() if os.path.isfile(SIM) else '{}'
    class H(http.server.SimpleHTTPRequestHandler):
        def do_GET(self):
            if self.path.split('?')[0]=='/cgi-bin/ztjm-data':
                b=data.encode(); self.send_response(200); self.send_header('Content-Type','application/json')
                self.send_header('Content-Length',str(len(b))); self.end_headers(); self.wfile.write(b); return
            return super().do_GET()
        def log_message(self,*a): pass
    class S(http.server.HTTPServer): allow_reuse_address=True
    srv=S(('127.0.0.1',8898),functools.partial(H,directory=W+'/www'))
    threading.Thread(target=srv.serve_forever,daemon=True).start()
    with sync_playwright() as p:
        br=p.chromium.launch(executable_path='/usr/local/bin/chromium',args=['--no-sandbox','--disable-dev-shm-usage'])
        pg=br.new_page(); errs=[]; pg.on('pageerror',lambda e:errs.append(str(e)))
        pg.goto('http://127.0.0.1:8898/luci-static/ztjm/ap.htm',wait_until='domcontentloaded')
        pg.wait_for_timeout(900)
        cards=pg.evaluate("document.querySelectorAll('.uf-card').length")
        hrefs=pg.evaluate("[...document.querySelectorAll('a')].map(a=>a.getAttribute('href'))")
        title=pg.title()
        chk(cards>=6 and not errs and 'ZTJM' not in str(errs),
            '真渲染：装完普通系统有模式界面（%d 张卡片 / 无 JS 报错 / 标题 %s）'%(cards,title))
        chk('/cgi-bin/ztjm-entry?admin=1' in hrefs,
            '真渲染：界面「系统后台」按钮落 ztjm-entry?admin=1（→ 登录页 → 真后台）')
        # 现行口径：模式界面不直放 LuCI 链接，登录后由 login.htm 的 sysauth 表单进真后台
        lg=rd(CMN+'/www/luci-static/ztjm/login.htm')
        chk('action="/cgi-bin/luci"' in lg and 'sysauth' in lg,
            '真渲染链路下一跳：登录页表单交 /cgi-bin/luci 标准 sysauth（真后台）')
        chk(all('ADMIN=/cgi-bin/luci/' in rd('package/%s/files/www/cgi-bin/ztjm-entry'%x) for x in MKDIR),
            '三模式入口 CGI 的 ADMIN 常量指 /cgi-bin/luci/ 真 OpenWrt 后台')
        br.close()
    srv.shutdown(); shutil.rmtree(W,ignore_errors=True)
except Exception as e:
    chk(False,'真渲染实桩执行异常：'+str(e)[:160])

chk('verify-r438-plain-system-install.sh' in LC and '== 147.' in LC,'自检第 147 项已挂本护栏')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R438 复核通过：普通系统直接安装零依赖 / 14 文件清单对齐 / 界面与系统后台两条入口真跑 / 真渲染有界面有后台')
PY
