#!/usr/bin/env python3
# R160 主题包离线核验（不联网、不改文件）
import pathlib,hashlib,re,sys,subprocess
R=pathlib.Path(__file__).resolve().parent.parent
F=R/'files'
FAIL=[]; PASS=0
def ck(c,m):
    global PASS
    if c: PASS+=1; print('  OK ',m)
    else: FAIL.append(m); print('  FAIL',m)
def rd(p): return p.read_text('utf8','replace') if p.is_file() else ''
def has(p,*ks): return all(k in rd(p) for k in ks)
print('── R160 三界面独立主题包核验 ──')
# ① 三套界面各自单独
ap=F/'www/vs010-ap.html'; wds=F/'www/vs010-wds.html'; idx=F/'www/index.html'
th=F/'usr/lib/lua/luci/view/themes/vs010-ubnt'
ck(ap.is_file() and wds.is_file() and idx.is_file() and (th/'header.htm').is_file(),'① 三套界面 + 门户 + 后台模板在位')
ck('接入点AP' in rd(ap) and 'WDS主' not in rd(ap) and 'WDS Z' not in rd(ap) and '客户端' not in rd(ap),'① AP 页不含 WDS 文案')
ck('WDS Z' in rd(wds) and '接入点AP' not in rd(wds) and 'AP 品牌' not in rd(wds),'① WDS 页不含 AP 发射模式')
ck('<iframe' not in rd(ap)+rd(wds)+rd(idx),'① 三页无 iframe 互嵌')
ck('vs010-ap.html' in rd(idx) and 'vs010-wds.html' in rd(idx) and '不猜测' in rd(idx),'① 门户按 profile 跳 + 读不到不猜')
# ② 互进
for p in (ap,wds,idx):
    ck('/cgi-bin/luci/' in rd(p),('② 高级后台入口',p.name))
ck('/index.html' in rd(ap) and '/index.html' in rd(wds),'② 两运行页可回运行界面')
ck('vs010-backlink' in rd(th/'footer.htm') and '/index.html' in rd(th/'footer.htm'),'② 后台 footer 回链')
# ③ 色板唯一入口 + 同源
css=F/'www/luci-static/vs010-ubnt/css'
ck(has(css/'vs010-theme.css','--vs010-brand:#2f7bff','html:root','--dark-primary:var(--vs010-brand)'),'③ 色板变量齐')
ck('@import url("vs010-theme.css")' in rd(css/'cascade.css').splitlines()[1],'③ cascade.css 首条 @import 变量')
ck(has(css/'cascade.css','R156 · 仿 UBNT 色板归一','R157 · 图标正源归位'),'③ R156/R157 归一与真字形保留')
for p in (ap,wds,idx): ck('vs010-theme.css' in rd(p),('③ 同源变量',p.name))
font=F/'www/luci-static/vs010-ubnt/fonts/argon.woff2'
ck(font.is_file() and font.stat().st_size==4804,'③ 正源 argon.woff2 4804 B 落位')
ck((F/'www/luci-static/resources/menu-argon.js').is_file(),'③ 后台菜单 JS 在位（resources/）')
# ④ 双模板按模式选，不混显
D=F/'usr/lib/lua/luci/view/admin_vs010'
ck(has(D/'setup.ap.htm','接入点AP') and 'WDS主' not in rd(D/'setup.ap.htm'),'④ AP setup 模板独立')
ck('客户端' in rd(D/'setup.wds.htm') and 'WDS主' in rd(D/'setup.wds.htm') and '接入点AP' not in rd(D/'setup.wds.htm'),'④ WDS setup 模板独立')
hook=F/'etc/uci-defaults/99-vs010-ubnt-theme'
ck(has(hook,'setup.ap.htm','setup.wds.htm','mediaurlbase','/etc/vs010/profile'),'④ 安装钩子按 profile 选模板 + 切主题')
_code='\n'.join(l for l in rd(hook).splitlines() if not l.strip().startswith('#'))
for bad in ['/etc/config/wireless','/etc/config/network','wifi reload','network reload','/etc/vs010/profile" >','reboot']:
    ck(bad not in _code,('④ 钩子不碰',bad))
ck(has(D/'overview.htm',"'admin','nwrt'",'发射模式') and has(D/'status.htm',"'admin','nwrt'"),'④ 后台导航 URL 与发射模式口径')
# ⑤ 端点真值
ep=F/'www/cgi-bin/vs010-nwrt-state'
ck(has(ep,"o emit_mode '接入点AP'","o emit_mode '客户端'","o emit_mode 'WDS主'",'o profile'),'⑤ 端点 emit_mode/profile 齐')
ck(subprocess.run(['sh','-n',str(ep)],capture_output=True).returncode==0,'⑤ 端点 sh -n 通过')
# ⑥ 死链与包结构
txt=''.join(rd(p) for p in F.rglob('*') if p.is_file() and p.suffix in ('.htm','.html','.lua','.js','.css'))
ck(not re.findall(r'(?:href|src|action)=["\']/(?:ap|bridge|ubnt)/["\']',txt),'⑥ 无 /ap/ /bridge/ /ubnt/ 死链')
ck('BuildPackage,luci-theme-vs010-ubnt' in rd(R/'Makefile') and '$(CP) ./files/* $(1)/' in rd(R/'Makefile'),'⑥ Makefile 结构')
ck('make package/luci-theme-vs010-ubnt/compile' in rd(R/'build.sh'),'⑥ build.sh 只编包')
ck(subprocess.run(['sh','-n',str(hook)],capture_output=True).returncode==0 and subprocess.run(['sh','-n',str(R/'build.sh')],capture_output=True).returncode==0,'⑥ 钩子/build.sh 语法')
# ⑦ 校验和自洽
c=R/'CHECKSUMS.sha256'
if c.is_file():
    bad=[]
    for l in rd(c).splitlines():
        h,rel=l.split('  ',1)
        p=R/rel
        if not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest()!=h: bad.append(rel)
    ck(not bad,f'⑦ CHECKSUMS {len(rd(c).splitlines())} 项自洽')
print(f'── PASS={PASS} FAIL={len(FAIL)} ──')
sys.exit(1 if FAIL else 0)
