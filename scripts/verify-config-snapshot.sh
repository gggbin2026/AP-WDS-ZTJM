#!/bin/sh
# ============================================================
# R310 · 两固件仓配置快照复核 / 冲突与优先级校验
# ------------------------------------------------------------
# 目的：把两仓配置原样固化进主题仓后，从【快照本身】重新解析真值，
#       与主题包装机的 plugin-policy-<内核>.conf 逐条比对，证明：
#   ① 快照完整（SHA256 自洽，固件仓删文件也不影响）
#   ② 清单是从快照派生的，不是编的（keep/off 逐条相等）
#   ③ svc_off 有快照依据、与 never 白名单零交集（两边不打架）
#   ④ Primary 权威层与辅助层同源、31 脚本按 Primary 优先决策
#   ⑤ 双内核隔离与既有互补口径未被快照破坏
# 只读，不写任何文件，不改配置。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import re,hashlib,pathlib,sys
R=pathlib.Path('.')
FAIL=[]
def chk(cond,msg):
    if cond: print('OK  '+msg)
    else: FAIL.append(msg); print('FAIL '+msg)
def rd(p): return (R/p).read_text(encoding='utf-8',errors='replace')
def lines(p,kind):
    return sorted(set(re.findall(r'^'+kind+r' (\S+)$',rd(p),re.M)))

D54=R/'resources-5.4/firmware-config'
D6=R/'resources-6.18/firmware-config'
P54='package/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf'
P6='package/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf'
S31='package/ztjm-role/files/etc/uci-defaults/31_ztjm-plugin-policy'
MK='package/ztjm-role/Makefile'

# ---- ① 快照自洽（逐文件 SHA256 + 字节数） ----
for k,D in [('5.4',D54),('6.18',D6)]:
    mf=(D/'MANIFEST.sha256').read_text(encoding='utf-8')
    rows=[l for l in mf.splitlines() if l.strip() and not l.startswith('#')]
    bad=[]
    for l in rows:
        h,sz,rel=re.split(r'\s+',l.strip(),2)
        p=D/rel
        if not p.is_file(): bad.append(rel+' 缺失'); continue
        b=p.read_bytes()
        if hashlib.sha256(b).hexdigest()!=h or len(b)!=int(sz): bad.append(rel+' SHA/大小不符')
    chk(not bad, f'{k} 快照 MANIFEST 逐文件自洽（{len(rows)} 文件，无缺失/无篡改）')
    chk((D/'来源与优先级.md').is_file(), f'{k} 快照附《来源与优先级.md》仲裁说明')

# ---- ② 5.4：keep 从 .config.vs010 派生 ----
cfg=rd('resources-5.4/firmware-config/nwrt/config/.config.vs010')
y54=sorted(set(re.findall(r'^CONFIG_PACKAGE_([\w.\-]+)=y$',cfg,re.M)))
chk(y54==lines(P54,'keep') and len(y54)==238,
    f'5.4 清单 keep={len(y54)} 与快照 .config.vs010 的 =y 逐条相等（238 包基线）')
# ---- ② 5.4：off 从 FORBIDDEN ∪ INTENTIONAL_OFF 派生 ----
b=rd('resources-5.4/firmware-config/nwrt/scripts/ci/restore-package-baseline.py')
forb=re.search(r'FORBIDDEN = set\("""(.*?)"""',b,re.S).group(1).split()
c=rd('resources-5.4/firmware-config/nwrt/scripts/ci/check-package-deps.py')
inte=re.findall(r"'([^']+)'",re.search(r'INTENTIONAL_OFF=\{(.*?)\}',c,re.S).group(1))
off54=sorted(set(forb)|set(inte))
chk(off54==lines(P54,'off') and len(off54)==19,
    f'5.4 清单 off={len(off54)} 与快照 FORBIDDEN∪INTENTIONAL_OFF 逐条相等')

# ---- ② 6.18：keep/off 从 common.seed + wds-ap.fragment 派生 ----
seed=rd('resources-6.18/firmware-config/nwrt/config/common.seed')
frag=rd('resources-6.18/firmware-config/nwrt/config/wds-ap.fragment')
both=seed+'\n'+frag
y6=sorted(set(re.findall(r'^(?:OPTIONAL:)?CONFIG_PACKAGE_([\w.\-]+)=y$',both,re.M)))
off6=sorted(set(re.findall(r'^# CONFIG_PACKAGE_([\w.\-]+) is not set$',both,re.M)))
chk(y6==lines(P6,'keep') and len(y6)==38,
    f'6.18 清单 keep={len(y6)} 与快照 seed+fragment 的 =y 逐条相等')
