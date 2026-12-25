#!/bin/sh
# R379 · 6.18 登录循环最后一跳 护栏（node 真跑前端接管 + 路径纠偏四形态）
set -u
cd "$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)" || exit 1
fail=0
chk(){ if [ "$1" = 0 ]; then echo "OK  $2"; else echo "FAIL $2"; fail=1; fi; }
L=package/ztjm-suite/files/www/luci-static/ztjm/login.htm
J=package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js
C=package/ztjm-suite/files/www/cgi-bin/ztjm-entry
G=scripts/gen-release-notes.sh
RM=README.md
LG=修改日志.md
grep -q 'id="ztjm-login-form"' "$L" && grep -q 'name="redir" value="/cgi-bin/ztjm-entry?admin=1"' "$L"; chk $? "login.htm 前端接管挂钩在位，且 redir 字段保留（护栏锚点 + 原生 submit 兜底）"
grep -q "fetch('/cgi-bin/luci'" "$L" && grep -q "redirect:'manual'" "$L" && grep -q "credentials:'same-origin'" "$L"; chk $? "fetch 同表单提交 LuCI sysauth（redirect:manual / same-origin），不改服务端鉴权"
grep -q "location.replace('/cgi-bin/ztjm-entry?admin=1')" "$L"; chk $? "登录成功后前端自己跳显式后台入口，不赌 ucode LuCI redir / Referer"
grep -q "r.type==='opaqueredirect'||r.status===0||r.status===302" "$L" && grep -q '账号或密码错误，请重试' "$L"; chk $? "仅 302/opaqueredirect 判成功；200 登录失败留本页提示，不跳出去成新回环"
grep -q 'window.fetch||!window.FormData' "$L" && grep -q 'f.submit()' "$L"; chk $? "fetch 不可用回退原生 submit（带 redir 兜底）"
grep -q 'ztjmLuciPathGuard()' "$J" && grep -q "location.pathname !== '/cgi-bin/luci'" "$J" && grep -q "sessionStorage.setItem(k, '1')" "$J"; chk $? "ztjm.js 一次性 /cgi-bin/luci 路径纠偏（挂 requireLogin 开头、只纠一次）"
grep -q 'ztjmLuciPathGuard();' "$J" && [ "$(grep -c '^\s*function ztjmLuciPathGuard' "$J")" = 1 ]; chk $? "纠偏函数唯一且真被调用（零新增请求/定时器/常驻）"
grep -q 'case "${HTTP_COOKIE:-}" in' "$C" && grep -q '\*sysauth=\*|\*sysauth_http=\*' "$C" && grep -q '\*admin=1\*' "$C"; chk $? "入口 CGI 双名 cookie + admin=1 后台优先不变（A/B 只是让它真正有机会跑）"
grep -q '登录循环最后一跳（R379）' "$G" && grep -q 'ztjm-entry?admin=1' "$G"; chk $? "发版说明写明 6.18 最后一跳根因 + 直达后台命令"
grep -q '登录循环（R379）' "$RM"; chk $? "README 安装须知同款口径"
! grep -q 'redir=' "$J"; chk $? "ztjm.js 不引入第二套登录跳转（单写者）"
S=$(sha256sum < firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh | cut -d' ' -f1)
[ "$S" = 9f937a9f197ec1bae97308971c3d4fc3bcebb45865d352b25e1916cd5f70b410 ]; chk $? "6.18 接线主件 sha 不变（固件仓 6 处锚点不动）"
grep -q '## R379 ·' "$LG" && grep -q '| R379 | 现行 |' "$LG" && grep -q '## R381 · 唯一日志（现行）' "$LG"; chk $? "唯一日志 R379 段保留 / 现行节按轮次推进到 R381（要点/变更历史/现行节）"
grep -q 'verify-r379-login-handoff.sh' scripts/local-check.sh; chk $? "第 87 项护栏已挂 local-check"
# ---- node 实桩：真跑 login.htm 接管脚本 + ztjm.js 纠偏函数 ----
node <<'JS' || fail=1
const fs=require('fs'),vm=require('vm');
const L=fs.readFileSync('package/ztjm-suite/files/www/luci-static/ztjm/login.htm','utf8');
const J=fs.readFileSync('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js','utf8');
let ok=true;
function chk(c,m){console.log((c?'OK  ':'FAIL ')+m);if(!c)ok=false;}
// 抽 login.htm 尾部 <script>（含 R379 接管）
const scripts=[...L.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m=>m[1]);
const loginCode=scripts.find(s=>s.includes("getElementById('ztjm-login-form'"));
chk(!!loginCode,'可复验：login.htm 接管脚本可完整抽出');
// 抽 ztjm.js 的 ztjmLuciPathGuard 函数
const a=J.indexOf('function ztjmLuciPathGuard()'), b=J.indexOf('\n  }',a)+4;
const guardCode=J.slice(a,b);
chk(guardCode.includes('ztjmLuciPathGuard')&&guardCode.includes('sessionStorage'),'可复验：ztjm.js 纠偏函数可完整抽出');
function env(opts){
  const jumps=[],store={},calls=[];
  const form={_fn:null,addEventListener:(e,fn)=>{form._fn=fn;},submit:()=>calls.push('native-submit')};
  const hint={textContent:''};
  const document={documentElement:{hasAttribute:()=>!!opts.noAuth},
    getElementById:id=>id==='ztjm-login-form'?form:null,
    querySelector:s=>s==='.lg-submit'?hint:(s==='[data-lg-eye]'?{addEventListener:()=>{}}:(s==='[data-lg-pwd]'?{getAttribute:()=>'password',setAttribute:()=>{}}:null))};
  const sessionStorage={getItem:k=>(k in store?store[k]:null),setItem:(k,v)=>store[k]=String(v),removeItem:k=>delete store[k]};
  const location={pathname:opts.pathname||'/luci-static/ztjm/login.htm',replace:u=>jumps.push(u)};
  const ctx={document,window:{},location,sessionStorage,console};
  if(opts.fetch!==false) ctx.window.fetch=(u,o)=>{calls.push({url:u,opt:o});return Promise.resolve(opts.resp);};
  if(opts.formData!==false) ctx.window.FormData=function(f){this.f=f;};
  // login.htm 脚本用裸 fetch / FormData / location / sessionStorage
  ctx.fetch=ctx.window.fetch; ctx.FormData=ctx.window.FormData;
  vm.createContext(ctx);
  return {ctx,jumps,store,calls,form,hint};
}
async function main(){
  // 形态 1：登录成功 302 / opaqueredirect → 前端直达 ?admin=1
  let E=env({resp:{type:'opaqueredirect',status:0}});
  vm.runInContext(loginCode,E.ctx);
  chk(typeof E.form._fn==='function','实桩 ① 接管脚本注册 submit 监听');
  E.form._fn({preventDefault:()=>{}});
  await new Promise(r=>setImmediate(r));
  chk(E.jumps.length===1&&E.jumps[0]==='/cgi-bin/ztjm-entry?admin=1','实桩 ① 302/opaqueredirect → 前端直达 /cgi-bin/ztjm-entry?admin=1（不赌 redir/Referer）');
  chk(E.calls[0].opt.redirect==='manual'&&E.calls[0].opt.credentials==='same-origin'&&E.calls[0].opt.method==='POST'
      &&E.calls[0].opt.body.f===E.form&&E.calls[0].url==='/cgi-bin/luci','实桩 ① fetch 参数：POST 同表单 / manual / same-origin（Set-Cookie 仍由浏览器落 sysauth_http）');
  chk(E.store['ztjm-login-redirect']==='1','实桩 ① 写 ztjm-login-redirect 标记（requireLogin 只跳一次口径）');
  // 形态 1b：302 普通 status
  E=env({resp:{type:'basic',status:302}}); vm.runInContext(loginCode,E.ctx); E.form._fn({preventDefault:()=>{}});
  await new Promise(r=>setImmediate(r));
  chk(E.jumps[0]==='/cgi-bin/ztjm-entry?admin=1','实桩 ①b status=302 也直达后台入口');
  // 形态 2：登录失败 200 + 登录页 → 留本页，不跳出去成回环
  E=env({resp:{type:'basic',status:200}}); vm.runInContext(loginCode,E.ctx); E.form._fn({preventDefault:()=>{}});
  await new Promise(r=>setImmediate(r));
  chk(E.jumps.length===0&&E.hint.textContent==='账号或密码错误，请重试','实桩 ② 200 登录失败：零跳转 + 明确提示，不形成新回环');
  // 形态 3：fetch 不可用 → 不注册监听，回退原生 submit（redir 兜底）
  E=env({fetch:false}); vm.runInContext(loginCode,E.ctx);
  chk(E.form._fn===null,'实桩 ③ fetch 不可用：不接管，浏览器原生 submit 带 redir 兜底');
  // 形态 4：/cgi-bin/luci 路径纠偏只一次
  E=env({pathname:'/cgi-bin/luci'});
  vm.runInContext(guardCode+'\nztjmLuciPathGuard();',E.ctx);
  chk(E.jumps.length===1&&E.jumps[0]==='/cgi-bin/ztjm-entry?admin=1','实桩 ④ /cgi-bin/luci 被渲染成 ztjm/ap 时纠偏到后台入口');
  E.jumps.length=0; vm.runInContext('ztjmLuciPathGuard();',E.ctx);
  chk(E.jumps.length===0,'实桩 ④ 第二次不再纠偏（标记只一次，绝不形成新回环）');
  // 形态 4b：正常静态页路径零动作
  E=env({}); vm.runInContext(guardCode+'\nztjmLuciPathGuard();',E.ctx);
  chk(E.jumps.length===0,'实桩 ④b 正常 /luci-static/ztjm/*.htm 路径零动作');
  // 形态 4c：data-no-auth 不生效
  E=env({pathname:'/cgi-bin/luci',noAuth:true}); vm.runInContext(guardCode+'\nztjmLuciPathGuard();',E.ctx);
  chk(E.jumps.length===0,'实桩 ④c data-no-auth 形态不纠偏（固件仓自定义入口）');
  if(!ok)process.exit(1);
  console.log('R379 node 实桩全过');
}
main().catch(e=>{console.error(e);process.exit(1)});
JS
[ "$fail" = 0 ] && echo "R379 护栏全过" || echo "R379 护栏有 FAIL"
exit "$fail"
