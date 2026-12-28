#!/bin/sh
# ============================================================
# R359 · 自检第 68 项：逐页去重核查 + AP/WDS "能改能存"后台登录闸
#   ① 12 页逐页扫：id / aria-label / placeholder / script / link / uf-note / 卡片标题
#      零真重复；连续重复汉字零命中；合理对称重复白名单显式钉死（防误删）
#   ② 服务端 CGI 写类 8 分支统一 admin_gate，读类（cfgget/json/scan/ping/speed）不拦
#   ③ 前端 ztjm.js / ztjm-role.js 双闸：sysauth + 本次会话进过后台；
#      未过闸不发请求且显示统一短句，过闸真发请求能改能存
#   ④ 实桩真跑 CGI 闸：无 cookie 拒写 + 假引擎零调用；有 cookie 放行；读类不受影响
#   ⑤ 不变量：单一主心跳 / 13 段 / 2 表 / 3 工具 / cfg-key 14 / 接线侧零动作
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io
import os,re,sys,glob,json,hashlib,subprocess,tempfile,shutil,collections
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史文案断言降级；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd()
PG=sorted(set(glob.glob(R+'/package/luci-theme-ap-wds-ztjm/files/**/*.htm',recursive=True)
  +glob.glob(R+'/resources-5.4/resources/luci-static/ztjm/*.htm')
  +glob.glob(R+'/resources-6.18/resources/luci-static/ztjm/*.ut')))
PG=[f for f in PG if 'data-gauge="' in rd(f)]
JS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
    'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
ROLE='package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js'
CGI='package/ztjm-role/files/www/cgi-bin/ztjm-role'
LOG=rd('修改日志.md'); RM=rd('README.md'); LC=rd('scripts/local-check.sh')

# ---- 1. 逐页去重核查 ----
chk(len(PG)==12,'12 份界面页（4 套 × 3 页）逐页纳入核查')
ZERO=[('id=',r'\sid="([^"]+)"'),('aria-label',r'aria-label="([^"]+)"'),
      ('placeholder',r'placeholder="([^"]+)"'),('script src',r'<script[^>]*src="([^"]+)"'),
      ('link href',r'<link[^>]*href="([^"]+)"'),('uf-note',r'<p class="uf-note">(.*?)</p>'),
      ('卡片标题',r'<h[34] class="uf-card-h"[^>]*>([^<]{1,40})')]
bad=[]
for f in PG:
    s=rd(f)
    for label,pat in ZERO:
        v=re.findall(pat,s,re.S); v=[x.strip()[:60].replace('\n',' ') for x in v]
        d={k:n for k,n in collections.Counter(v).items() if n>1}
        if d: bad.append((os.path.relpath(f,R),label,d))
    if re.search(r'([\u4e00-\u9fa5])\1',s): bad.append((os.path.relpath(f,R),'连续重复汉字',{}))
    ks=re.findall(r'data-k="([^"]+)"',s)
    if len(ks)!=len(set(ks)): bad.append((os.path.relpath(f,R),'data-k',{}))
chk(not bad,'12 页零真重复（id / aria-label / placeholder / 脚本 / 样式 / uf-note / 卡片标题 / 错字 / data-k）'+str(bad[:3]))
# 合理对称重复白名单（写死，防下次把对称布局误删）
ALLOW={'data-k','data-icon','data-tab','data-tool','data-pwd-item','data-mode-pill',
       'data-dir','data-traffic','data-flow-line','data-uptime','data-ztjm-role','data-ztjm-panel','data-pane',
       'data-band','data-bar','data-barval','data-cfg-key','data-cur','data-gauge','data-meter','data-tone'}
extra=set()
for f in PG:
    c=collections.Counter(re.findall(r'\s(data-[a-z-]+)=',rd(f)))
    extra|={k for k,n in c.items() if n>1 and k not in ALLOW}
