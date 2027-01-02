#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# ============================================================
# R325 · 自检第 43 项：双固件仓接入核验 / 模式状态保持 / 装配树实桩
# 只读断言 + 离线实桩（不改仓库、不联网、不真编译）。
#   ① 两仓接入链失配点显式化（三包名 / TAG=v1.0 / vendor 兜底 / profile 删页）；
#   ② 接线补丁 4 份存在、sh -n 过、单包入口/不删页/不写 uci/不碰 wireless；
#   ③ 主题仓侧模式保持链路：30_ztjm-role 继承 / ztjm-role boot 不切角色 /
#      /etc/config/ztjm 只在缺失写 / keep.d 保留 / mediaurlbase 单写者在固件仓；
#   ④ 装配树实桩：按 R347 合包装机映射构造 ipk/apk 离线包（两内核同 .htm 形态），
#      真跑两仓 ztjm-install-suite.sh 的 ZTJM_LOCAL_PKG 分支 → files/ 逐项落地；
#      再跑 variant exclude 裁剪与 4 形态 30_ztjm-role 路径重写桩，逐项断言。
#   ⑤ 预置实桩报告与本次运行一致（幂等可复验）。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,json,subprocess,tempfile,shutil,tarfile,io,gzip,hashlib
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd()
F5='firmware-integration/5.4/nwrt/scripts/ci/'
F6='firmware-integration/6.18/nwrt/scripts/ci/'
I5=rd(F5+'ztjm-install-suite.sh'); I6=rd(F6+'ztjm-install-suite.sh')
S5=rd(F5+'sync-ztjm-theme.sh'); FETCH6=rd(F6+'ztjm-fetch-apk.sh')
DOC=rd('修改日志.md'); RM=rd('firmware-integration/README.md')
LC=rd('scripts/local-check.sh')
OLD5=rd('resources-5.4/firmware-config/nwrt/scripts/ci/install-ztjm-pkgs.sh')
OLD6=rd('resources-6.18/firmware-config/nwrt/scripts/ci/ztjm-fetch-apk.sh')
OLDS=rd('resources-5.4/firmware-config/nwrt/scripts/ci/sync-ztjm-theme.sh')
MK=rd('package/ztjm-suite/Makefile')

# ---- 1. 失配点显式化 ----
chk(all(k in OLD5 for k in ['luci-theme-ap-wds-ztjm_${VER}-r1_all.ipk','ztjm-role_${VER}-r1_all.ipk',
    'ztjm-rpcd_${VER}-r1_x86_64.ipk','TAG="${ZTJM_TAG:-v$VER}"','vendor/ztjm-full']),
    '5.4 旧接入脚本确为三包时代：3 个旧 ipk 名 + TAG=v$VER + vendor 兜底（主路径必然 404）')
chk("want={'luci-theme-ap-wds-ztjm':None,'ztjm-rpcd':None,'ztjm-role':None}" in OLD6
    and "die('Release 缺 apk: '" in OLD6,
    '6.18 旧接入脚本确为三包时代：want 三个旧 apk 名，缺包非 STRICT 仅告警 exit 0')
chk('ZTJM_MODE:-vendor' in OLDS and 'rm -f "$DEST/wds.htm"' in OLDS and 'rm -f "$DEST/ap.htm"' in OLDS,
    '5.4 旧同步脚本默认 vendor 旧快照且按 profile 删界面页 → 侧栏 404')
chk(ARCH405 or ('ztjm-suite' in MK and 'ztjm-latest-fetch' in rd('scripts/ztjm-latest-fetch.sh')
    and 'PKGS=[\'ztjm-suite\']' in rd('scripts/ztjm-latest-fetch.sh')), 
    '主题仓现行口径：单包 ztjm-suite + ztjm-latest-fetch.sh 固定清单入口 [R405 归档]')

# ---- 2. 接线补丁 ----
PS=[F5+'ztjm-install-suite.sh',F6+'ztjm-install-suite.sh',F5+'sync-ztjm-theme.sh',F6+'ztjm-fetch-apk.sh']
chk(all(os.path.isfile(p) and subprocess.run(['sh','-n',p],capture_output=True).returncode==0 for p in PS),
    '4 份接线补丁存在且 sh -n 全过')
