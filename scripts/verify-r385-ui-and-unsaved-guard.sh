#!/bin/sh
# R385 · 自检第 93 项：默认 AP 界面 / 后台改模式重启后按角色 / 高级后台按钮 /
#   零跨模式按钮 / 修改设置能保存（6.18 HttpOnly）/ 重启前未保存标红拦截
set -u
cd "$(dirname "$0")/.." || exit 1
python3 - <<'PY'
import os,re,sys,glob,tempfile,subprocess,shutil,hashlib
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
CGI=rd('package/ztjm-suite/files/www/cgi-bin/ztjm-entry')
ENG=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
ROLEJS=rd('package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js')
JS3=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
     'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
     'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
CSS3=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
      'resources-5.4/resources/luci-static/ztjm/css/cascade.css',
      'resources-6.18/resources/luci-static/ztjm/css/cascade.css']
J=rd(JS3[0]); LG=rd('修改日志.md'); RM=rd('README.md'); LIST='firmware-integration/最新配置与设置清单-R385.md'
# ---- 1. 根入口真值 + 重启后角色保留 ----
chk('INTENT=0' in CGI and 'cat "$STATE/role"' in CGI
    and '*)             TGT=/luci-static/ztjm/ap.htm' in CGI
    and 'master|client) TGT=/luci-static/ztjm/wds.htm' in CGI,
    '首刷/裸根按 role 分流：ap/未知→ap.htm，master|client→wds.htm')
chk('apply "$1" 1 0' in ENG and 'echo "$role" > "$ROLE"' in ENG
    and '/etc/ztjm/' in rd('package/ztjm-role/files/lib/upgrade/keep.d/ztjm')
    and 'apply "$r" 0 0 1' in ENG,
    '后台改模式即 apply 写 role；/etc/ztjm/ 升级保留、boot 按 role 收敛 → 重启后对应界面')
# ---- 2. 9 份页面副本按钮矩阵 ----
G=[('5.4 www','package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/',{'ap':'ap.htm','wds':'wds.htm','admin':'admin.htm'}),
   ('5.4 view','package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/',{'ap':'ap.htm','wds':'wds.htm','admin':'admin.htm'}),
   ('5.4 快照','resources-5.4/resources/luci-static/ztjm/',{'ap':'ap.htm','wds':'wds.htm','admin':'admin.htm'}),
   ('6.18 快照','resources-6.18/resources/luci-static/ztjm/',{'ap':'ap.ut','wds':'wds.ut','admin':'admin.ut'})]
bad=[]
for gn,base,fs in G:
    a,w,adm=[rd(base+fs[k]) for k in ['ap','wds','admin']]
    if 'wds.htm' in a or 'data-ztjm-role="master"' in a: bad.append(gn+' AP 页混入 WDS 按钮')
    if 'ap.htm' in w or 'data-ztjm-role="ap"' in w: bad.append(gn+' WDS 页混入 AP 按钮')
    for nm,t in [('AP',a),('WDS',w),('后台',adm)]:
        if 'admin.htm' not in t: bad.append(gn+' '+nm+' 页缺系统后台入口')
        # R402：系统后台与高级后台合一，AP/WDS 页只留一个入口且零 /cgi-bin/luci 并列链接；
        # 高级功能收进 admin 的 adv 页签（打开高级设置按钮仍指向 /cgi-bin/luci/）。
        if nm in ('AP','WDS') and ('/cgi-bin/luci/' in t or '>高级后台</a>' in t):
            bad.append(gn+' '+nm+' 页仍有并列高级后台入口')
        if nm=='后台' and ('data-pane="adv"' not in t or '打开高级设置' not in t):
            bad.append(gn+' 后台缺高级设置页签')
        if '已合并为一个入口' not in t and '一个后台' not in t:
            bad.append(gn+' '+nm+' 页缺 R402 合一口径说明')
    if 'ap.htm' not in adm or 'wds.htm' not in adm: bad.append(gn+' 后台未同时放行 AP/WDS')
    if 'data-ztjm-role="ap"' not in adm: bad.append(gn+' 后台缺三模式切换枢纽')
chk(not bad,'9 份页面副本：AP/WDS 零跨模式按钮 + 各有高级后台/系统后台 + 后台唯一枢纽 '+str(bad))
# ---- 3. 保存链路与 6.18 登录闸 ----
chk('function adminAuthed' in ROLEJS and 'window.ZTJM_DATA.system' in ROLEJS
    and 'sysauth(?:_http)?=' in ROLEJS,
    'ztjm-role.js 登录闸认服务端 system.authed 真值 + 双名 cookie（6.18 HttpOnly 也能改能存）')
