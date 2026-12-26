#!/bin/sh
# R393 · 自检第 101 项：装包零 clash / CN 国家码 / 上海时区 / 浏览器时间 / AP+MAC
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,glob,tempfile,subprocess,shutil
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
MK=rd('package/ztjm-suite/Makefile'); E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
C=rd('package/ztjm-role/files/www/cgi-bin/ztjm-role')
CFG=rd('package/ztjm-role/files/etc/config/ztjm'); D30=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role')
# ---- 1. 装包冲突根修 ----
chk('$(INSTALL_DATA) ./files/www/index.html $(1)/www/index.html' not in MK,
    '合包 install 段不含 /www/index.html（LuCI 界面 opkg install 零 clash）')
chk('$(INSTALL_DATA) ./files/usr/lib/ztjm/ztjm-entry-index.html' in MK and 'R393 根修' in MK,
    '入口页模板随包 + R393 口径注释在位')
for r in ('5.4','6.18'):
    p='firmware-integration/%s/nwrt/scripts/ci/ztjm-install-suite.sh'%r
    chk('cp -f "$FILES/usr/lib/ztjm/ztjm-entry-index.html" "$FILES/www/index.html"' in rd(p),
        '%s 主件解包后从模板补写 files/www/index.html（34 项映射不破）'%r)
    chk('hn="AP-$mid" ;;' in rd(p), '%s 主件 R384 主机名断言同步 AP+MAC'%r)
# 真跑零参数 opkg 桩（无 conf、无预置文件）
T=tempfile.mkdtemp(prefix='ztjm-r393-opkg-'); R=T+'/root'
os.makedirs(R+'/etc/opkg.conf.d'); os.makedirs(R+'/www'); os.makedirs(R+'/usr/lib/ztjm')
io.open(R+'/usr/lib/ztjm/ztjm-entry-index.html','w').write('<meta ztjm-entry>')
io.open(R+'/www/index.html','w').write('<html>luci-base default</html>')  # luci-base 已提供
pkg=T+'/opkg'
io.open(pkg,'w').write('''#!/bin/sh
# 模拟 opkg：包体装机清单里是否声明 /www/index.html
if grep -q '$(INSTALL_DATA) ./files/www/index.html' "%s"; then
  echo "check_data_file_clashes: /www/index.html already provided by luci-base" >&2; exit 1
fi
exit 0
'''%os.path.abspath('package/ztjm-suite/Makefile'))
os.chmod(pkg,0o755)
o=subprocess.run(['sh',pkg,'install','/tmp/upload.ipk'],capture_output=True,text=True)
chk(o.returncode==0 and 'check_data_file_clashes' not in o.stderr,
    '实桩：LuCI 上传安装零参数、零预置文件 exit 0（不再需 force_overwrite conf）')
shutil.rmtree(T,ignore_errors=True)
# ---- 2. 国家码 / 时区 ----
for p,s in (('/etc/config/ztjm',CFG),('30_ztjm-role',D30)):
    chk("option country 'CN'" in s and "option timezone 'Asia/Shanghai'" in s, '%s 出厂 country=CN / timezone=Asia/Shanghai'%p)
chk('R393 无线国家代码' in E and "gv country 'CN'" in E, '引擎按 iface→物理 radio 归一 country=CN（三模式共用 apply_radio_defaults）')
chk("gv timezone 'Asia/Shanghai'" in E and "system.@system[0].zonename" in E and "'CST-8'" in E,
    '引擎写 zonename=Asia/Shanghai + timezone=CST-8（LuCI 系统属性同款）')
# ---- 3. 浏览器时间同步 ----
chk('timesync' in C and 'date -s "@$_ep"' in C and 'time-browser-synced' in C and '/etc/init.d/sysntpd stop' in C,
    'CGI timesync：admin_gate + date -s 写系统时间 + 落标记 + 停 sysntpd')
chk('R393 浏览器时间已同步' in E, '引擎 set_ntp() 见标记本开机周期不重下发 NTP（.254 口径不变）')
JS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
    'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
chk(all('clockUserOverride' in rd(p) and 'bindTimeSync' in rd(p) and "clockUserOverride)" in rd(p) for p in JS),
    '3 份 JS：同步后 5s 轮询不再用设备 epoch 覆盖显示（含 6.18 资源树）')
ADM=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/admin.htm',
     'package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/admin.htm',
     'resources-5.4/resources/luci-static/ztjm/admin.htm',
     'resources-6.18/resources/luci-static/ztjm/admin.ut']
chk(all('btnSyncBrowserTime' in rd(p) for p in ADM), '4 份 admin 页均有「同步浏览器时间」按钮（5.4+6.18 同款）')
# ---- 4. AP+MAC ----
chk('hn="AP-$mid" ;;' in E, '引擎 set_hostname() AP 角色 = AP+MAC（多台不重名）')
chk('WDS-Z' in E and 'WDS-K' in E, 'WDS 主/客主机名仍按 5.4.213 备份真值')
# ---- 5. 不变量 ----
chk("option ntp '172.10.10.254'" in E+CFG, 'NTP .254 用户拍板口径未动')
chk('verify-r393-five-fixes.sh' in rd('scripts/local-check.sh') and '== 101.' in rd('scripts/local-check.sh'),
    '第 101 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R393 复核通过：装包零 clash（实桩）/ CN 国家码 / 上海时区 / 浏览器时间不回弹 / AP+MAC / 两仓资源树同款')
PY