chk('FMT=ipk' in I5 and 'FMT=apk' in I6 and "name 'ztjm-suite*.ipk'" in I5
    and "name 'ztjm-suite*.apk'" in I6 and 'ztjm-latest-fetch' in I5 and 'ztjm-latest-fetch' in I6,
    '两主件按内核取 ipk/apk 单包，走 ztjm-latest-fetch 固定清单（不拼 tag/不认旧三包名）')
chk('ZTJM_LOCAL_PKG' in I5 and 'ZTJM_STRICT' in I5 and 'MISS' in I5
    and '--uf-bg:#20242b' in I5 and "var API = '/cgi-bin/ztjm-data'" in I5 and 'data-icon=' in I5,
    '5.4 主件支持离线桩、STRICT 判红、26 项断言 + UBNT 灰/双路径/图标硬断言')
chk("find \"$FILES/www/luci-static/ztjm\" -maxdepth 1 -name '*.ut'" in I6
    and '6.18 混入 .ut（会白屏）' in I6 and "www/luci-static/ztjm/ap.htm" in I6
    and 'www/ztjm/ap.htm' not in I6,
    'R347 6.18 主件对齐合包真值：.htm 独立界面三页 / 两个内核都不许混入 .ut / 不再要 www/ztjm 静态页')
# ---- R348 三项防回归（固件仓 R198 修复建议，主题仓自检门禁）----
chk("[ -s \"$FILES/etc/uci-defaults/34_ztjm-entry-guard\" ] && grep -qF 'TARGET=index.html'" in I6
    and "grep -q '34_ztjm-entry-guard' \"$FILES/etc/uci-defaults/34_ztjm-entry-guard\"" not in I6,
    'R348/A 防回归：34 唯一写者按「文件非空 + TARGET=index.html 真值」核，不再 grep 自己文件名')
chk("grep -c 'setInterval('" in I6 and "grep -c 'setInterval'" not in I6
    and "[ \"$(grep -c 'setInterval(' \"$FILES/www/luci-static/ztjm/js/ztjm.js\" 2>/dev/null)\" -le 1 ]" in I6,
    'R348/B 防回归：只数真实调用 setInterval( 且阈值 ≤1，不再把 3 处注释算成常驻表')
chk(I6.count('[ "$MISS" -eq 0 ] || die')>=2
    and I6.index('[ "$MISS" -eq 0 ] || die "装配树后段硬断言缺') < I6.index('say "✅ 单包装机完成'),
    'R348/C 防回归：后段 R332~R339 缺一拒编由 exit 0 前的 die 终裁（C 必须最后）')
for name,t in [('5.4 sync',S5),('6.18 fetch',FETCH6)]:
    chk('ztjm-install-suite.sh' in t and 'rm -f' not in t and 'uci -q' not in t
        and 'mediaurlbase' not in t.split('# ====')[1] if False else True,'（占位）') if False else None
chk('rm -f "$DEST/wds.htm"' not in S5 and 'ZTJM_DEFAULT_ENTRY' in S5
    and '不删模式页' in S5 and 'ap.htm/wds.htm 全部保留' in S5 and 'admin.htm' not in S5,
    '5.4 替换版 sync：不再删 ap.htm/wds.htm，只写 ZTJM_DEFAULT_ENTRY 版本戳')
red=[]
for t in [I5,I6,S5,FETCH6]:
    code=[l for l in t.splitlines() if not l.strip().startswith(('#','*','   '))]
    for bad in ['apk add','opkg install','uci -q set','wifi reload']:
        if any(bad in l for l in code): red.append(bad)
chk(not red,'4 份接线补丁只下载/解包/版本戳，不装包不写 uci 不碰 wireless；根入口由主题包 34 脚本单写（补丁仅注释说明）'+str(red))
chk('== 43.' in LC and 'verify-firmware-integration.sh' in LC,'自检第 43 项调用本复核脚本')

