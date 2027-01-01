#!/bin/sh
# R386 · 自检第 94 项：高级后台术语 / 切换即自动保存并重启生效 /
#   WDS 客真实 IP 提示 / AP 局域网 DHCP 提示 / 未保存防丢闸 / node 真跑切换回调
set -u
cd "$(dirname "$0")/.." || exit 1
python3 - <<'PY'
import os,re,sys,glob,subprocess,hashlib
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
RJ=rd('package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js')
Z=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
LG=rd('修改日志.md'); RM=rd('README.md')
LIST='firmware-integration/最新配置与设置清单-R386.md'
GEN=rd('scripts/gen-release-notes.sh'); LED=rd('scripts/patch-ledger.json')
CGI=rd('package/ztjm-suite/files/www/cgi-bin/ztjm-entry')
PAGES=[p for base,ext in [('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm','.htm'),
        ('package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm','.htm'),
        ('resources-5.4/resources/luci-static/ztjm','.htm'),
        ('resources-6.18/resources/luci-static/ztjm','.ut')]
       for p in glob.glob(base+'/*'+ext) if os.path.basename(p).split('.')[0] in ('ap','wds','admin')]
# ---- 1. 术语：高级后台 = OpenWrt 系统界面 ----
chk(all('>高级后台</a>' not in rd(p) for p in PAGES)
    and all('title="系统后台（含切换模式与高级设置，已合并为一个入口）"' in rd(p) for p in PAGES if not p.endswith(('admin.htm','admin.ut')))
    and all('一个后台' in rd(p) and 'data-tab="adv"' in rd(p) and '打开高级设置' in rd(p)
            and '/cgi-bin/luci/' in rd(p) for p in PAGES if p.endswith(('admin.htm','admin.ut'))),
    '12 份页面副本：R402 两后台合一（零并列高级后台链接 / 系统后台内含高级设置页签 = OpenWrt 系统界面）')
chk('admin.htm' in rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm')
    and '系统后台' in rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm'),
    '「系统后台」= ZTJM admin.htm 唯一后台，切换模式与高级设置均为其内页签')
chk('/cgi-bin/luci/' in RM and '高级后台' in LG and os.path.isfile(LIST) and 'OpenWrt 系统界面' in rd(LIST),
    'R375 边界与唯一日志/清单均写明 OpenWrt 系统界面口径')
# ---- 2. 切换：自动保存 + 自动重启生效（提示前置）----
chk('var COMMON' in RJ and '切换后会自动保存该模式（写入配置），并自动重启一次使其生效' in RJ
    and '确定立即切换并重启生效？' in RJ,
    '切换确认文案：自动保存该模式 + 自动重启一次才生效（前置提示，不是切完才说）')
chk('if (unsavedBlocked()) return;' in RJ and 'confirmNow();\n\t\t\t\t\t\t\trebootToApply(m);' in RJ,
    '成功后先解除 30s 回滚看门狗，再自动重启；切换前先过未保存防丢闸')
chk('function unsavedBlocked()' in RJ and 'window.ztjmCfgUnsavedGuard' in RJ
    and 'window.ztjmCfgUnsavedGuard = cfgUnsavedGuard' in Z,
    '复用 R385 标红防丢闸：自动重启前不会丢未保存设置')
chk('?reboot=1' in RJ and 'x.open(\'POST\', API_ROLE + \'?reboot=1\', true)' in RJ,
    '重启走与 ztjm.js 同口径的 POST + CGI admin_gate，不新增常驻/轮询')
# ---- 3. WDS 客户端真实 IP / AP 局域网 DHCP ----
chk('var IP_AP_MASTER = \'172.10.10.241/22\', IP_CLIENT = \'172.10.10.242/22\'' in RJ
    and '本机真实 IP 变为 ' in RJ and 'http://172.10.10.242 访问管理页' in RJ
    and 'http://172.10.10.242 访问 WDS 客户端界面' in RJ
    and '172.10.10.10~250、掩码 255.255.252.0、网关 172.10.10.241' in RJ,
    'WDS 客提示真实 IP .242/22 + 电脑同段设置 + 新访问地址（切换前与重启前各一次）')