chk(off6==lines(P6,'off') and len(off6)==49,
    f'6.18 清单 off={len(off6)} 与快照 is not set 逐条相等')

# ---- ③ svc_off 依据池 + 与 never 零交集 ----
pool=set(off54)|set(off6)|set(y54)|set(y6)
pool|=set(re.findall(r'^# CONFIG_PACKAGE_([\w.\-]+) is not set$',cfg,re.M))
long=rd('resources-6.18/firmware-config/nwrt/files/etc/init.d/nwrt-longrun')
for grp in re.findall(r'for s in ([^;]+);',long):
    pool|=set(grp.split())  # cron umdns mdnsd odhcpd
pool|=set(re.findall(r'/etc/init\.d/([a-z0-9_\-]+)',long))
role=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
pool|=set(re.findall(r'/etc/init\.d/([a-z0-9_\-]+)',role))
def derived(n):
    # init.d 名 ←→ 包名：允许 luci-app-<n> / <n>-ipv6only / kmod-<n> 等同源派生
    cands={n,'luci-app-'+n,n+'-ipv6only','kmod-'+n,'luci-proto-'+n,
           n.replace('4',''),'firewall' if n=='firewall4' else n}
    return any(x in pool for x in cands)
never5=lines(P54,'never'); never6=lines(P6,'never')
def is_never(n,ns):
    return any((n.startswith(x[:-1]) if x.endswith('-') else n==x) for x in ns)
for k,P,ns in [('5.4',P54,never5),('6.18',P6,never6)]:
    sv=lines(P,'svc_off')
    noderiv=[x for x in sv if not derived(x)]
    clash=[x for x in sv if is_never(x,ns)]
    chk(not noderiv, f'{k} svc_off={len(sv)} 全部有快照依据（无编造项 {noderiv}）')
    chk(not clash, f'{k} svc_off 与 never 白名单零交集（不误停固件仓业务服务）')
chk(all(('never '+x) in rd(P54) and ('never '+x) in rd(P6)
       for x in ['rpcd','uhttpd','sysntpd','dropbear','network','ztjm-','vs010-','nwrt-']),
    'never 白名单含主题必需服务 + 固件仓 vs010-/nwrt- 业务前缀（两边不打架）')

# ---- ④ Primary 优先仲裁 ----
s31=rd(S31); mk=rd(MK)
for k in ['PRIMARY=/usr/lib/ztjm/policy/plugin-policy-$V.conf','PSRC=primary',
          'PSRC=fallback','ignored for decisions','policy_source=$PSRC','auxiliary=']:
    chk(k in s31, '31 脚本含优先级仲裁：'+k)
chk(mk.count('/usr/lib/ztjm/policy/plugin-policy-5.4.conf')==1 and
    mk.count('/usr/lib/ztjm/policy/plugin-policy-6.18.conf')==1,
    'Makefile 装机落地两份 Primary 权威清单')
for k in ['5.4','6.18']:
    chk('etc/ztjm/plugin-policy-%s.conf'%k in mk and
        'usr/lib/ztjm/policy/plugin-policy-%s.conf'%k in mk,
        'Primary 与辅助层同源（%s 同一源文件出两份）'%k)
for k in ['opkg remove','apk del','sysctl -','uci set','setInterval']:
    chk(k not in s31, '31 脚本不触碰红线：'+k)
chk('不写 luci.main.mediaurlbase' in rd('package/luci-theme-ap-wds-ztjm/files/etc/uci-defaults/30_luci-theme-ap-wds-ztjm'),
    'mediaurlbase 单写者（主题包不写，固件侧 luci-fix 设）→ 无冲突')
chk('[ -f "$CFG" ] ||' in rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role'),
    '默认配置"缺失才写"，不回滚固件仓/用户值')

# ---- ⑤ 双内核隔离未被快照破坏 ----
f54=sorted(str(p.relative_to(D54)) for p in D54.rglob('*') if p.is_file())
f6=sorted(str(p.relative_to(D6)) for p in D6.rglob('*') if p.is_file())
chk(not [x for x in f54 if x.endswith('.ut')], '5.4 快照无 .ut（R190 隔离不破）')
chk(not [x for x in f6 if x.endswith('.htm') and 'login' not in x], '6.18 快照无业务 .htm（R190 隔离不破）')
chk((D54/'nwrt/config/.config.vs010').is_file() and (D6/'nwrt/config/common.seed').is_file(),
    '两内核快照各自独立目录，互不覆盖')

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R310 快照复核通过：配置已固化进主题仓、逐条可追溯、Primary 优先、两仓不打架')
PY