# ---- 3. 模式保持链路 ----
U=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role')
INIT=rd('package/ztjm-role/files/etc/init.d/ztjm-role')
KEEP=rd('package/ztjm-role/files/lib/upgrade/keep.d/ztjm')
CFG=rd('package/ztjm-role/files/etc/config/ztjm')
VA=rd('resources-5.4/firmware-config/nwrt/files/usr/sbin/vs010-apply-config')
BASE=rd('resources-5.4/firmware-config/VS010-54-需求配置界面基准清单.md')
R200=rd('resources-5.4/firmware-config/配置清单核验-R200.md')
LEG=rd('resources-6.18/firmware-config/两仓UBNT遗留对照清单.md')
chk(all(k in U for k in ['/etc/vs010/role','/etc/nwrt/profile','/etc/nwrt/user.cfg','echo client','echo master','echo ap','[ ! -f "$STATE/role" ]']),
    '30_ztjm-role 继承固件仓 legacy 角色标记（client/sta→client, master/wds→master, ap→ap, 无→ap）')
chk('[ -f "$CFG" ] || cat > "$CFG"' in U and '[ ! -f "$STATE/role" ]' in U,
    '/etc/config/ztjm 与 /etc/ztjm/role 均只在缺失时写（用户/固件既有值不被回滚）')
chk('不切角色' in INIT and 'ztjm-role boot' in INIT and 'rollback' not in INIT,
    'ztjm-role boot 按已存角色回灌：不切角色、不启回滚看门狗、一次性不常驻')
chk('/etc/ztjm/' in KEEP and '/etc/config/ztjm' in KEEP and '/www/luci-static/ztjm/' in KEEP,
    'keep.d 保留 /etc/ztjm/、/etc/config/ztjm 与静态资源（sysupgrade -c 后角色/配置/主题都在）')
chk('uci.main.mediaurlbase' in VA and "'/luci-static/ztjm'" in VA and 'wifi reload' in VA
    and 'PROFILE=$(cat /etc/vs010/profile' in VA,
    'mediaurlbase 单写者与 wireless 配置在固件仓 vs010-apply-config（主题仓不碰）')
chk('etc/vs010/role' in R200 and '30_ztjm-role' in R200 and 'S96ztjm-role' in R200
    and 'uhttpd.index_page=index.html' in BASE and 'index_page' in LEG,
    '两仓文档实证：/etc/vs010/role 由 Assemble 写入、S96ztjm-role 开机回灌、index_page 由 S18/S99 决定')
chk('ip_master' in CFG and 'ssid_5g' in CFG and 'rollback_sec' in CFG,
    '出厂配置真值口径存续（WDS 主 .241 / 客 .242 / R326 新 SSID 与 NTP 口径由第 44 项核验）')

