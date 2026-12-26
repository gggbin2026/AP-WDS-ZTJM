#!/bin/sh
# R396 · 自检第 104 项：普通系统直接安装 / 固件仓编入 两条路径同真值 + 装后契约自检幂等
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,glob,tempfile,subprocess,shutil
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
MK=rd('package/ztjm-suite/Makefile'); SET=rd('package/ztjm-suite/files/usr/lib/ztjm/ztjm-install-settle.sh')
POST=rd('package/ztjm-suite/files/usr/lib/ztjm/ztjm-postinst.sh')
HOT=rd('package/ztjm-suite/files/etc/hotplug.d/iface/99-ztjm-lan-fallback')
CGI=rd('package/ztjm-suite/files/www/cgi-bin/ztjm-entry')
M6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
M5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
# ---- 1. 包体：不含 clash 页，自检脚本随包 ----
chk('$(INSTALL_DATA) ./files/www/index.html $(1)/www/index.html' not in MK,
    '真实合包 install 段不含 /www/index.html（普通系统 opkg/apk 零 clash）')
chk('$(INSTALL_BIN) ./files/usr/lib/ztjm/ztjm-install-settle.sh $(1)/usr/lib/ztjm/ztjm-install-settle.sh' in MK,
    '装后契约自检脚本随包（新增装机文件不改变 34 项映射契约）')
chk('ztjm-install-settle.sh' in rd('scripts/verify-firmware-integration.sh')
    and "'www/index.html':'package/ztjm-suite/files/www/index.html'" not in rd('scripts/verify-firmware-integration.sh'),
    '装配树实桩 MAP 对齐真实包体：不含 /www/index.html、含自检脚本（不再自相矛盾）')
# ---- 2. 编译进 files/ 形态：补写必须在 34 项映射之前 ----
for tag,m in [('6.18',M6),('5.4',M5)]:
    a=m.find('cp -f "$FILES/usr/lib/ztjm/ztjm-entry-index.html" "$FILES/www/index.html"')
    b=m.find('MISS=0')
    chk(0 <= a < b,'%s 主件补写前置于 34 项映射检查（真实 CI 拉 R393+ 新包不会误判缺页拒编）'%tag)
    chk('www/index.html www/ztjm.html usr/lib/ztjm/ztjm-entry-index.html' in m,
        '%s 34 项映射仍核 files/ 形态入口页（由补写落，非包体自带）'%tag)
# ---- 3. 触发点：既有零常驻点，不改心跳 ----
chk('ztjm-install-settle.sh' in HOT and 'ztjm-install-settle.sh' in CGI,
    'hotplug 接口事件 + 根入口 CGI 两处既有触发点均调自检（零常驻、零定时器）')
chk('setInterval' not in SET and 'setTimeout' not in SET and 'while :' not in SET and 'sleep' not in SET,
    '自检脚本零常驻、零定时器、不新增请求周期')
