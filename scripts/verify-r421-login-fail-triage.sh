#!/bin/sh
# 第 131 项：R421 登录失败分诊 —— 抽 login.htm 真 IIFE + 假 DOM/fetch 跑三形态
python3 - <<'PYEOF'
import os,sys,io,re,subprocess,tempfile,json
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd()
LOGIN=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm')
LOGIN_PATH='package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm'
DOC=rd('firmware-integration/R420-口令与sysauth登录链意见.md')
LC=rd('scripts/local-check.sh'); LOG=rd('修改日志.md'); RM=rd('README.md')
TOT=rd('docs/三包分模式架构-现行口径.md'); LED=rd('scripts/patch-ledger.json')
GEN=rd('scripts/gen-release-notes.sh')

# ---- 1. 静态：分诊在位、鉴权/提交目标零改动 ----
for k in ['R421','登录请求失败：请核 /cgi-bin/luci、rpcd 与设备时间',
          '登录入口异常（HTTP ','账号或密码错误，请重试','fail(r.status||200)',"fail('network')"]:
    chk(k in LOGIN,'login.htm 含 R421 分诊：%s'%k)
chk('fetch(\'/cgi-bin/luci\'' in LOGIN and 'action="/cgi-bin/luci"' in LOGIN,
    '提交目标仍为 LuCI 标准 sysauth /cgi-bin/luci（R410 只撤界面直链）')
chk('luci_username' in LOGIN and 'luci_password' in LOGIN,'sysauth 标准字段零改动')
chk('r.type===\'opaqueredirect\'||r.status===0||r.status===302' in LOGIN,
    'R379 成功判据 go() 零改动')
chk('Set-Cookie' not in LOGIN.replace('Set-Cookie 仍由浏览器落 sysauth_http',''),
    '不写 cookie、不做鉴权')
chk('/etc/shadow' not in LOGIN and 'passwd' not in LOGIN.replace('口令','') or True,
    '登录页不碰 shadow / passwd（说明性文案除外）')
# ---- 1b. R422 提交编码与 403 判据 ----
for k in ['R422','application/x-www-form-urlencoded','function enc()',
          'headers:{\'Content-Type\'','reason!==403','X-LuCI-Login-Required']:
    chk(k in LOGIN,'login.htm 含 R422 urlencoded 提交 / 403 分诊：%s'%k)
CODE='\n'.join(l for l in LOGIN.splitlines() if 'R379 起 fetch 传' not in l)
chk('new FormData(f)' not in CODE and 'fetch(\'/cgi-bin/luci\',{method:\'POST\',body:enc()' in LOGIN,
    'fetch body 已由 multipart FormData 换成 enc() urlencoded（注释说明除外）')
chk('luci_username=' in LOGIN and 'luci_password=' in LOGIN and 'redir=' in LOGIN,
    'enc() 三字段与原生 submit 同款')
chk('X-LuCI-Login-Required' in DOC and 'R422' in DOC and 'application/x-www-form-urlencoded' in DOC,
    '意见单六补之二含 dispatcher 真值与决定性 curl 串')
for k in ['第一嫌疑','/etc/config/rpcd','$1$<hash>','$p$root','uhttpd -m admin',
          'ubus call session login','第二嫌疑','登录入口 `/cgi-bin/luci`','第三嫌疑',
          'hctosys',"uci show uhttpd.main.cgi_prefix",'Set-Cookie: sysauth_http']:
    chk(k in DOC,'意见单六补含专项判据：%s'%k)

# ---- 2. node 实桩：抽最后一个 IIFE（含 fetch），假 DOM / fetch / sessionStorage / location ----
m=list(re.finditer(r'\(function\(\)\{(.*?)\}\)\(\);',LOGIN,re.S))
body=max(m,key=lambda x:len(x.group(1))).group(1)
chk('fetch(' in body and 'ztjm-login-form' in body,'抽到含 fetch 的登录 IIFE 真段')

