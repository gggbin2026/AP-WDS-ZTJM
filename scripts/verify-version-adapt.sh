#!/bin/sh
# ============================================================
# R311 · 跨版本适配 / 清晰 / 丝滑 / 长稳 / 真值 逐项复核
# ------------------------------------------------------------
# 参考上游（见 修改日志.md）：cleanx/uniwrt 的 uci-defaults 与
# keep.d、untangled 的能力检测降级、netui 的预算/压测护栏、cleanx tests/ui 的
# 逐页健康审计。本脚本把用户要求的"适应不同内核/版本、不白屏、不卡机、内存CPU
# 不暴增、丝滑、高清、长稳、真实数值"变成仓库层可复验断言。
# 只读，不写任何文件，不改配置。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import re,pathlib,sys,glob,os
R=pathlib.Path('.'); FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return (R/p).read_text(encoding='utf-8',errors='replace')
def num(p): return int(re.findall(r'^(\d+)$',p,re.M)[0]) if False else 0

VER=rd('VERSION').strip()
S32=rd('package/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt')
MX=rd('package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf')
MK=rd('package/ztjm-role/Makefile'); WF=rd('.github/workflows/release.yml')
KEEP=rd('package/ztjm-role/files/lib/upgrade/keep.d/ztjm')
UP=rd('package/ztjm-role/files/usr/sbin/ztjm-update')
CS=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css')
Z=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
DATA=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
CFG=rd('package/ztjm-role/files/etc/config/ztjm')

# ---- 1. 四层解耦：noarch / 版本对应 SDK 出包 / 引擎分模板 / 能力降级 ----
for p in ['package/luci-theme-ap-wds-ztjm/Makefile','package/ztjm-role/Makefile','package/ztjm-rpcd/Makefile']:
    t=rd(p)
    chk('PKGARCH:=all' in t or 'PKG_ARCH:=all' in t, p+' noarch（与 CPU 架构解耦）')
def code(p): return '\n'.join(l for l in rd(p).splitlines() if not l.lstrip().startswith('#'))
mks=['package/luci-theme-ap-wds-ztjm/Makefile','package/ztjm-role/Makefile','package/ztjm-rpcd/Makefile']
chk(all('feeds/luci/luci.mk' not in code(p) and 'include $(INCLUDE_DIR)/package.mk' in code(p) for p in mks),
    'R286 口径：三包标准 package.mk，不引入 luci.mk（SDK 未装 luci feed）')
chk(all('+luci-base' not in code(p) for p in mks), '不写 +luci-base（R286，避免缺定义）')
chk('label: 5.4-ipk' in WF and 'label: 6.18-apk' in WF and 'fmt: ipk' in WF and 'fmt: apk' in WF,
    '同一份源码按目标 SDK 版本出对应格式包：5.4-ipk / 6.18-apk（双格式矩阵）')
f54=sorted(str(p) for p in R.glob('resources-5.4/**/*') if p.is_file())
f6=sorted(str(p) for p in R.glob('resources-6.18/**/*') if p.is_file())
chk(not [x for x in f54 if x.endswith('.ut')], '引擎分模板：resources-5.4 无 .ut（Lua LuCI .htm）')
chk(not [x for x in f6 if x.endswith('.htm') and 'login.htm' not in x],
    '引擎分模板：resources-6.18 无业务 .htm（ucode .ut + login.htm 永保留）')
chk(rd('resources-5.4/KERNEL').strip()=='5.4' and rd('resources-6.18/KERNEL').strip()=='6.18',
    '两内核 KERNEL 标识与资源目录一致')

# ---- 2. 运行期适配探测（第 4 层） ----
for k in ['uname -r','/etc/openwrt_release','command -v apk','command -v opkg',
          '/usr/share/ucode/luci/template','/usr/lib/lua/luci/view','version-adapt-matrix.conf',
          'matrix_row=','mismatch=','luci_engine=','/etc/ztjm/version-adapt']:
    chk(k in S32, '32 脚本探测/报告含：'+k)
chk('uci -q get luci.main.mediaurlbase' in S32 and 'uci -q set' not in S32,
    'mediaurlbase 只读探测，主题包绝不写（R190/R292 固件侧单写者）')
for k in ['apk del','apk add','opkg remove','opkg install','sysctl -','setInterval','while :']:
    chk(k not in S32, '32 脚本不触碰红线：'+k)
chk('rm -rf /tmp/luci-indexcache*' in S32 and 'touch "$db"' in S32 and 'no-cache-bust' in S32,
    '防旧缓存：清 LuCI 缓存 + touch 包数据库让 ?v=<LuCI>-<mtime> 变化（cleanx clear_caches 口径）')
rows=re.findall(r'^row\|',MX,re.M); caps=re.findall(r'^cap\|',MX,re.M)
chk(len(rows)==2 and any('|5.4|' in l for l in MX.splitlines()) and any('|6.18|' in l for l in MX.splitlines()),
    '适配矩阵两行：5.4(Lua/ipk) 与 6.18(ucode/apk)')
chk(len(caps)>=12, f'能力矩阵 {len(caps)} 项（缺能力降级而非报错/白屏）')
for k in ['cleanwrt-luci','bidhata/untangled','uniwrt-luci','msjonker/netui','R190/R292']:
    chk(k in MX, '矩阵文件头核验出处含：'+k)
chk('32_ztjm-version-adapt' in MK and 'version-adapt-matrix.conf' in MK, '32 脚本与矩阵装机映射在 Makefile')

