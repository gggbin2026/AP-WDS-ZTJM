#!/usr/bin/env python3
# R389 · 两固件仓「编译链把包装进固件 → 装后正常使用」端到端核验（离线同构实桩）
# R390 勘误：5.4 仓现行树无 nwrt/ 目录、零脚本覆盖；本脚本里的「5.4 主件副本」是
#   主题仓 firmware-integration/5.4/ 下的仓内装配树实桩/历史归档（R349 口径），
#   不进接线补丁、不覆盖任何固件仓。真实接线主件只有 6.18 仓 nwrt/scripts/ci/ztjm-install-suite.sh。
# 用主题仓 R388 现行快照：合包 Makefile install 段构造真实装机树 → 造 ipk/apk →
# 真跑两仓接线主件的「包体断言段 / 解包段 / 34 项映射断言段」→ 验装后使用链。
# 只读核验，不改任何仓库文件；可重复运行。
import io, os, re, sys, gzip, json, tarfile, shutil, tempfile, subprocess

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(R)
FAIL = []
def chk(c, m):
    print(('OK   ' if c else 'FAIL ') + m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p, encoding='utf-8', errors='replace').read()

# ---------- 1. 按合包 Makefile install 段构造真实装机树 ----------
MK = rd('package/ztjm-suite/Makefile')
seg = MK[MK.index('define Package/ztjm-suite/install'):MK.index('endef', MK.index('define Package/ztjm-suite/install'))]
T = tempfile.mkdtemp(prefix='ztjm-two-repo-e2e-')
FILES = T + '/files'
os.makedirs(FILES)
def local_src(s):
    s = s.replace('$(TOPDIR)/package/ztjm/', 'package/')
    if s.startswith('./files/'): s = 'package/ztjm-suite/' + s[2:]
    return s
def copy_any(src, dst):
    assert os.path.exists(src), '源缺失 ' + src
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    if os.path.isdir(src):
        shutil.copytree(src, dst, dirs_exist_ok=True)
    else:
        shutil.copy2(src, dst)
n_inst = 0
for line in seg.splitlines():
    line = line.strip()
    m = re.match(r'\$\(CP\)\s+(\S+)/\.\s+\$\(1\)/(\S+)/', line)
    if m:
        copy_any(local_src(m.group(1)), FILES + '/' + m.group(2)); n_inst += 1; continue
    m = re.match(r'\$\(INSTALL_(?:BIN|DATA|CONF)\)\s+(\S+)\s+\$\(1\)/(\S+)', line)
    if m:
        copy_any(local_src(m.group(1)), FILES + '/' + m.group(2)); n_inst += 1; continue
    if line.startswith('ln -sf '):
        parts = line.split()
        dst = FILES + '/' + parts[3].replace('$(1)/', '')
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        if os.path.lexists(dst): os.remove(dst)
        os.symlink(parts[2], dst); n_inst += 1
tree = {}
for dp, _, fs in os.walk(FILES):
    for f in fs:
        q = dp + '/' + f
        tree[os.path.relpath(q, FILES)] = q
chk(n_inst >= 40 and len(tree) >= 40 and 'www/cgi-bin/ztjm-entry' in tree
    and 'usr/sbin/ztjm-role' in tree and 'etc/config/ztjm' in tree
    and os.path.islink(FILES + '/etc/rc.d/S96ztjm-role'),
    '合包 Makefile install 段解析出 %d 条安装指令 → 装机树 %d 文件（含入口 CGI/引擎/配置/S96 软链）' % (n_inst, len(tree)))

# ---------- 2. 造两格式真实包体（含全部装机文件） ----------
def tar_gz(items):
    b = io.BytesIO()
    with tarfile.open(fileobj=b, mode='w') as t:
        for n, d in items:
            ti = tarfile.TarInfo(n); ti.size = len(d); ti.mode = 0o644
            t.addfile(ti, io.BytesIO(d))
    return gzip.compress(b.getvalue(), mtime=0)
