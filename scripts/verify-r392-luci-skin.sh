#!/bin/sh
# R392 · 自检第 100 项：高级后台 ZTJM 皮肤唯一写者 + 两后台术语不重复
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,glob,tempfile,subprocess,shutil,re
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
S34=rd('package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard')
ENG=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
LC=rd('scripts/local-check.sh')
# ---- 1. 唯一写者：全文只有 34 + 引擎兜底两处 set，且引擎注明 34 仍是唯一写者 ----
chk(S34.count("uci -q set luci.main.mediaurlbase")==1,'34 脚本仅一处 mediaurlbase 写者')
chk(ENG.count("uci -q set luci.main.mediaurlbase")==1,'引擎 entry_ready_check 仅一处同口径兜底')
chk('34 仍是 uci-defaults 层唯一写者' in ENG,'引擎兜底注明 34 仍是唯一写者，不新增第五套')
chk('[ -f /usr/lib/lua/luci/dispatcher.lua ]' in S34 and '[ -f /usr/lib/lua/luci/dispatcher.lua ]' in ENG,
    'R395：34 与引擎兜底均按「Lua 线 + 完整模板标记」双重判定，两内核不强套最小模板皮')
chk('R392' in S34 and 'R392' in ENG,'34/引擎均带 R392 口径标记')
# ---- 2. 34 脚本实桩真跑三形态 ----
T=tempfile.mkdtemp(prefix='ztjm-r392-')
def run(mub, lua=True, full_tpl=True):
    root=T+'/'+str(abs(hash(mub))%99999)
    shutil.rmtree(root,ignore_errors=True)
    os.makedirs(root+'/etc/config',exist_ok=True); os.makedirs(root+'/tmp/luci-modulecache',exist_ok=True)
    os.makedirs(root+'/usr/bin',exist_ok=True); os.makedirs(root+'/etc/init.d',exist_ok=True)
    os.makedirs(root+'/usr/lib/lua/luci',exist_ok=True)
    io.open(root+'/usr/lib/lua/luci/dispatcher.lua','w').write('-- lua luci\n')
    os.makedirs(root+'/usr/lib/lua/luci/view/themes/ztjm',exist_ok=True)
    io.open(root+'/usr/lib/lua/luci/view/themes/ztjm/header.htm','w').write('<!-- ZTJM_LUCI_FULL_TEMPLATE -->\n')  # R395 完整模板标记
    if not lua: os.remove(root+'/usr/lib/lua/luci/dispatcher.lua')
    if not full_tpl: io.open(root+'/usr/lib/lua/luci/view/themes/ztjm/header.htm','w').write('<html>minimal</html>\n')
    io.open(root+'/etc/config/luci','w').write("config core 'main'\n\toption mediaurlbase '%s'\n"%mub)
    io.open(root+'/etc/config/uhttpd','w').write("config uhttpd 'main'\n\toption index_page 'index.html'\n\toption cgi_prefix '/cgi-bin'\n")
    io.open(root+'/tmp/luci-indexcache.X','w').write('cache')
    # uci 桩：get 读配置，set/commit 回写
    uci='''#!/bin/sh
[ "$1" = "-q" ] && shift
case "$1" in
 get) grep -F "option ${2##*.}" @ROOT@/etc/config/${2%%.*} 2>/dev/null | sed "s/.*'\\(.*\\)'/\\1/" ; exit 0;;
 set) v="${2#*=}"; k="${2%%=*}"; f=@ROOT@/etc/config/${k%%.*}; o=${k##*.};
      sed -i "s|option $o '.*'|option $o '$v'|" "$f" 2>/dev/null
      grep -q "option $o" "$f" || printf "\toption %s '%s'\n" "$o" "$v" >> "$f"; exit 0;;
 commit) exit 0;; esac
exit 0
'''.replace('@ROOT@',root)
    io.open(root+'/usr/bin/uci','w').write(uci)
    os.chmod(root+'/usr/bin/uci',0o755)
    io.open(root+'/etc/init.d/uhttpd','w').write('#!/bin/sh\nexit 0\n'); os.chmod(root+'/etc/init.d/uhttpd',0o755)
    # 34 脚本重定向到假根
    c=re.sub(r'(?<![\w./])(/(?:www|usr|etc|tmp)/)',root+r'\1',S34)
    io.open(root+'/34.sh','w').write(c)
    env=dict(os.environ); env['PATH']=root+'/usr/bin:'+env.get('PATH','')
    subprocess.run(['sh',root+'/34.sh'],capture_output=True,env=env)
    return root