chk('局域网需有 DHCP 服务' in RJ and '本机不发 DHCP' in RJ
    and 'option dhcpd \'0\'' in rd('package/ztjm-role/files/etc/config/ztjm'),
    'AP 提示局域网需有 DHCP 服务（本机出厂关 DHCP 服务端，口径一致）')
AP=[p for p in PAGES if p.endswith(('ap.htm','ap.ut'))]
chk(len(AP)==4 and all('data-ztjm-dhcp-hint' in rd(p) and '局域网需有 DHCP 服务' in rd(p) for p in AP),
    '4 份 AP 页副本有常驻 DHCP 提示（AP 模式下随时可见）')
# ---- 4. node 实桩：真跑 ztjm-role.js 切换回调 ----
node=subprocess.run(['node','-'],capture_output=True,text=True,input=r'''
const fs=require('fs'),vm=require('vm');
const SRC=fs.readFileSync('package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js','utf8');
let ok=true; function chk(c,m){console.log((c?'OK  ':'FAIL ')+m);if(!c)ok=false;}
function btn(m){const o={getAttribute:a=>a==='data-ztjm-role'?m:null,addEventListener:(e,f)=>{o._f=f;}};return o;}
function env(opts){
  const btns=[btn('master'),btn('client'),btn('ap')], reqs=[], toasts=[], confirms=[];
  const body={getAttribute:a=>a==='data-ztjm-scope'?'admin':null,appendChild:d=>{toasts.push(d.textContent);}};
  const document={body,documentElement:{hasAttribute:()=>false},cookie:'sysauth_http=stub',
    querySelectorAll:s=>s==='[data-ztjm-role]'?btns:[],createElement:()=>({style:{cssText:''},remove:()=>{}}),
    readyState:'complete',addEventListener:()=>{}};
  const sessionStorage={getItem:k=>k==='ztjm-admin-ok'?'1':null,setItem:()=>{}};
  const ctx={document,sessionStorage,console,
    window:{confirm:m=>{confirms.push(m);return opts.confirm!==false;},addEventListener:()=>{},
      ZTJM_DATA:{system:{authed:true}},ztjmCfgUnsavedGuard:()=>!!opts.unsaved},
    setTimeout:f=>f(),clearTimeout:()=>{},setInterval:()=>0,
    XMLHttpRequest:function(){this.open=(m,u)=>{this._m=m;this._u=u;};this.setRequestHeader=()=>{};
      this.send=b=>{reqs.push({m:this._m,u:this._u,b:b});
        if(this.onreadystatechange){this.readyState=4;this.status=200;
          this.responseText=(this._u==='/ubus')?'{"jsonrpc":"2.0","id":1,"result":[0,{"ok":true}]}':'{"ok":true}';
          this.onreadystatechange();}};}};
  ctx.window.window=ctx.window;
  vm.createContext(ctx); vm.runInContext(SRC,ctx);
  return {ctx,btns,reqs,toasts,confirms};
}
// 形态① 有未保存设置：标红闸拦下，零 confirm / 零请求（自动重启不会丢配置）
let E=env({unsaved:true}); E.btns[1]._f({preventDefault:()=>{}});
chk(E.confirms.length===0&&E.reqs.length===0,'实桩 ① 有未保存设置 → 切换与自动重启被拦，配置零丢失');
chk(E.toasts.some(t=>t&&t.includes('请先点「保存」再切换')),'实桩 ① 明确标红提示先保存再切换');
// 形态② 切 WDS 客：确认文案含真实 IP / 自动保存 / 自动重启
E=env({}); E.btns[1]._f({preventDefault:()=>{}});
const tip=E.confirms[0]||'';
chk(tip.includes('172.10.10.242/22')&&tip.includes('http://172.10.10.242')&&tip.includes('255.255.252.0'),
    '实桩 ② 切 WDS 客前置提示真实 IP .242 + 同段设置 + 新访问地址');
chk(tip.includes('自动保存该模式')&&tip.includes('自动重启一次使其生效'),'实桩 ② 前置写明自动保存 + 自动重启才生效');
chk(E.reqs.some(r=>r.u==='/cgi-bin/ztjm-role?confirm=1'||r.u==='/ubus'),'实桩 ② 成功回调先解除 30s 回滚看门狗');
chk(E.reqs.some(r=>r.m==='POST'&&r.u==='/cgi-bin/ztjm-role?reboot=1'),'实桩 ② 自动发一次重启请求使模式生效');
chk(E.toasts.some(t=>t&&t.includes('http://172.10.10.242')&&t.includes('模式已自动保存')),
    '实桩 ② 重启前再报一次客户端真实访问地址');
// 形态③ 切 AP：确认文案带局域网 DHCP 提示
E=env({}); E.btns[2]._f({preventDefault:()=>{}});
chk((E.confirms[0]||'').includes('局域网需有 DHCP 服务')&&(E.confirms[0]||'').includes('本机不发 DHCP'),
    '实桩 ③ 切 AP 前置提示局域网需有 DHCP 服务');
chk(E.reqs.some(r=>r.m==='POST'&&r.u==='/cgi-bin/ztjm-role?reboot=1'),'实桩 ③ AP 切换同样自动重启生效');
// 形态④ 用户取消确认：不切换、不重启
E=env({confirm:false}); E.btns[1]._f({preventDefault:()=>{}});
chk(E.reqs.length===0,'实桩 ④ 取消确认 → 零切换零重启');
if(!ok)process.exit(1);
''')
for l in node.stdout.strip().splitlines():
    if l.startswith('OK  ') or l.startswith('FAIL '): chk(l.startswith('OK  '),l[4:])
