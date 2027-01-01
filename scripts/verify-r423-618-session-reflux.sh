#!/bin/sh
# 第 132 项：R423 6.18 会话回流 —— authGate 真段 node 六形态 + 标记写入/清理 + 意见单判据 + 全仓消歧
python3 - <<'PYEOF'
import os,sys,io,re,subprocess,tempfile,json
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
JS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')
LOGIN=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm')
CGI=rd('package/ztjm-theme-common/files/www/cgi-bin/ztjm-data')
DOC=rd('firmware-integration/R423-6.18会话回流与无线未启动意见.md')
LC=rd('scripts/local-check.sh'); LOG=rd('修改日志.md'); RM=rd('README.md')
TOT=rd('docs/三包分模式架构-现行口径.md'); LED=rd('scripts/patch-ledger.json')
GEN=rd('scripts/gen-release-notes.sh')

# ---- 1. 静态：R423 会话标记与 authGate 兜底 ----
for k in ['R423',"sessionStorage.setItem('ztjm-authed','1')","sessionStorage.removeItem('ztjm-authed')"]:
    chk(k in LOGIN,'login.htm 含 R423 标记写入/清理：%s'%k)
for k in ['R423',"sessionStorage.getItem('ztjm-authed') === '1'",'path=/cgi-bin/luci/','不删标记']:
    chk(k in JS,'ztjm.js 含 R423 authGate 兜底：%s'%k)
chk('authGate(d);   /* R413：首拉权威会话真值判门禁' in JS,
    'fill(d) 仍调 authGate（每轮 pull 判门禁的链未破）')
chk('HTTP_COOKIE' in CGI and '*sysauth=*|*sysauth_http=*)' in CGI,
    'CGI 的 authed 判定仍为 HTTP_COOKIE 双名（未改成写接口/绕过）')
chk('document.cookie' not in JS.split('function authGate')[1].split('function requireLogin')[0],
    'authGate 内不回退 document.cookie 猜登录态')
# 标记只在成功分支 go() 写
body=re.search(r'function go\(\)\{(.*?)\n  \}',LOGIN,re.S)
chk(bool(body) and 'ztjm-authed' in body.group(1) and 'location.replace' in body.group(1),
    'ztjm-authed 只在 go()（LuCI 302 成功）分支写')
fail=re.search(r'function fail\(reason\)\{(.*?)\n  \}',LOGIN,re.S)
chk(bool(fail) and "removeItem('ztjm-authed')" in fail.group(1),'fail() 分支清标记')

# ---- 2. node 实桩：抽 authGate 真段跑六形态 ----
m=re.search(r'  function authGate\(d\) \{.*?\n  \}',JS,re.S)
chk(bool(m),'抽到 authGate 真段')
src=m.group(0) if m else ''
HARNESS=r'''
const fs=require('fs');
const src=fs.readFileSync(process.argv[2],'utf8');
const MODE=process.argv[3];
let replaced=null;
let store={};
const document={
  documentElement:{hasAttribute:()=>false},
  body:{getAttribute:()=> MODE==='modepage'?'ap':'admin'}
};
const sessionStorage={
  getItem:(k)=>Object.prototype.hasOwnProperty.call(store,k)?store[k]:null,
  setItem:(k,v)=>{store[k]=String(v);},
  removeItem:(k)=>{delete store[k];}
};
const location={replace:(u)=>{replaced=u;}};
function ztjmAuthed(){return false;}
function ztjmLuciPathGuard(){}
const d={system:{authed: MODE==='authed-true'}};
if(MODE==='reflux') store['ztjm-authed']='1';
if(MODE==='reflux-redir') {store['ztjm-authed']='1';store['ztjm-login-redirect']='1';}
if(MODE==='redir-only') store['ztjm-login-redirect']='1';
Object.assign(global,{document,sessionStorage,location,ztjmAuthed,ztjmLuciPathGuard});
eval(src+'\n;authGate(d);');
console.log(JSON.stringify({replaced,store}));
'''
tmp=tempfile.mkdtemp(prefix='ztjm-r423-')
try:
    h=tmp+'/h.js'; io.open(h,'w').write(HARNESS)
    s=tmp+'/a.js'; io.open(s,'w').write(src)
    cases=[
      ('authed-true',None,'authed=true 正常放行'),
      ('reflux',None,'6.18 已知形态：authed=false + ztjm-authed=1 → 放行不弹'),
      ('reflux-redir',None,'回流态 + 旧 redirect 标记 → 仍放行'),
      ('redir-only',None,'无回流标记、仅有旧标记 → 放行一次并删旧标记'),
      ('plain','/luci-static/ztjm/login.htm','无标记 → 弹登录页（门禁不失效）'),
      ('modepage',None,'模式页免登录，authed=false 也不弹'),
    ]
    for mode,want,label in cases:
        p=subprocess.run(['node',h,s,mode],capture_output=True,text=True,timeout=30)
        try: o=json.loads(p.stdout.strip().splitlines()[-1])
        except Exception as e: chk(False,'%s → node 实桩可解析（%s / %s）'%(label,e,p.stderr[:300])); continue
        print('  [实桩 %s] go=%s store=%s'%(label,o['replaced'],o['store']))
        chk(p.returncode==0 and o['replaced']==want,'%s'%label)
        if mode=='reflux':
            chk(o['store'].get('ztjm-authed')=='1','回流态标记不删（下一轮 pull 不再弹）')
        if mode=='redir-only':
            chk('ztjm-login-redirect' not in o['store'],'旧标记仍按 R363/R364 只放行一次后删除')
finally:
    import shutil; shutil.rmtree(tmp,ignore_errors=True)

# ---- 3. 意见单判据 ----
for k in ['/cgi-bin/luci/','system.authed=false','ztjm-authed','DevTools','Path 从',
          'cgi-bin/luci/','cat /etc/config/wireless','wifi status','iw dev','caldata',
          'wifi-iface','BDF','country','全在固件仓','不绕过 sysauth','luci.sauth.sessiontime']:
    chk(k in DOC,'意见单含判据/应急/无线诊断：%s'%k)
for k in ['/etc/config/wireless','uci-defaults','init.d','11 文件','零 DEPENDS']:
    chk(k in DOC,'意见单写明主题包红线：%s'%k)

# ---- 4. 全仓消歧 ----
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('唯一日志',LOG),('现行总纲',TOT),('台账',LED),('完整历轮',HIST)]:
    chk('R423' in s,'%s 同步 R423 口径'%nm)
chk('verify-r423-618-session-reflux.sh' in LC and '== 132.' in LC,'第 132 项已挂 local-check')

print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R423 复核通过：authGate 六形态 node 实桩 / 标记只在成功分支写 / CGI 判定未越界 / 意见单判据齐 / 全仓消歧')
PYEOF