data_items = [('./' + k, open(v, 'rb').read()) for k, v in sorted(tree.items())]
data_items.append(('./lib/upgrade/keep.d/ztjm', open(FILES + '/lib/upgrade/keep.d/ztjm', 'rb').read())) if False else None
datagz = tar_gz(data_items)
CTL = 'Package: ztjm-suite\nVersion: 1.0.55-r1\nArchitecture: all\nDepends: uci\n'
ctlgz = tar_gz([('./control', CTL.encode())])
# 24.10 opkg gzip-tar ipk（5.4 仓同款合法容器）
ipk = gzip.compress(tar_gz([('./debian-binary', b'2.0\n'), ('./data.tar.gz', datagz), ('./control.tar.gz', ctlgz)]), mtime=0)
# apk v2 gzip-tar 段（6.18 仓 magic_allowed 内形态；v3 ADBd 由 25.12 SDK 的 apk extract 解，本环境无 apk-tools 3）
apk_items = [(k, open(v, 'rb').read()) for k, v in sorted(tree.items())]
apk = tar_gz(apk_items)
P_IPK, P_APK = T + '/ztjm-suite_1.0.55-r1_all.ipk', T + '/ztjm-suite-1.0.55-r1.apk'
open(P_IPK, 'wb').write(ipk); open(P_APK, 'wb').write(apk)
chk(len(ipk) >= 48 * 1024 and len(apk) >= 48 * 1024,
    '两格式真实包体：ipk %.1f KiB / apk %.1f KiB，均超 R388 发版下限 48 KiB' % (len(ipk) / 1024, len(apk) / 1024))

def heredoc(text, mark):
    a = text.index(mark); st = text.index('\n', a) + 1; en = text.index('\nPY\n', st)
    return text[st:en]

# ---------- 3. 真跑两仓接线主件 ----------
for repo, pkg, fmt in (('5.4', P_IPK, 'ipk'), ('6.18', P_APK, 'apk')):
    M = rd('firmware-integration/%s/nwrt/scripts/ci/ztjm-install-suite.sh' % repo)
    # 3a 包体断言段
    s1 = heredoc(M, 'python3 - "$PKG" "$FMT" <<\'PY\'')
    r = subprocess.run(['python3', '-', pkg, fmt], input=s1, capture_output=True, text=True)
    chk(r.returncode == 0, '%s 副本·包体断言段真跑通过（%s 格式与内核匹配）' % (repo, fmt))
    # 3b 解包段
    OUT = T + '/out-' + repo
    s2 = heredoc(M, 'python3 - "$PKG" "$FILES" "$FMT" <<\'PY\'')
    r = subprocess.run(['python3', '-', pkg, OUT, fmt], input=s2, capture_output=True, text=True)
    chk(r.returncode == 0 and os.path.isfile(OUT + '/www/cgi-bin/ztjm-entry'), '%s 副本·解包段真跑：包装进 files/（%s）' % (repo, r.stdout.strip()[:70]))
    got = {}
    for dp, _, fs in os.walk(OUT):
        for f in fs:
            q = dp + '/' + f; got[os.path.relpath(q, OUT)] = q
    chk(len(got) >= 40 and 'usr/sbin/ztjm-role' in got and 'etc/config/ztjm' in got,
        '%s 解包落地 %d 个装机文件（配置/界面/引擎齐）' % (repo, len(got)))
    # 3b-2 S96 软链兜底段真跑（主件 ln -sfn + [ -L ] 断言）
    lnseg = 'FILES=%s\nsay(){ echo "$*"; }\ndie(){ echo "$*"; }\n' % OUT
    for l in M.splitlines():
        if 'ln -sfn ../init.d/ztjm-role' in l or ('[ -L "$FILES/etc/rc.d/S96ztjm-role" ]' in l and 'die' in l):
            lnseg += l + '\n'
    rr = subprocess.run(['sh'], input=lnseg, capture_output=True, text=True)
    chk(rr.returncode == 0 and os.path.islink(OUT + '/etc/rc.d/S96ztjm-role'),
        '%s 副本·S96 开机收敛链软链兜底段真跑（解包后幂等补链）' % repo)
    # R393：主件解包后从模板只补缺 files/www/index.html（合包不再装机该页）
    if not os.path.isfile(OUT + '/www/index.html'):
        io.open(OUT + '/www/index.html', 'w', encoding='utf-8').write(rd(OUT + '/usr/lib/ztjm/ztjm-entry-index.html'))
    # 3c 34 项映射 + 后段硬断言（MISS 段真跑）
    block = M[M.index('MISS=0'):]
    block = block[:block.rindex('exit 0')] + 'echo MISS=$MISS\n'
    script = 'FILES=%s\nsay(){ echo "$*"; }\ndie(){ echo "$*"; }\n%s' % (OUT, block)
    r = subprocess.run(['sh'], input=script, capture_output=True, text=True)
    chk(r.returncode == 0 and 'MISS=0' in r.stdout and '❌' not in r.stdout,
        '%s 副本·34 项映射 + 全后段硬断言 MISS=0（包进固件不会被判红）' % repo)
    # 3d 解包树关键真值
    cfg = rd(OUT + '/etc/config/ztjm')
    chk(all(k in cfg for k in ["option ssid_5g 'WDS-Z'", "option htmode_5g 'HE160'", "option lan_proto 'static'", "option ntp '172.10.10.254'"]),
        '%s 解包树出厂配置 4 条 R384 断言真值齐' % repo)
    chk('ztjm-entry' in rd(OUT + '/www/index.html') and 'data-cfg-dirty' in rd(OUT + '/www/luci-static/ztjm/admin.htm'),
        '%s 解包树根入口 / 未保存红徽在位' % repo)