chk('cfgsave) cfgsave' in ENG and 'uci commit ztjm' in ENG and ': > "$USERCFG"' in ENG
    and 'data-cfg-save' in rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/admin.htm'),
    '配置保存链路：后台保存钮 → cfgsave → uci commit + 用户标记（开机不回滚）')
# ---- 4. 未保存标红与重启拦截（三份 JS/CSS 一致 + 静态断言）----
chk(len(set(h(p) for p in JS3))==1 and len(set(h(p) for p in CSS3))==1,
    '三份 ztjm.js / 三份 cascade.css 逐字节一致')
chk('function cfgUnsavedGuard()' in J and 'if (cfgUnsavedGuard()) return;' in J
    and "window.addEventListener('beforeunload'" in J,
    '重启按钮先拦截未保存项；离开/刷新也标红挽留')
chk('.cfg-in.is-dirty{border-color:var(--uf-tone-bad)' in rd(CSS3[0])
    and '.cfg-dirty.is-on{display:inline-flex}' in rd(CSS3[0])
    and '.cfg-out.is-err{color:var(--uf-tone-bad)' in rd(CSS3[0]),
    '未保存项三处标红：徽标 / 输入框 / 输出区')
# ---- 5. node 实桩：真跑 cfgUnsavedGuard 与重启点击回调 ----
node=subprocess.run(['node','-'],capture_output=True,text=True,input=r'''
const fs=require('fs'),vm=require('vm');
const J=fs.readFileSync('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js','utf8');
let ok=true; function chk(c,m){console.log((c?'OK  ':'FAIL ')+m);if(!c)ok=false;}
const a=J.indexOf('  var cfgOrig ='), b=J.indexOf('  function ip2int(');
const seg=J.slice(a,b);                       // cfgEls / cfgDirtyCount / cfgBadge / cfgUnsavedGuard
chk(seg.includes('cfgUnsavedGuard'),'可复验：脏标记函数段完整抽出');
const rbA=J.indexOf('    var rb = cfgEls().reboot;'), rbB=J.indexOf('    /* 从其它页带',rbA);
const rbSeg=J.slice(rbA,rbB);                 // 重启按钮 click 回调
function el(v){return {value:v,textContent:'',title:'',className:'',classList:{toggle:function(c,on){this._on=on;},add:function(){},remove:function(){}},addEventListener:function(e,f){this._fn=f;},style:{},dataset:{cfgKey:'k'}};}
function env(orig,val){
  const badge=el(''), out=el(''), input=el(val), reboot=el(''); input.dataset.cfgKey='k';
  const ctx={console,window:{confirm:function(){ctx._confirm=(ctx._confirm||0)+1;return true;},addEventListener:function(){}},
    document:{},XMLHttpRequest:function(){ctx._xhr=(ctx._xhr||0)+1;},
    $:function(s){return s==='[data-cfg-dirty]'?badge:(s==='[data-cfg-out]'?out:(s==='[data-cfg-save]'?el(''):(s==='[data-cfg-reboot]'?reboot:null)));},
    $$:function(s){return s==='[data-cfg-key]'?[input]:[];},
    gateAllow:function(){return true;},gateDeny:function(){},cfgSaving:false};
  vm.createContext(ctx); vm.runInContext(seg+'\n'+rbSeg,ctx);
  ctx.cfgOrig={k:orig}; ctx.cfgLoaded=true;   // seg 内 var cfgOrig={} 先声明，再写真值
  return {ctx,badge,out,input,reboot};
}
// 形态① 有 1 条未保存：标红三处 + 重启被拦（不发 XHR、不弹 confirm）
let E=env('A','B');
let n=E.ctx.cfgDirtyCount();
chk(n===1,'实桩 ① 改一个值 → 未保存计数 1');
chk(E.ctx.cfgUnsavedGuard()===true,'实桩 ① cfgUnsavedGuard 拦下');
chk(E.badge.textContent==='未保存 1 条'&&E.badge.classList._on===true&&E.badge.title.includes('会丢失'),
    '实桩 ① 红徽显示且 title 点明会丢失');
chk(E.out.className==='cfg-out is-err'&&E.out.textContent.includes('请先点「保存」再重启'),'实桩 ① 红字输出提示先保存再重启');
chk(E.input.classList._on===true,'实桩 ① 输入框标 is-dirty（CSS 红框）');
E.reboot._fn();
chk(!E.ctx._xhr&&!E.ctx._confirm,'实桩 ① 点重启：不发重启请求、不弹确认（未保存配置零丢失）');
// 形态② 全部保存：不拦，正常走 confirm + 发重启请求
E=env('A','A'); E.reboot._fn();
chk(E.ctx._confirm===1&&E.ctx._xhr===1,'实桩 ② 无未保存项：正常确认并重启');
// 形态③ beforeunload 段存在且只认脏项
chk(J.includes("ev.returnValue = msg")&&J.includes('cfgDirtyCount() > 0'),'实桩 ③ 离开页面挽留只在有脏项时触发');
if(!ok)process.exit(1);
''')
for l in node.stdout.strip().splitlines():
    if l.startswith('OK') or l.startswith('FAIL'):
        chk(l.startswith('OK'),l[4:] if l.startswith('OK  ') else l)