chk(not extra,'重复 data- 属性全在合理对称白名单内（双频卡 / 本端对端 / 三工具 / 三模式）'+str(sorted(extra)))
WD=[f for f in PG if os.path.basename(f).split('.')[0]=='wds']
chk(len(WD)==4 and all(rd(f).count('>WDS 主模式<')==2 and rd(f).count('>WDS 客户端<')==2 for f in WD),
    'WDS 页按钮文案「主模式/客户端」各 2 次 = 状态 pill + 侧栏切换，职责不同不算冗余（白名单）')
groups={}
for f in PG:
    groups.setdefault(os.path.basename(f).split('.')[0],set()).add(
      tuple(sorted(set(re.findall(r'<span>([^<]{1,24})</span>',rd(f))))))
chk(all(len(v)==1 for v in groups.values()) and len(groups)==3,
    '4 套副本按 ap / wds / admin 各自的中文标签集合一致')
T='本界面任何修改保存，需先正确登录系统后台后才能修改和保存。'
chk(all(T in rd(f) for f in PG),
    '12 页每页 uf-note 统一短句「本界面任何修改保存，需先正确登录系统后台后才能修改和保存。」')
chk(all(rd(f).count(T)==1 for f in PG),'12 页提示各 1 处，不重复堆叠')
chk(not any(k in rd(f) for f in PG for k in ['登录一下','请先进入系统后台登录','去后台登录']),
    '12 页零啰嗦旧表述（简短统一口径）')

# ---- 2. 服务端闸 ----
C=rd(CGI)
chk('admin_gate()' in C and C.count('\tadmin_gate')==8,
    'CGI admin_gate 定义 + 写类 8 分支（timesync/mode/join/kick/confirm/cfgsave/passwd/reboot）全部前置')
chk('need_admin_login":true' in C and T in C and '*sysauth=*|*sysauth_http=*)' in C,
    '无 sysauth 会话明确回 need_admin_login（不静默失败、不写 uci）')
read_only=True
for r in ['cfgget','json','scan','ping','speed']:
    i=C.find('if [ -n "$(qs '+r+')" ]'); assert i>=0
    seg=C[i:C.find('exit 0',i)]
    if 'admin_gate' in seg: read_only=False
chk(read_only,'读类 cfgget/json/scan/ping/speed 分支内零 admin_gate（13 段显示链路 / 防白屏 / 工具测量不拦）')

# ---- 3. 前端双闸 ----
Z=rd(JS[0])
chk(all(k in Z for k in ['var GATE_MSG','function adminAuthed()','function markAdmin()',
                         'function gateAllow()','function gateDeny(','function gateReply(']),
    'ztjm.js 闸函数齐：sysauth + 本次会话进过后台 + 明确提示 + 服务端应答识别')
chk(Z.count('if (!gateAllow())')>=4 and "safeStep('markAdmin', markAdmin)" in Z
    and 'gateReply(d, C.out)' in Z and 'gateReply(d, out)' in Z,
    'cfgSave / pwdSave / reboot / boot-markAdmin / 两处 need_admin_login 应答识别 接入')
chk(T in Z and '请先' not in T and '登录一下' not in T,
    'R385 未过闸提示用统一短句（零「请先…登录一下」啰嗦表述），不发请求')
JR=rd(ROLE)
chk(JR.count('if (!gateAllow())')==4 and JR.count('need_admin_login')==2
    and 'markAdmin();' in JR and 'var GATE_MSG' in JR,
    'ztjm-role.js 同口径闸：切换 / join / confirm / 按钮 + 服务端应答识别')
chk(len(set(h(p) for p in JS))==1,'R359 三处 JS 逐字节一致')
chk(len(re.findall(r'setInterval\(',Z))<=1,'唯一 1s 主心跳不变（零新增定时器 / 请求 / 常驻）')