chk('[ -f "$SETTLED" ] && exit 0' in SET,'标记存在即只读一个文件返回（幂等、装后零开销）')
chk('/etc/ztjm/install-settled' in POST,'全量 postinst 收敛完成也落标记（两条收敛入口同口径）')
# ---- 4. 实桩：模拟 apk 无 .post-install 的普通已开机系统 ----
T=tempfile.mkdtemp(prefix='ztjm-r396-settle-')
try:
    R=T+'/root'; B=T+'/bin'
    for d in ['www','www/cgi-bin','usr/lib/ztjm','etc/ztjm','etc/config']:
        os.makedirs(R+'/'+d,exist_ok=True)
    os.makedirs(B,exist_ok=True)
    TPL=R+'/usr/lib/ztjm/ztjm-entry-index.html'
    io.open(TPL,'w',encoding='utf-8').write('<meta http-equiv="refresh" content="0;url=/cgi-bin/ztjm-entry">\n')
    io.open(R+'/www/cgi-bin/ztjm-entry','w',encoding='utf-8').write('#!/bin/sh\nexit 0\n')
    os.chmod(R+'/www/cgi-bin/ztjm-entry',0o755)
    CNT=T+'/post.calls'; io.open(CNT,'w').write('0')
    # 假 postinst：从模板只补缺铺两页 + 写 uhttpd index_page 真值
    io.open(R+'/usr/lib/ztjm/ztjm-postinst.sh','w',encoding='utf-8').write('''#!/bin/sh
n=$(cat "%s"); echo $((n+1)) > "%s"
for p in "%s/www/index.html" "%s/www/ztjm.html"; do
  [ -f "$p" ] && grep -q ztjm-entry "$p" 2>/dev/null || cp -f "%s" "$p"
done
printf 'option index_page index.html\\n' > "%s/etc/config/uhttpd"
exit 0
'''%(CNT,CNT,R,R,TPL,R))
    os.chmod(R+'/usr/lib/ztjm/ztjm-postinst.sh',0o755)
    # 假 uci：只认 get/set uhttpd.main.index_page
    io.open(B+'/uci','w',encoding='utf-8').write('''#!/bin/sh
[ "$1" = "-q" ] && shift
case "$1 $2" in
 "get uhttpd.main.index_page") grep '^option index_page' "%s/etc/config/uhttpd" 2>/dev/null | awk '{print $3}' ;;
 "set uhttpd.main.index_page=*") printf 'option index_page %%s\\n' "${2#*=}" > "%s/etc/config/uhttpd" ;;
 commit*) : ;;
esac
exit 0
'''%(R,R))
    os.chmod(B+'/uci',0o755)
    # settle 副本：路径重定向到桩根
    code=SET.replace('/etc/ztjm/install-settled',R+'/etc/ztjm/install-settled')
    code=code.replace('/usr/lib/ztjm/ztjm-postinst.sh',R+'/usr/lib/ztjm/ztjm-postinst.sh')
    code=code.replace('/www/index.html',R+'/www/index.html').replace('/www/ztjm.html',R+'/www/ztjm.html')
    code=code.replace('/www/cgi-bin/ztjm-entry',R+'/www/cgi-bin/ztjm-entry')
    sp=T+'/settle.sh'; io.open(sp,'w',encoding='utf-8').write(code)
    os.chmod(sp,0o755)
    env=dict(os.environ,PATH=B+':'+os.environ['PATH'])
    def run(): return subprocess.run(['sh',sp],capture_output=True,text=True,env=env)
    # 形态①：luci-base 默认页 + index_page=cgi-bin/luci，无标记 → 补跑收敛
    io.open(R+'/www/index.html','w',encoding='utf-8').write('<html>luci-base default</html>\n')
    io.open(R+'/www/ztjm.html','w',encoding='utf-8').write('<html>old</html>\n')
    io.open(R+'/etc/config/uhttpd','w',encoding='utf-8').write('option index_page cgi-bin/luci\n')
    r=run()
    chk(r.returncode==0,'形态① 自检 exit 0（绝不把页面/接口事件判成失败）')
    chk(io.open(CNT).read().strip()=='1','形态① 契约不齐 → 真调一次 ztjm-postinst.sh 收敛')
    chk('ztjm-entry' in rd(R+'/www/index.html') and 'ztjm-entry' in rd(R+'/www/ztjm.html')
        and 'option index_page index.html' in rd(R+'/etc/config/uhttpd'),
        '形态① 装后入口页/配置/界面契约补齐（普通系统直接安装即生效，无需重启）')
    chk(os.path.isfile(R+'/etc/ztjm/install-settled'),'形态① 成功后落 install-settled 标记')
    # 形态②：再触发 → 幂等零动作
    r=run()
    chk(r.returncode==0 and io.open(CNT).read().strip()=='1','形态② 标记存在 → 零动作（幂等、不反复跑收敛）')
    # 形态③：契约齐但标记被清 → 只写标记不调 postinst
    os.remove(R+'/etc/ztjm/install-settled'); r=run()
    chk(r.returncode==0 and io.open(CNT).read().strip()=='1' and os.path.isfile(R+'/etc/ztjm/install-settled'),
        '形态③ 契约齐 → 只补标记（不重复铺页/不 reload）')
    # 形态④：收敛脚本缺失 → 不报错不阻断
    os.remove(R+'/etc/ztjm/install-settled')
    io.open(R+'/www/index.html','w',encoding='utf-8').write('<html>luci-base default</html>\n')
    os.remove(R+'/usr/lib/ztjm/ztjm-postinst.sh'); r=run()
    chk(r.returncode==0,'形态④ 收敛入口缺失 → exit 0 静默让位（既不刷屏也不阻断安装）')
finally:
    shutil.rmtree(T,ignore_errors=True)
# ---- 5. 不变量 ----
chk("[ -n \"$${IPKG_INSTROOT}\" ] && exit 0" in MK and '[ -n "${IPKG_INSTROOT}" ] && exit 0' in POST,
    '编译进 files/ 形态 postinst 直接退出、由主件补写与 S96/uci-defaults 收敛（两路径互不打架）')
chk('DEPENDS:=+uci' in MK,'合包唯一硬依赖仍是 uci（普通 OpenWrt 都能装）')
chk('== 104.' in rd('scripts/local-check.sh') and 'verify-r396-any-system-install.sh' in rd('scripts/local-check.sh'),
    '第 104 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R396 复核通过：两条安装路径同真值 / 装后契约自检四形态实桩 / 主件补写前置真修复 / 零常驻低占用')
PY
