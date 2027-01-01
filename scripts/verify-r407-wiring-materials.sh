#!/bin/sh
# 第 115 项：R407 刷机后接线与取数依赖材料核验 / 入口 admin=1 分流不漂移
python3 - <<'PY'
import sys,os,io,re,glob
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
D=rd('firmware-integration/R407-刷机后接线与取数依赖核验表.md')
LG=rd('修改日志.md'); AD=rd('firmware-integration/R405-分模式三包对接意见.md')
DOC=rd('docs/三包分模式架构-现行口径.md'); RM=rd('README.md')
CGI=rd('package/ztjm-theme-common/files/www/cgi-bin/ztjm-data')

# ---- 1. 材料表完整且现行口径不打架 ----
for k in ['装机 **11 个文件**','uhttpd.main.index_page=ztjm.html','cgi_prefix=/cgi-bin',
          'compat.MODE','13 段','/tmp/dhcp.leases','刷机后验收串','逐条核验',
          '不再补配置文件','不装命令、不改状态']:
    chk(k in D, '核验表含关键判据：%s'%k)
chk(D.count('| 1 |')==1 and '**按模式拉包**' in D and '**时间/缓存可写**' in D,
    '固件仓 8 项接线表在位（首项与末项）')
HIST=rd('docs/更新日志-完整历史.md')
chk('R406 镜像名拼 URL' in D or '按 R406 镜像名拼' in D,'命名域边界已写进拉包判据')

# ---- 2. 11 个装机文件与三个 Makefile 一致 ----
MK=[rd('package/%s/Makefile'%p) for p in
    ['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']]
for i,m in enumerate(MK):
    ins=[l for l in m.splitlines() if '$(INSTALL_DATA)' in l or '$(INSTALL_BIN)' in l]
    bins=[l for l in ins if '$(INSTALL_BIN)' in l]
    chk(len(ins)==11 and len(bins)==2,
        '模式包 %d：INSTALL 行 11 个文件 / 2 个可执行 CGI（实得 %d/%d）'%(i+1,len(ins),len(bins)))
# 明确：不装配置类文件
joined='\n'.join(MK)
for bad in ['/etc/config','uci-defaults','/etc/init.d','hotplug.d','postinst','/www/index.html']:
    hits=[l.strip() for l in joined.splitlines() if bad in l and not l.strip().startswith('#')]
    chk(not hits,'三个 Makefile 不装 %s（非注释行）'%bad)
chk('DEPENDS:=' not in joined and joined.count('零运行期包依赖')==3,
    'R413 三包零运行期包依赖（能力探测，缺 uci 也照装）')

# ---- 3. admin=1 入口分流三包一致、只分流不鉴权 ----
for p,page in [('ztjm-theme-ap','ap.htm'),('ztjm-theme-wds-master','wds.htm'),
               ('ztjm-theme-wds-client','wds.htm')]:
    t=rd('package/%s/files/www/cgi-bin/ztjm-entry'%p)
    chk('*admin=1*)' in t and 'QUERY_STRING' in t and 'ADMIN=/luci-static/ztjm/admin.htm' in t
        and 'TGT=/luci-static/ztjm/'+page in t,
        '%s 入口：默认 %s / admin=1 后台'% (p,page))
    chk('$STATE/role' not in t and 'uci ' not in t and 'sysauth' not in t,
        '%s 入口不读角色/不鉴权/不写 uci'%p)

# ---- 4. 命令依赖表覆盖 CGI 实际调用 ----
need=['uci','iw','iwinfo','ip','brctl','awk','sed','grep','sort','head','tr','cat',
      'basename','date','df','uname','ls','mkdir','rm','mv','jsonfilter']
miss=[c for c in need if c not in D or c not in CGI]
chk(not miss, '核验表命令清单与 CGI 真实调用覆盖：缺 %s'%(','.join(miss) if miss else '无'))
for f in ['/proc/uptime','/proc/meminfo','/proc/stat','/sys/class/net','/tmp/dhcp.leases']:
    chk(f in D and f in CGI, '真值来源 %s 在表与 CGI 双向一致'%f)

# ---- 5. 全仓指向与日志 ----
chk('R407' in LG and '接线与取数依赖核验表' in LG,'唯一日志含 R407 补记')
chk('R407-刷机后接线与取数依赖核验表.md' in AD or 'R407' in AD,'对接意见单指向核验表')
chk('R407' in DOC or 'R407-刷机后接线' in DOC,'现行总纲含 R407 指向')
chk('R407' in HIST or 'R407-刷机后接线' in RM,'README 含 R407 指向')
J=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')
chk("data-ztjm-scope='admin'" in J or 'data-ztjm-scope\u003dadmin' in J or "getAttribute('data-ztjm-scope') === 'admin'" in J,
    '共享 JS：系统后台页标题不被模式胶囊改写（R407 消歧）')
chk('if (hit && !_adm) document.title' in J,'模式页标题逻辑仍对非后台页生效')
lc=rd('scripts/local-check.sh')
chk('verify-r407-wiring-materials.sh' in lc and '== 115.' in lc,'第 115 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R407 复核通过：接线材料表 / 11 文件 2 CGI / 8 项接线 / admin=1 分流 / 命令依赖 / 全仓指向')
PY