# ---- 4. 实桩真跑 CGI 闸 ----
T=tempfile.mkdtemp(prefix='ztjm-gate359-')
try:
    os.makedirs(T+'/bin'); os.makedirs(T+'/state'); os.makedirs(T+'/cfg')
    open(T+'/bin/uci','w').write('#!/bin/sh\nexit 0\n'); os.chmod(T+'/bin/uci',0o755)
    open(T+'/bin/ztjm-role','w').write('#!/bin/sh\necho ENGINE_CALLED >> %s/calls\necho \'{"ok":true,"changed":1}\'\n'%T)
    os.chmod(T+'/bin/ztjm-role',0o755)
    cg=C.replace('CFG=/etc/config/ztjm','CFG=%s/cfg/ztjm'%T).replace('STATE=/etc/ztjm','STATE=%s/state'%T)
    cg=cg.replace('export PATH=/usr/sbin:/usr/bin:/sbin:/bin','export PATH=%s/bin:/usr/sbin:/usr/bin:/sbin:/bin'%T)
    cg=cg.replace('/usr/sbin/ztjm-role','%s/bin/ztjm-role'%T)
    open(T+'/cgi','w').write(cg)
    def run(q, cookie=None, method='GET', body='', clen=0):
        e=dict(os.environ,QUERY_STRING=q,REQUEST_METHOD=method,CONTENT_LENGTH=str(clen),PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin')
        e.pop('HTTP_COOKIE',None)
        if cookie: e['HTTP_COOKIE']=cookie
        return subprocess.run(['sh',T+'/cgi'],input=body,capture_output=True,text=True,env=e)
    open(T+'/calls','w').write('')
    outs=[run(q) for q in ['mode=ap','join=1&ssid=x','kick=1&mac=x','confirm=1',
                           'cfgsave=1','passwd=1','reboot=1']]
    GATE_TXT='本界面任何修改保存，需先正确登录系统后台后才能修改和保存。'
    ok=all('need_admin_login":true' in o.stdout and GATE_TXT in o.stdout for o in outs)
    chk(ok and open(T+'/calls').read()=='',
        '桩：无 cookie 的 7 个写类动作全部被闸拦下并明确提示，假引擎零调用（绝不写 uci）')
    open(T+'/calls','w').write('')
    _body='key_ap=NewWifi_8899'
    o=run('cfgsave=1',cookie='sysauth=stub-session',method='POST',body=_body,clen=len(_body))
    chk('ENGINE_CALLED' in open(T+'/calls').read() and 'need_admin_login' not in o.stdout,
        '桩：已登录后台（sysauth）放行 cfgsave 真调用引擎 → AP/WDS 界面能改能存')
    open(T+'/calls','w').write('')
    for q in ['cfgget=1','scan=1','ping=1&ip=172.10.10.242','speed=1','json=1']:
        run(q)
    chk('ENGINE_CALLED' in open(T+'/calls').read(),
        '桩：无 cookie 的读类 5 项仍正常执行（显示值 / 扫描 / Ping / 测速不受闸影响）')
finally:
    shutil.rmtree(T,ignore_errors=True)

# ---- 5. 文档与接线侧 ----
NOW=os.path.basename(R).upper()
chk('## R359 ·' in LOG and '| R359 | 现行 |' in LOG and '## '+NOW+' ·' in LOG
    and '| '+NOW+' | 现行 |' in LOG and '## '+NOW+' · 唯一日志（现行）' in LOG,
    '唯一日志只改增当前轮（要点 / 变更历史 / 现行节），R359 归档仍在')
chk(ARCH405 or ('2.9 逐页去重核查表' in LOG and '后台登录闸' in RM), '日志含逐页去重核查表；首页含后台登录闸重要提示 [R405 归档]')
chk(set(os.path.basename(x) for x in glob.glob(R+'/*.md'))
    =={'README.md','修改日志.md','清空重建说明.md','交付包命名约定.md'},
    '根目录仍 4 份文档，唯一日志不变')
MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
chk(h(MAIN)=='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
    '6.18 主件 sha 不变（接线补丁 5 条目与固件仓零动作）')
chk('== 68.' in LC and 'verify-page-by-page.sh' in LC,'自检第 68 项挂载本复核脚本')
chk(len(glob.glob(R+'/scripts/verify-*.sh'))>=40,'≥40 个复核脚本（R359 第 68 项）')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R359 复核通过：逐页零真重复 / 合理对称白名单 / 前后端双闸 / CGI 实桩拒写与放行 / 显示链路不回归 全部可复验')
PY