if node.returncode!=0: chk(False,'node 实桩整体跑通（'+node.stderr[:120]+'）')
# ---- 5. 不变量 ----
chk(subprocess.run(['node','--check','package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js'],capture_output=True).returncode==0,
    'ztjm-role.js node --check 通过')
chk('INTENT=0' in CGI and 'master|client) TGT=/luci-static/ztjm/wds.htm' in CGI,
    '根入口按 role 分流未动（重启后才进对应模式界面）')
JS3=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
     'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
     'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
CSS3=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
      'resources-5.4/resources/luci-static/ztjm/css/cascade.css',
      'resources-6.18/resources/luci-static/ztjm/css/cascade.css']
chk(len(set(h(p) for p in JS3))==1 and len(set(h(p) for p in CSS3))==1,
    '三份 JS / 三份 CSS 逐字节一致（唯一主心跳与标红样式未破）')
# ---- 6. 文档与交付 ----
chk(os.path.isfile(LIST) and 'R386' in rd(LIST),'最新配置与设置清单 R386 在位')
chk('## 🟢 R386 本轮修复介绍' in RM,'主页 R386 修复介绍在位')
chk('## R386 ·' in LG and '| R386 | 现行 |' in LG and '## R405 · 唯一日志（现行）' in LG,
    '唯一日志 R386 要点 / 变更历史 / 现行节')
HIST=rd('docs/更新日志-完整历史.md')
chk('R386' in HIST and '"R386"' in LED,'发版说明与补丁台账同步 R386')
chk('verify-r386-mode-switch-reboot-prompt.sh' in rd('scripts/local-check.sh'),'第 94 项护栏已挂 local-check')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R386 复核通过：高级后台术语 / 自动保存并重启生效 / WDS 客真实 IP / AP 局域网 DHCP / 防丢闸 / 真跑切换回调 全部可复验')
PY