if node.returncode!=0: chk(False,'node 实桩整体跑通（'+node.stderr[:120]+'）')
# ---- 6. 根入口 CGI 端到端实桩（首刷 / 改模式重启后 / 后台意图）----
T=tempfile.mkdtemp(prefix='ztjm-r385-')
try:
    ST=T+'/state'; os.makedirs(ST); W=T+'/www'; os.makedirs(W+'/luci-static/ztjm')
    for pg in ['ap','wds','admin']: open(W+'/luci-static/ztjm/'+pg+'.htm','w').write('<html>ztjm</html>')
    c=CGI.replace('STATE=/etc/ztjm','STATE='+ST).replace('WWW=/www','WWW='+W)
    cp=T+'/entry'; open(cp,'w').write(c); os.chmod(cp,0o755)
    def go(cookie='',qs='',role=None):
        if role is None:
            if os.path.exists(ST+'/role'): os.remove(ST+'/role')
        else: open(ST+'/role','w').write(role+'\n')
        r=subprocess.run(['sh',cp],capture_output=True,text=True,
            env=dict(os.environ,HTTP_COOKIE=cookie,QUERY_STRING=qs))
        m=re.search(r'Location: (\S+)',r.stdout); return (m.group(1) if m else ''),r.stdout
    chk(go('')[0]=='/luci-static/ztjm/ap.htm','实桩 首刷输 IP 未登录 → 默认 AP 界面（不登录）')
    chk(go('',role='master')[0]=='/luci-static/ztjm/wds.htm','实桩 后台改 WDS 主 + 重启后输 IP → WDS 界面')
    chk(go('',role='client')[0]=='/luci-static/ztjm/wds.htm','实桩 后台改 WDS 客 + 重启后输 IP → WDS 界面（IP .242）')
    chk(go('',role='ap')[0]=='/luci-static/ztjm/ap.htm','实桩 切回 AP + 重启后输 IP → AP 界面')
    chk(go('',qs='admin=1')[0]=='/cgi-bin/luci','实桩 点系统后台/高级后台未登录 → 一次 LuCI 登录页')
    chk(go('sysauth_http=stub',qs='admin=1')[0]=='/luci-static/ztjm/admin.htm',
        '实桩 6.18 sysauth_http(HttpOnly) 登录后 → 系统后台')
finally: shutil.rmtree(T,ignore_errors=True)
# ---- 7. 文档与不变量 ----
chk(os.path.isfile(LIST) and 'R385 定稿' in rd(LIST),'最新配置与设置清单 R385 在位')
chk('## 🟢 R385 本轮修复介绍' in RM and '高级后台' in RM,'主页 R385 修复介绍在位')
chk('## R385 ·' in LG and '| R385 | 现行 |' in LG and '## R405 · 唯一日志（现行）' in LG,
    '唯一日志 R385 要点 / 变更历史 / 现行节')
chk('R385' in rd('scripts/gen-release-notes.sh'),'发版说明同步 R385')
chk('verify-r385-ui-and-unsaved-guard.sh' in rd('scripts/local-check.sh'),'第 93 项护栏已挂 local-check')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R385 复核通过：默认 AP 界面 / 重启后按角色 / 高级后台与零跨模式按钮 / 6.18 能改能存 / 未保存标红拦截 / 清单与主页 全部可复验')
PY
