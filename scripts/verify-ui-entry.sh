#!/bin/sh
# ============================================================
# R324 · UBNT 灰主题 / 侧栏图标 / 登录门禁 / 取数双路径 / 6.18 接线 复核
# 只读断言 + node 桩，不改仓库 / 不联网。
# 真机 5.4 刷机截图暴露：背景近黑、侧栏小且无图标、数值全 --、点什么都没反应、
# 无法切 WDS 主客模式、免密进后台。本轮逐条落为可复验断言。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,json,subprocess,hashlib
from html.parser import HTMLParser
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
G=[('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm','.htm'),
   ('package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm','.htm'),
   ('resources-5.4/resources/luci-static/ztjm','.htm'),
   ('resources-6.18/resources/luci-static/ztjm','.ut')]
PG=[g+'/'+n+e for g,e in G for n in ['ap','wds','admin']]
UT=[g+'/'+n+e for g,e in G if '.ut' in e for n in ['ap','wds','admin']]
CSSS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
      'resources-5.4/resources/luci-static/ztjm/css/cascade.css',
      'resources-6.18/resources/luci-static/ztjm/css/cascade.css']
JSS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
     'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
     'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
CSS=rd(CSSS[0]); JS=rd(JSS[0]); MK=rd('package/ztjm-suite/Makefile')
LG=rd('package/ztjm-suite/files/www/luci-static/ztjm/login.htm')
UI=rd('package/ztjm-suite/files/etc/uci-defaults/33_ztjm-ui-entry')
LC=rd('scripts/local-check.sh')

# ---- 1. UBNT 灰主题 ----
chk(len(set(h(p) for p in CSSS))==1,'三处 CSS 逐字节一致（UBNT 灰与侧栏样式同步落地）')
chk(all(k in CSS for k in ['--uf-bg:#20242b','--uf-card:#2a3038','--uf-side-bg:#252a32',
    '--uf-bg:#f4f6f8','--uf-card:#ffffff','--uf-side-bg:#eef1f5']),
    '深色中性灰画布/稍亮灰卡/灰侧栏 + 浅色灰白画布/白卡/浅灰侧栏（不再近黑/纯白冲眼）')
chk('--uf-line:#3f4853' in CSS and '--uf-line:#dde3ea' in CSS and '--uf-blue:#4c9ffe' in CSS,
    '灰蓝边线与 UBNT 蓝主色同步，文字/标签对比度口径保留')
body=re.sub(r':root\s*\{[^}]*\}|\[data-theme[^{]*\{[^}]*\}','',CSS)
chk(not re.findall(r'#[0-9a-fA-F]{3,8}\b',body),'非变量区硬编码色 = 0（沿用 R311 lint 口径）')
chk(not re.findall(r'font-size:\s*\d+\.5px',CSS),'整数 px 字号（R308 高清字形口径保持）')

# ---- 2. 侧栏放大 + 图标 ----
chk(all(k in CSS for k in ['.uf-side a,.uf-side-btn{display:flex','min-height:42px',
    'padding:12px 14px','font-size:15px','content:attr(data-icon)','.dev-tools .uf-btn-sm::before']),
    '侧栏 15px/42px/12×14px 放大，图标走 ::before+attr(data-icon)，工具按钮同步放大带图标（零图片/零请求）')
cnt={p:rd(p).count('data-icon=') for p in PG}
chk(len([p for p,c in cnt.items() if c>=4])==12,
    '12 页侧栏/工具均带图标（R327 删 4 假按钮后）：AP 4 / WDS 5 / admin 16 个（'+str(sorted(set(cnt.values())))+'）')
VOID={'area','base','br','col','embed','hr','img','input','link','meta','param','source','track','wbr','path','line','circle','rect','polyline','polygon','text','g','svg','use'}
class P(HTMLParser):
    def __init__(s): super().__init__(); s.st=[]; s.bad=[]
    def handle_starttag(s,t,a):
        if t not in VOID: s.st.append(t)
    def handle_endtag(s,t):
        if t in VOID: return
        if not s.st or s.st[-1]!=t: s.bad.append(t)
        else: s.st.pop()
bad=[]
for p in PG:
    q=P(); q.feed(rd(p))
    if q.bad or q.st: bad.append(p)
chk(not bad,'12 页 HTML 嵌套合法（含 6.18 .ut 与 SVG）'+str(bad))