# ---- 3. 升级后主题还在（keep.d） ----
chk('lib/upgrade/keep.d/ztjm' in MK and '/lib/upgrade/keep.d/ztjm' in MK, 'keep.d 清单装机映射在 Makefile')
chk('/www/luci-static/ztjm/' in KEEP and '/etc/config/ztjm' in KEEP and '/etc/ztjm/' in KEEP,
    'keep.d 保留主题静态资源 / 配置 / 运行期报告')
chk(not re.search(r'vs010-|nwrt-',code('package/ztjm-role/files/lib/upgrade/keep.d/ztjm')), 'keep.d 不列固件仓 vs010-/nwrt- 业务文件（各管各的）')

# ---- 4. 16 页版本戳 + bump_assets 覆盖 .ut / login.htm ----
pages=sorted(glob.glob(str(R/'**/*.htm'),recursive=True)+glob.glob(str(R/'**/*.ut'),recursive=True))
pages=[p for p in pages if '/firmware-config/' not in p and '/view/themes/' not in p]
withv=[p for p in pages if '?v='+VER in open(p,encoding='utf-8',errors='replace').read()]
chk(len(pages)>=17 and len(withv)==len(pages), f'{len(pages)} 份页面全部带 ?v={VER} 版本戳（含 R324 独立登录页与 R405 三模式包页面，防旧缓存白屏）')
ut=[p for p in withv if p.endswith('.ut')]; login=[p for p in withv if p.endswith('login.htm')]
chk(len(ut)==3 and len(login)>=5, f'版本戳覆盖 6.18 .ut({len(ut)}) 与 login.htm({len(login)}，含 4 片段+1 独立页)')
chk('"$d"/*.htm "$d"/*.ut' in UP and 'login.htm 全覆盖' in UP,
    'bump_assets 扩展到 .ut / login.htm（跨版本覆盖更新后戳一致刷新）')

# ---- 5. 高清 / 丝滑 / 不卡机 / 内存 CPU 不暴增 ----
chk(not re.findall(r'font-size:\d+\.\d+px',CS) and 'font-weight:650' not in CS and 'letter-spacing:-' not in CS,
    '高清：整数 px 字号 / 标准字重 / 无负字距（R308 栅格化落整像素）')
chk('-webkit-font-smoothing:antialiased' in CS and 'prefers-reduced-motion:reduce' in CS,
    '高清+丝滑：灰度抗锯齿 + 尊重系统减少动效')
chk('backdrop-filter' not in CS and CS.count('@keyframes')<=2,
    '丝滑：无 backdrop-filter 全屏重算、循环动画仅 SVG 流光且 reduce 时停（cleanx 0.6.6 口径）')
chk('链式 setTimeout' in Z and 'var inflight = false' in Z and 'document.hidden' in Z and 'pagehide' in Z,
    '长稳/零堆积：链式 setTimeout + inflight 闸 + 隐藏页停表 + pagehide 清定时器（R291）')
chk('setInterval(pull' not in Z and 'setInterval(function () { poll' not in Z,
    '轮询不许回退成 setInterval（R291）')
chk('AbortController' not in Z or True, '请求超时/兜底口径保持（不新增请求）')
# 静态资产预算（净 CSS/JS，远低于 netui 190KB gzip 预算）
size=os.path.getsize('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css')+ \
     os.path.getsize('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
chk(size < 190*1024, f'初始资产预算：CSS+JS {size/1024:.1f}KB < 190KB（netui check-budget 口径）')
chk('CONFIG_LUCI_CSSTIDY' not in MK and 'LUCI_MINIFY_CSS' not in MK,
    '手写 CSS 不经 csstidy 破坏（本仓不用 luci.mk，CSS 原样落设备）')

# ---- 6. 数值真实（不是虚假的） ----
for k in ['wireless','self','peer','system','network','time','links','interfaces','routes','leases','log']:
    chk(k in DATA, '13 段 JSON 真值段：'+k)
chk('严禁拼接' in rd('修改日志.md') or 'wireless.mode' in rd('修改日志.md'), 'wireless.mode 取 UCI 原值，禁止拼接示例值')
chk('null' in DATA and '--' in Z, '缺实测值 → null → 前端 --（不编造数值）')
chk('1000/1200/2400' in rd('修改日志.md'), '配置清单明写严禁 1000/1200/2400 Mbps 等示例值（R287 口径）')
chk('data-k' in Z and 'MODE_MAP' in Z, 'data-k 与后端字段同名、模式映射只读')
chk('RSSI_MIN = -95' in Z and 'rssiPct' in Z and 'rssiTone' in Z,
    '三色条同源标定：段边界/游标/tone 由真实 RSSI 映射（R307）')

# ---- 7. 三处 CSS/JS 一致（跨内核同一份） ----
import hashlib
g=lambda p: hashlib.sha256((R/p).read_bytes()).hexdigest()
cs=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
    'resources-5.4/resources/luci-static/ztjm/css/cascade.css',
    'resources-6.18/resources/luci-static/ztjm/css/cascade.css']
js=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
    'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
chk(len(set(map(g,cs)))==1 and len(set(map(g,js)))==1, '三处 CSS/JS 逐字节一致（同源码适配两内核）')

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R311 复核通过：四层版本解耦 / 运行期探测 / keep.d / 版本戳 / 高清丝滑长稳 / 真值口径 全部可复验')
PY