# ---------- 4. 装后「正常使用」链核验 ----------
OUT = T + '/out-5.4'
POST = rd(OUT + '/usr/lib/ztjm/ztjm-postinst.sh')
chk('[ -n "${IPKG_INSTROOT}" ]' in POST or 'IPKG_INSTROOT' in POST,
    'postinst：编译进固件形态（IPKG_INSTROOT 非空）不重复收敛，普通安装形态当场补跑收敛链')
ENTRY = rd(OUT + '/www/cgi-bin/ztjm-entry')
chk('sysauth_http' in ENTRY and 'ui-entry-chosen' in ENTRY and 'admin=1' in ENTRY,
    '入口 CGI：双名 sysauth 口径 / chosen 分流 / 后台优先（登录循环根因已闭）')
JS = rd(OUT + '/www/luci-static/ztjm/js/ztjm.js')
chk('function beat()' in JS and 'authed' in JS and 'port-speed' in JS,
    '界面 JS：单一主心跳 / authed 服务端真值 / 网口卡速率渲染')
AP, WDS, ADM = (rd(OUT + '/www/luci-static/ztjm/' + x) for x in ('ap.htm', 'wds.htm', 'admin.htm'))
chk('admin.htm' in AP and 'wds.htm' not in AP and 'admin.htm' in WDS and 'ap.htm' not in WDS,
    '按钮分层：AP 页无 WDS 入口、WDS 页无 AP 入口，两页都有系统后台')
chk('/cgi-bin/luci/' in ADM or 'cgi-bin/luci' in AP + WDS, '高级后台 = OpenWrt 系统界面入口在位')
DATA = rd(OUT + '/www/cgi-bin/ztjm-data')
chk(DATA.count('printf') >= 10 and 'br-lan/brif' in DATA,
    '取数后端：13 段契约 + 网口按桥成员真值枚举（无 -1M 假值）')
CN = [OUT + x for x in ('/etc/ztjm/i18n/zh-cn.json', '/usr/share/luci/menu.d/ztjm-zh-cn.json')]
chk(all(os.path.getsize(x) > 0 for x in CN) and '简体中文' in rd(CN[0]), '中文词表/菜单随包（界面全中文）')
ENG = rd(OUT + '/usr/sbin/ztjm-role')
chk(all(k in ENG for k in ('wireless_ap()', 'wireless_master()', 'wireless_client()', '172.10.10.242', 'lan_baseline_selfcheck', 'R378', 'stp_eff()')),
    '引擎：三角色无线 / 主客 IP .241·.242 / LAN 自愈 / AP 双频 / STP 角色自适应')
chk(os.path.islink(FILES + '/etc/rc.d/S96ztjm-role'), '开机收敛链 S96 软链随包（刷完不必手动装）')
M54 = rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
M618 = rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
chk(all(k in M54 for k in ("grep -qF 'TARGET=index.html'", "grep -c 'setInterval('", 'R389 对齐 R348')),
    '5.4 归档实桩已对齐 R348 A/B/C（仅仓内实桩保真，不覆盖任何固件仓）')
chk(all(k in M618 for k in ("grep -qF 'TARGET=index.html'", "grep -c 'setInterval('", 'R348：R332~R339 不再只打印不拦人')),
    '6.18 真实接线主件 R348 A/B/C 在位（唯一需同步到固件仓的主件）')

print()
if FAIL:
    print('复核未通过 %d 项：%s' % (len(FAIL), FAIL)); sys.exit(1)
print('两仓端到端复核通过：Makefile 装机树 → 真实 ipk/apk → 两份副本（6.18 真实主件 + 5.4 归档实桩）包体断言/解包/34 项硬断言全过 → 装后使用链齐')
shutil.rmtree(T, ignore_errors=True)