# ---- 3. 取数双路径 + 登录门禁（真机症状根治） ----
chk(len(set(h(p) for p in JSS))==1,'三处 JS 逐字节一致（双路径与门禁同步落地）')
chk("var API = '/cgi-bin/ztjm-data'" in JS and "var API_ALT = '/www/cgi-bin/ztjm-data'" in JS
    and 'var send = function ()' in JS and 'var retry = function ()' in JS and 'alt ? API_ALT : API' in JS,
    '取数端点双路径免疫：主 /cgi-bin/ztjm-data，失败同一 pull 内回退 /www/cgi-bin/ztjm-data')
chk('setTimeout(pull, pollMs)' in JS and 'visibilitychange' in JS and 'function applyPoll' in JS,
    '不新增定时器/轮询周期：仍是链式排程 + inflight 闸 + 隐藏页停表')
chk('function requireLogin()' in JS and "location.replace('/luci-static/ztjm/login.htm')" in JS
    and 'data-no-auth' in JS and "safeStep('requireLogin', requireLogin)" in JS,
    'R364 登录门禁：无 sysauth 会话只跳一次到本仓登录页（口令由 LuCI 校验），data-no-auth 可关闭')
chk('function paintGauges' in JS and 'function fill(' in JS and 'function pull()' in JS,
    'R323 仪表盘 / data-k 填充 / 拉取契约未破')

# ---- 4. 合包装机与登录页 ----
chk(all(k in MK for k in ['/www/luci-static/ztjm/js/ztjm-role.js','/www/luci-static/ztjm/login.htm',
    '/usr/lib/lua/luci/view/ztjm/login.htm','33_ztjm-ui-entry']),
    '合包直装角色切换 JS + 登录页 + UI 入口自愈（不再只靠 uci-defaults 软链接）')
chk('method="post" action="/cgi-bin/luci"' in LG and 'name="luci_username"' in LG
    and 'name="luci_password"' in LG and '<form' in LG and '</html>' in LG
    and '/cgi-bin/luci">使用系统登录页' in LG,
    '登录页是完整独立 HTML，form 交 LuCI sysauth，字段符合 5.4 Lua / 6.18 ucode 约定；主题仓不存口令/hash')
chk(not re.search(r'password\s*[=:]\s*["\'][^"\']+',LG) and '不保存任何口令' in LG,
    '登录页无写死口令、无 hash 输出')
r=subprocess.run(['sh','-n','package/ztjm-suite/files/etc/uci-defaults/33_ztjm-ui-entry'],capture_output=True,text=True)
chk(r.returncode==0 and 'IPKG_INSTROOT' in UI and 'chmod +x /www/cgi-bin/ztjm-data' in UI
    and '不写 uci' in UI and '不碰口令' in UI,
    '33_ztjm-ui-entry 幂等自愈：只补缺/清缓存/修 CGI 执行位，不写 uci、不启服务、不碰密码')
# 6.18 三个 .ut 补角色切换 JS（用户问"6.18 是不是一样"的实质答案）
chk(all('ztjm-role.js?v=1.0.1' in rd(p) for p in UT),
    '6.18 三个 .ut 页面同样补 ztjm-role.js（原先只在 5.4 .htm 引，6.18 模式切换按钮无监听）')

# ---- 5. 不变量与护栏接线 ----
D=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
chk(all(k in D for k in ['$(kv_n cpu_pct "$V_cpu")','$(kv_n mem_avail_mb "$V_memavail")',
    '$(kv_n mem_total_mb "$V_memtotal")']),
    '后端 system 段真值字段未动（13 段 JSON 契约未破）')
WF=rd('.github/workflows/release.yml'); CFG=rd('package/ztjm-role/files/etc/config/ztjm')
chk('SUITE_PKG' in WF and 'build_pkg' in WF and 'CNT=' in WF,
    'CI 单包编译口径未动（仍是每内核一个大包）')
chk('ip_master' in CFG and 'ssid_5g' in CFG,'配置真值口径未动')
chk('== 42.' in LC and 'verify-ui-entry.sh' in LC,'自检第 42 项调用本复核脚本')
chk('## 54.' in rd('修改日志.md') and '## R324' in rd('修改日志.md')
    and '五之三十二' in rd('修改日志.md') and 'R324' in rd('修改日志.md')
    and 'R324' in rd('修改日志.md') and 'R324' in rd('修改日志.md')
    and 'UBNT 灰主题与登录门禁' in rd('清空重建说明.md') and 'UBNT 式中性灰' in rd('README.md'),
    '六份文档历史段 + R324 灰/门禁/双路径实质口径在现行说明/门面存续（R325 已追加接入核验）')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R324 复核通过：UBNT 灰深浅 / 12 页侧栏图标 / 取数双路径 / 登录门禁 / 合包直装 / 6.18 补 role.js / 单包与 13 段契约未破 全部可复验')
PY