r=run('/luci-static/bootstrap'); o=rd(r+'/etc/config/luci')
chk("option mediaurlbase '/luci-static/ztjm'" in o,'形态① bootstrap 原生皮 → 34 归一到 ztjm（高级后台不再是 OPEN 原始皮）')
chk(not os.path.exists(r+'/tmp/luci-indexcache.X'),'形态① 归一同时清 LuCI 模板缓存')
r=run('/luci-static/argon'); o=rd(r+'/etc/config/luci')
chk("option mediaurlbase '/luci-static/ztjm'" in o,'形态② argon（备份旧值）→ 同样归一')
r=run('/luci-static/ztjm'); o=rd(r+'/etc/config/luci')
chk("option mediaurlbase '/luci-static/ztjm'" in o and os.path.exists(r+'/tmp/luci-indexcache.X'),
    '形态③ 已是 ztjm → 零动作（幂等，不反复写 flash、不清缓存）')
r=run('/luci-static/bootstrap', lua=False); o=rd(r+'/etc/config/luci')
chk("option mediaurlbase '/luci-static/bootstrap'" in o and os.path.exists(r+'/tmp/luci-indexcache.X'),
    '形态④ R394 6.18 ucode 线（无 dispatcher.lua）→ 保留固件仓原生皮、零归一（菜单不点不开）')
r=run('/luci-static/bootstrap', lua=True, full_tpl=False); o=rd(r+'/etc/config/luci')
chk("option mediaurlbase '/luci-static/bootstrap'" in o and os.path.exists(r+'/tmp/luci-indexcache.X'),
    '形态⑤ R395 5.4 Lua 线但 R374 最小模板无标记 → 零归一（固件仓插件菜单正常显示、可点）')
shutil.rmtree(T,ignore_errors=True)
# ---- 3. 6 份页面术语一致 + admin 分工说明 ----
pages=[p for base,e in [('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm','.htm'),
        ('package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm','.htm'),
        ('resources-5.4/resources/luci-static/ztjm','.htm'),
        ('resources-6.18/resources/luci-static/ztjm','.ut')]
       for p in glob.glob(base+'/*'+e) if p.split('/')[-1].split('.')[0] in ('ap','wds','admin')]
hits=[p for p in pages if '>高级后台</a>' not in rd(p)
      and (('已合并为一个入口' in rd(p) and '系统后台' in rd(p)) if not p.split('/')[-1].startswith('admin.')
           else ('一个后台' in rd(p) and 'data-tab="adv"' in rd(p) and '高级设置' in rd(p)))]
chk(len(hits)==12,'12 份页面副本（4 目录 × ap/wds/admin）R402 合一口径：零并列高级后台 / 唯一系统后台入口 / admin 内高级设置页签：%d'%len(hits))
adm=[p for p in pages if p.split('/')[-1].startswith('admin.')]
chk(len(adm)==4 and all('一个后台' in rd(p) and '切换模式' in rd(p) and '高级设置' in rd(p)
    and '不再有第二个并列后台入口' in rd(p) for p in adm),
    '4 份 admin 页（含 6.18 .ut）均有一行 R402 合一说明，回答「是不是重复了」')
# ---- 4. R374 模板仍在（皮肤有落点）+ 两仓零动作 ----
chk(os.path.isfile('package/ztjm-suite/files/usr/lib/lua/luci/view/themes/ztjm/header.htm'),
    'R374 themes/ztjm/header.htm 随包，mediaurlbase 归一后 Lua dispatcher 找得到')
chk('固件仓零动作' in rd('package/ztjm-suite/Makefile'),'固件仓零动作口径保留')
chk('verify-r392-luci-skin.sh' in LC and '== 100.' in LC,'第 100 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R392 复核通过：mediaurlbase 唯一写者 + 五形态实桩幂等（含 6.18 ucode / 5.4 最小模板双零归一） + 引擎兜底 + 12 页术语 + 两后台不重复 + R374 模板在位')
PY