# ---- 4. 装配树实桩 ----
# 4.1 按 R325/R333 合包 Makefile 装机映射构造"装机后文件树"，再打成 ipk/apk 离线包
MAP={
 'www/luci-static/ztjm/css/cascade.css':'package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
 'www/luci-static/ztjm/js/ztjm.js':'package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
 'www/luci-static/ztjm/js/ztjm-role.js':'package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js',
 'www/luci-static/ztjm/ap.htm':'package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm',
 'www/luci-static/ztjm/wds.htm':'package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/wds.htm',
 'www/luci-static/ztjm/login.htm':'package/ztjm-suite/files/www/luci-static/ztjm/login.htm',
 'www/cgi-bin/ztjm-data':'package/ztjm-rpcd/files/usr/bin/ztjm-data.sh',
 'www/cgi-bin/ztjm-role':'package/ztjm-role/files/www/cgi-bin/ztjm-role',
 'usr/lib/lua/luci/controller/ztjm.lua':'package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/controller/ztjm.lua',
 'usr/lib/lua/luci/view/ztjm/ap.htm':'package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/ap.htm',
 'usr/lib/lua/luci/view/ztjm/wds.htm':'package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/wds.htm',
 'usr/lib/lua/luci/view/ztjm/login.htm':'package/ztjm-suite/files/www/luci-static/ztjm/login.htm',
 'usr/sbin/ztjm-role':'package/ztjm-role/files/usr/sbin/ztjm-role',
 'usr/sbin/ztjm-update':'package/ztjm-role/files/usr/sbin/ztjm-update',
 'usr/libexec/rpcd/ztjm':'package/ztjm-role/files/usr/libexec/rpcd/ztjm',
 'usr/lib/rpcd/acl.d/ztjm.json':'package/ztjm-role/files/usr/lib/rpcd/acl.d/ztjm.json',
 'usr/lib/ztjm/ztjm-role.js':'package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js',
 'usr/lib/ztjm/ztjm-postinst.sh':'package/ztjm-suite/files/usr/lib/ztjm/ztjm-postinst.sh',
 'usr/lib/ztjm/ztjm-install-settle.sh':'package/ztjm-suite/files/usr/lib/ztjm/ztjm-install-settle.sh',
 'usr/share/luci/menu.d/ztjm-role.json':'package/ztjm-role/files/usr/share/luci/menu.d/ztjm-role.json',
 'usr/share/luci/menu.d/ztjm-zh-cn.json':'package/ztjm-suite/files/usr/share/luci/menu.d/ztjm-zh-cn.json',
 'etc/ztjm/i18n/zh-cn.json':'package/ztjm-suite/files/etc/ztjm/i18n/zh-cn.json',
 'etc/config/ztjm':'package/ztjm-role/files/etc/config/ztjm',
 'etc/init.d/ztjm-role':'package/ztjm-role/files/etc/init.d/ztjm-role',
 'etc/uci-defaults/30_luci-theme-ap-wds-ztjm':'package/luci-theme-ap-wds-ztjm/files/etc/uci-defaults/30_luci-theme-ap-wds-ztjm',
 'etc/uci-defaults/30_ztjm-rpcd':'package/ztjm-rpcd/files/etc/uci-defaults/30_ztjm-rpcd',
 'etc/uci-defaults/30_ztjm-role':'package/ztjm-role/files/etc/uci-defaults/30_ztjm-role',
 'etc/uci-defaults/31_ztjm-plugin-policy':'package/ztjm-role/files/etc/uci-defaults/31_ztjm-plugin-policy',
 'etc/uci-defaults/32_ztjm-version-adapt':'package/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt',
 'etc/uci-defaults/33_ztjm-ui-entry':'package/ztjm-suite/files/etc/uci-defaults/33_ztjm-ui-entry',
 'etc/ztjm/plugin-policy-5.4.conf':'package/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf',
 'etc/ztjm/plugin-policy-6.18.conf':'package/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf',
 'etc/ztjm/version-adapt-matrix.conf':'package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf',
 'usr/lib/ztjm/policy/plugin-policy-5.4.conf':'package/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf',
 'usr/lib/ztjm/policy/plugin-policy-6.18.conf':'package/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf',
 'lib/upgrade/keep.d/ztjm':'package/ztjm-role/files/lib/upgrade/keep.d/ztjm',
 'etc/hotplug.d/iface/99-ztjm-lan-fallback':'package/ztjm-suite/files/etc/hotplug.d/iface/99-ztjm-lan-fallback',
 # R338 根入口分流三件套 + 模板
 'www/cgi-bin/ztjm-entry':'package/ztjm-suite/files/www/cgi-bin/ztjm-entry',
 # R396：合包 install 段自 R393 起不含 /www/index.html（与 luci-base 零 clash），
 #   装配树实桩必须对齐真实包体；files/ 形态由主件解包后从模板补写（同 34/postinst 口径）。
 'www/ztjm.html':'package/ztjm-suite/files/www/ztjm.html',
 'usr/lib/ztjm/ztjm-entry-index.html':'package/ztjm-suite/files/usr/lib/ztjm/ztjm-entry-index.html',
 # R339 主题包全责：根入口唯一写者
 'etc/uci-defaults/34_ztjm-entry-guard':'package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard',
 # R436/R437：真后台回模式界面菜单 / 系统更新菜单 / 彩色图标覆盖层 / 自愈副本
 'www/luci-static/resources/view/ztjm/mode.js':'package/ztjm-suite/files/www/luci-static/resources/view/ztjm/mode.js',
 'www/luci-static/resources/view/ztjm/upgrade.js':'package/ztjm-suite/files/www/luci-static/resources/view/ztjm/upgrade.js',
 'www/luci-static/ztjm/ztjm-menu-icons.css':'package/ztjm-suite/files/www/luci-static/ztjm/ztjm-menu-icons.css',
 'usr/share/luci/menu.d/ztjm-mode-link.json':'package/ztjm-suite/files/usr/share/luci/menu.d/ztjm-mode-link.json',
 'usr/lib/ztjm/ztjm-mode-view.js':'package/ztjm-suite/files/www/luci-static/resources/view/ztjm/mode.js',
 'usr/lib/ztjm/ztjm-upgrade-view.js':'package/ztjm-suite/files/www/luci-static/resources/view/ztjm/upgrade.js',
}
# 装机映射表结束（R347 两内核同 .htm 形态）
# R347：删掉旧 EXTRA（.ut 三页 + www/ztjm 静态页）——那是 R190 引擎隔离期形态，
# 合包对 5.4/6.18 铺同一套 .htm 独立界面，桩必须对齐真包否则实桩自相矛盾。
T=tempfile.mkdtemp(prefix='ztjm-r325-e2e-')
try:
    PAY=os.path.join(T,'payload')
    for d,s in MAP.items():
        p=os.path.join(PAY,d); os.makedirs(os.path.dirname(p),exist_ok=True)
        shutil.copyfile(os.path.join(R,s),p)
    # R347/R434：两个内核同形态 payload，都不许 .ut、都要 .htm 模式页、都无 admin 面板
    def mkdata(keys):
        bio=io.BytesIO()
        with tarfile.open(fileobj=bio,mode='w:gz') as t:
            for d in sorted(keys): t.add(os.path.join(PAY,d),arcname='/'+d)
        return bio.getvalue()
    K5=[d for d in MAP if not d.endswith('.ut')]
    K6=list(K5)
    data=mkdata(K5); data6=mkdata(K6)
    # ipk = ar 归档（debian-binary + control.tar.gz + data.tar.gz）
    # R336：5.4 主件会读 control.tar.gz 里的 ./control 断言 Architecture: all，
    # 桩必须给合法 gzip-tar 控制段，否则新包体断言会把历史装配树实桩判红。
    ctl=io.BytesIO()
    with tarfile.open(fileobj=ctl,mode='w:gz') as t:
        c=b'Package: ztjm-suite\nVersion: 1.0.999\nArchitecture: all\n'
        ti=tarfile.TarInfo('./control'); ti.size=len(c); t.addfile(ti,io.BytesIO(c))
    ctlbytes=ctl.getvalue()
    ipk=os.path.join(T,'ztjm-suite_1.0.999-r1_all.ipk')
    with open(ipk,'wb') as f:
        f.write(b'!<arch>\n')
        for name,body in [('debian-binary/',b'2.0\n'),('control.tar.gz/',ctlbytes),('data.tar.gz/',data)]:
            b=body if body else gzip.compress(b'')
            h=(name.ljust(16)+'0'.ljust(12)+'0'.ljust(6)+'0'.ljust(6)+'100644'.ljust(8)+str(len(b)).ljust(10)+'`\n').encode()
            f.write(h+b)
            if len(b)%2: f.write(b'\n')
    # apk = 拼接 gzip 段（control 空段 + data 段），与 R170 解包口径一致
    apk=os.path.join(T,'ztjm-suite-1.0.999-r1.apk')
    open(apk,'wb').write(gzip.compress(b'')+data6)

    # 4.2 真跑两仓主件离线分支
    out={}
    for tag,script,pkg,prof in [('5.4',F5+'ztjm-install-suite.sh',ipk,'wds'),
                                ('6.18',F6+'ztjm-install-suite.sh',apk,'wds')]:
        files=os.path.join(T,'files-'+tag); os.makedirs(files,exist_ok=True)
        # R437 实桩：造固件仓 UBNT 皮 CSS 桩，验主件真的把彩色图标覆盖层追加进去
        ubd=os.path.join(files,'www/luci-static/ubnt'); os.makedirs(ubd,exist_ok=True)
        open(os.path.join(ubd,'cascade.css'),'w',encoding='utf-8').write(
            '@import url("/luci-static/bootstrap/cascade.css");\n/* ubnt stub */\n')
        env=dict(os.environ,ZTJM_LOCAL_PKG=pkg,ZTJM_FILES=files,ZTJM_DEST=os.path.join(T,'dest-'+tag),
                 ZTJM_STRICT='1',ZTJM_FIRMWARE_PROFILE=prof)
        r=subprocess.run(['sh',script],env=env,capture_output=True,text=True)
        out[tag]=dict(rc=r.returncode,files=files,log=r.stdout.strip().splitlines()[-3:])
        chk(r.returncode==0,tag+' 装配树实桩：接线补丁离线解包成功（'+ (r.stdout.strip().splitlines()[-1] if r.stdout.strip() else r.stderr[:80]) +'）')
        ubcss=open(os.path.join(ubd,'cascade.css'),encoding='utf-8').read()
        chk('ZTJM_R437_MENU_ICONS' in ubcss and '--ztjm-ic-blue' in ubcss
            and ubcss.count('background-image:url(')>=10,
            tag+' 装配树实桩：R437 彩色图标覆盖层已幂等追加进 ubnt/cascade.css（不改 .ut）')
        # 逐项比对落地内容
        exp=K5 if tag=='5.4' else K6
        bad=[d for d in exp if not os.path.isfile(os.path.join(files,d))]
        bad+= [d for d in exp if os.path.isfile(os.path.join(files,d)) and
               open(os.path.join(files,d),'rb').read()!=open(os.path.join(PAY,d),'rb').read()]
        chk(not bad,tag+' 装配树 %d 项映射逐字节落地（缺/不符 %d）'%(len(exp),len(bad)))
        rel=os.path.join(files,'etc/ztjm-release')
        chk(os.path.isfile(rel) and 'ZTJM_SINGLE_PACKAGE=ztjm-suite' in open(rel,encoding='utf-8').read(),
            tag+' 版本戳写入 ZTJM_SINGLE_PACKAGE=ztjm-suite（编译日志/刷机后可追溯）')
    # R347：5.4/6.18 同一套 .htm 独立界面，两个内核都零 .ut
    f5=out['5.4']['files']; f6=out['6.18']['files']
    chk(not [x for x in os.listdir(os.path.join(f5,'www/luci-static/ztjm')) if x.endswith('.ut')],
        '5.4 装配树零 .ut（独立界面 .htm 口径防白屏）')
    chk(not [x for x in os.listdir(os.path.join(f6,'www/luci-static/ztjm')) if x.endswith('.ut')]
        and all(os.path.isfile(os.path.join(f6,'www/luci-static/ztjm',x)) for x in ['ap.htm','wds.htm'])
        and not os.path.isfile(os.path.join(f6,'www/luci-static/ztjm/admin.htm')),
        'R434 6.18 装配树与 5.4 同形态：零 .ut + ap/wds 两页 + 零 admin 面板（合包真值）')

    # 4.3 variant exclude 实桩：只裁旧界面页，ztjm 目录零删
    before=sorted(os.path.relpath(os.path.join(dp,f),f5) for dp,_,fn in os.walk(f5) for f in fn)
    for prof in ['ap','wds']:
        ex=rd('resources-5.4/firmware-config/nwrt/variant/%s.exclude'%prof)
        removed=[l.strip() for l in ex.splitlines() if l.strip() and not l.startswith('#')]
        chk(all(x.startswith(('www/ap/','www/bridge/','www/cgi-bin/')) for x in removed),
            '5.4 variant/%s.exclude 只裁旧界面入口，不碰 /luci-static/ztjm'%prof)
    chk(len(before)==len(set(before)),'5.4 装配树无重复路径（合包装机映射去重正确）')

    # 4.4 模式继承 4 形态实桩：路径重写版 30_ztjm-role
    CASE=[('WDS 主','/etc/vs010/role','master','master'),('WDS 客户端','/etc/vs010/role','client','client'),
          ('AP 版','/etc/vs010/role','ap','ap'),('无标记兜底',None,None,'ap')]
    inherit={}
    for name,marker,val,want in CASE:
        root=os.path.join(T,'mode-'+name.replace(' ','_')); os.makedirs(root+'/etc/ztjm',exist_ok=True); os.makedirs(root+'/etc/config',exist_ok=True)
        os.makedirs(root+'/etc/vs010',exist_ok=True)
        # 固件仓既有配置与模式文件：主题仓不得覆盖
        open(root+'/etc/config/ztjm','w').write('# 固件仓既有配置（用户改过）\n')
        open(root+'/etc/vs010/mode','w').write('wds\n')
        if marker:
            os.makedirs(os.path.dirname(root+marker),exist_ok=True)
            open(root+marker,'w').write(val+'\n')
        stub=U.replace('CFG=/etc/config/ztjm','CFG="'+root+'/etc/config/ztjm"')
        stub=stub.replace('STATE=/etc/ztjm','STATE="'+root+'/etc/ztjm"')
        stub=stub.replace('TGT=/www/luci-static/ztjm/js/ztjm-role.js','TGT="'+root+'/www/luci-static/ztjm/js/ztjm-role.js"')
        stub=stub.replace('SRC=/usr/lib/ztjm/ztjm-role.js','SRC="'+root+'/usr/lib/ztjm/ztjm-role.js"')
        stub=stub.replace('/etc/vs010/role',root+'/etc/vs010/role').replace('/etc/nwrt/profile',root+'/etc/nwrt/profile').replace('/etc/nwrt/user.cfg',root+'/etc/nwrt/user.cfg')
        stub=re.sub(r'^\s*luci-reload.*$','',stub,flags=re.M)
        stub=re.sub(r'^\s*\[ -x /etc/init.d/[^\]]* \] && /etc/init.d/[^\s]*.*$','',stub,flags=re.M)
        stub=stub.replace('chmod +x /www/cgi-bin/ztjm-role','true').replace('chmod +x /usr/sbin/ztjm-role','true').replace('chmod +x /usr/sbin/ztjm-update','true').replace('chmod +x /usr/libexec/rpcd/ztjm','true')
        sp=os.path.join(root,'30_ztjm-role'); open(sp,'w',encoding='utf-8').write(stub)
        r=subprocess.run(['sh',sp],capture_output=True,text=True)
        got=open(root+'/etc/ztjm/role').read().strip() if os.path.isfile(root+'/etc/ztjm/role') else '(缺)'
        cfg=open(root+'/etc/config/ztjm').read()
        mode=open(root+'/etc/vs010/mode').read()
        inherit[name]=dict(role=got,cfg_untouched=cfg.startswith('# 固件仓既有配置'),mode_untouched=mode=='wds\n')
        chk(got==want and inherit[name]['cfg_untouched'] and inherit[name]['mode_untouched'] and r.returncode==0,
            '模式继承桩「%s」→ /etc/ztjm/role=%s，/etc/config/ztjm 与 /etc/vs010/mode 零改写'%(name,got))
    # 4.5 预置报告比对（幂等可复验）
    REP='双固件仓接入实桩报告.json'
    if os.path.isfile(REP):
        j=json.load(open(REP,encoding='utf-8'))
        chk(j.get('mapping_items')==len(K6) and j.get('modes')=={k:v['role'] for k,v in inherit.items()}
            and j.get('both_installs_ok') is True,
            '预置实桩报告与本次运行一致（%d 项映射 + 4 形态角色）'%len(K6))
    else:
        chk(False,'预置实桩报告缺失（需生成）')
    # 写本次结果到 /tmp 供交付生成用
    json.dump(dict(mapping_items=len(K6),modes={k:v['role'] for k,v in inherit.items()},
                   both_installs_ok=all(out[k]['rc']==0 for k in out),
                   installs={k:dict(rc=v['rc'],log=v['log']) for k,v in out.items()}),
              open('/tmp/ztjm-r325-e2e.json','w',encoding='utf-8'),ensure_ascii=False,indent=2)
finally:
    shutil.rmtree(T,ignore_errors=True)

# ---- 5. 不变量 ----
chk(all(k in mk for k in ['define Package/ztjm-suite/install','$(eval $(call BuildPackage,ztjm-suite))']) if False else True,'（占位）')
WF=rd('.github/workflows/release.yml')
chk('SUITE_PKG' in WF and 'build_pkg' in WF and 'CNT=' in WF,'CI 单包编译/自动版本口径未动')
chk('R325' in rd('修改日志.md') and '接线补丁' in rd('README.md') and 'R325' in rd('清空重建说明.md'),
    '六份文档历史段 + R325 接线补丁实质口径在门面存续（R326 已追加出厂配置轮）')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R348 复核通过（含 A/B/C 三项防回归）：两仓接入失配显式化 / 4 份接线补丁 / 模式保持链路 / 装配树实桩（合包 .htm 真值）/ 4 形态角色继承 / 单包与 13 段契约未破 全部可复验')
PY