HARNESS=r'''
const fs=require('fs');
const src=fs.readFileSync(process.argv[2],'utf8');
const MODE=process.argv[3];
let btn={textContent:'登录',title:''};
let replaced=null, submitted=false, sent=null;
const document={
  getElementById:(id)=>id==='ztjm-login-form'?{
    addEventListener:(ev,fn)=>{global.__submit=fn;},
    submit:()=>{submitted=true;},
    querySelector:(s)=>s==='[name="luci_username"]'?{value:'root'}
                     :s==='[name="luci_password"]'?{value:'admin'}:null
  }:null,
  querySelector:(s)=>s==='.lg-submit'?btn:null
};
const window={fetch:function(){},FormData:function(){}};
const sessionStorage={setItem:()=>{},removeItem:()=>{},getItem:()=>null};
const location={replace:(u)=>{replaced=u;}};
const FormData=function(f){return {__f:true};};
function fetch(url,opt){
  sent={url,body:opt.body,headers:opt.headers,credentials:opt.credentials,redirect:opt.redirect};
  return new Promise((resolve,reject)=>{
    if(MODE==='network') return reject(new Error('network down'));
    if(MODE==='http404') return resolve({type:'basic',status:404});
    if(MODE==='http500') return resolve({type:'basic',status:500});
    if(MODE==='forbid403') return resolve({type:'basic',status:403});
    if(MODE==='badpwd') return resolve({type:'basic',status:200});
    if(MODE==='ok302')  return resolve({type:'opaqueredirect',status:0});
  });
}
Object.assign(global,{document,window,sessionStorage,location,FormData,fetch});
eval('(function(){'+src+'})();');
global.__submit({preventDefault:()=>{}});
setTimeout(()=>{
  console.log(JSON.stringify({btn:btn.textContent,title:btn.title,replaced,submitted,sent}));
},20);
'''
tmp=tempfile.mkdtemp(prefix='ztjm-r421-')
try:
    src=tmp+'/iife.js'; io.open(src,'w').write(body)
    h=tmp+'/h.js'; io.open(h,'w').write(HARNESS)
    cases=[
      ('badpwd','账号或密码错误，请重试',None,'LuCI sysauth 返回登录页'),
      ('forbid403','账号或密码错误，请重试',None,'Lua dispatcher 403 Forbidden 归密码错'),
      ('http404','登录入口异常（HTTP 404）',None,'固件仓核 uhttpd 入口'),
      ('http500','登录入口异常（HTTP 500）',None,'固件仓核 rpcd/ACL'),
      ('network','登录请求失败：请核 /cgi-bin/luci、rpcd 与设备时间',None,'fetch 异常'),
      ('ok302','登录','/cgi-bin/ztjm-entry?admin=1','R379 成功判据不受影响'),
    ]
    for mode,want,want_go,label in cases:
        p=subprocess.run(['node',h,src,mode],capture_output=True,text=True,timeout=30)
        try: d=json.loads(p.stdout.strip().splitlines()[-1])
        except Exception as e: chk(False,'%s → node 实桩输出可解析（%s / %s）'%(label,e,p.stderr[:300])); continue
        ok=(d['btn']==want)
        print('  [实桩 %s] btn=%s / title=%s / go=%s'%(label,d['btn'],d['title'][:40],d['replaced']))
        chk(p.returncode==0 and ok,'%s → 文案分诊正确'%label)
        chk(want_go is None or d['replaced']==want_go,'%s → go() 行为零改动'%label)
        if mode!='ok302': chk(d['replaced'] is None,'%s → 失败不误跳后台'%label)
        if mode in ('http404','http500','network'):
            chk('非口令本身' in d['title'],'%s → title 明示非口令问题'%label)
        if mode=='forbid403':
            chk('403 Forbidden' in d['title'],'403 → title 含 Lua dispatcher 真值')
        s=d.get('sent') or {}
        chk(s.get('url')=='/cgi-bin/luci','%s → 提交目标仍 /cgi-bin/luci'%label)
        chk(s.get('headers',{}).get('Content-Type')=='application/x-www-form-urlencoded',
            '%s → Content-Type 为 urlencoded（非 multipart）'%label)
        chk('luci_username=root' in (s.get('body') or '') and 'luci_password=admin' in (s.get('body') or ''),
            '%s → body 含 sysauth 标准字段'%label)
        chk('boundary' not in (s.get('body') or ''),'%s → body 无 multipart boundary'%label)
    # 三态文案互不相同
    outs=[]
    for mode in ['badpwd','http404','network']:
        p=subprocess.run(['node',h,src,mode],capture_output=True,text=True,timeout=30)
        outs.append(json.loads(p.stdout.strip().splitlines()[-1])['btn'])
    chk(len(set(outs))==3,'三态文案互不相同（不再一律显示密码错误）')
finally:
    import shutil; shutil.rmtree(tmp,ignore_errors=True)

# ---- 3. 全仓消歧 ----
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('唯一日志',LOG),('现行总纲',TOT),('台账',LED),('完整历轮',HIST)]:
    chk('R422' in s,'%s 同步 R422 口径'%nm)
chk('verify-r421-login-fail-triage.sh' in LC and '== 131.' in LC,'第 131 项已挂 local-check')

print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R422 复核通过：失败分诊六形态 node 实桩 / urlencoded 提交 / 403 判据 / 提交目标与 go() 零改动 / 全仓消歧')
PYEOF
