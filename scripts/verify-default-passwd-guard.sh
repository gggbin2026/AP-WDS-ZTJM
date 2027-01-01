#!/bin/sh
# ============================================================
# 自检第 66 项：R357 默认密码持久提示（进系统后一直提示，三项都要改）
#   ① 引擎 / CGI / 30 脚本 / 13 段 system 同一组三标记真值，口令不进 URL/日志
#   ② 12 页各 1 个不可关闭提示框 + 后台 4 套改密区；三处 CSS/JS 一致；setInterval( ≤1
#   ③ 实桩真跑：cfgget/cfgsave（改掉默认密码才消标记，填回默认不算）、
#      passwd_change（当前口令错/新密码短/不一致拒改；成功 shadow 真变且清 sys 标记）、
#      30 脚本三标记只补缺、13 段 system 片段 JSON 合法且 flags 为真值
#   ④ 不变量：13 段名称不变、cfg-key 仍 14 项、单一主心跳、接线侧零动作
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,sys,glob,json,hashlib,re,subprocess,tempfile,shutil
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r356'
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role'); CGI=rd('package/ztjm-role/files/www/cgi-bin/ztjm-role')
U30=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role'); D=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
# R414：R405 起现行共享 CSS 为唯一真值（package/ztjm-theme-common），归档三副本不同步；
# 本项「三处一致」只核 R357 时点的三份归档副本。
CSS=[R+'/'+x for x in ['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
     'resources-5.4/resources/luci-static/ztjm/css/cascade.css',
     'resources-6.18/resources/luci-static/ztjm/css/cascade.css']]
JS=sorted(glob.glob(R+'/**/js/ztjm.js',recursive=True))
Z=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
PAGES=sorted(glob.glob(R+'/package/luci-theme-ap-wds-ztjm/files/**/*.htm',recursive=True)
  +glob.glob(R+'/resources-5.4/resources/luci-static/ztjm/*.htm')
  +glob.glob(R+'/resources-6.18/resources/luci-static/ztjm/*.ut'))
PAGES=[f for f in PAGES if 'data-gauge="' in rd(f)]
ADMIN=[f for f in PAGES if 'data-cfg-save' in rd(f)]

# ---- 1. 静态：三标记真值链 ----
chk(all(k in E for k in ['PWD_SYS=$STATE/need-passwd-change','PWD_WIFI=$STATE/need-wifi-passwd-change',
    'PWD_WDS=$STATE/need-wds-passwd-change','passwd_flags()','clear_pwd_flags()','passwd_change()',
    'passwd) passwd_change','"passwd_flags":%s']),
    'R357 引擎：三独立标记 / flags / 改密码才消标记 / passwd 动作齐')
chk('密码不能与当前密码相同' in E and '当前系统密码不正确，未修改' in E
    and '不进 URL / 日志 / 缓存' in E and 'mv -f "$tmp" /etc/shadow' in E,
    'R357 passwd_change：当前口令校验 + 新密码强度/一致性 + 原子替换 shadow + 口令保密')
chk('qs passwd' in CGI and '修改密码须用 POST' in CGI and '/usr/sbin/ztjm-role passwd "$TMPF"' in CGI
    and 'body 只能读一次' in CGI,
    'R357 CGI：passwd=1 分支只 POST、body 只读一次（修双读真 bug）、口令不进 URL')
chk('for _pf in need-passwd-change need-wifi-passwd-change need-wds-passwd-change' in U30
    and '[ -f "$STATE/$_pf" ] || touch' in U30,
    'R357 30 脚本：三项标记只在缺失时补（用户改过哪个，重启后哪个不再提示）')
chk(all(k in D for k in ['"need_passwd_change":','"need_wifi_passwd_change":','"need_wds_passwd_change":'])
    and D.count('"system":{')==1 and all(k in D for k in ['"wireless":{','"time":{','"links":']),
    'R357 13 段 JSON：system 段加 3 个真值字段，段名与契约不变、不新增请求')

# ---- 2. 静态：页面 / CSS / JS ----
chk(len(PAGES)==12 and all(rd(f).count('data-pwd-guard')==1 for f in PAGES)
    and all('data-pwd-go' in rd(f) and '请及时修改默认密码' in rd(f) for f in PAGES),
    'R357 12 页各 1 个常驻提示框（无关闭按钮，未改一直显示）')
chk(all(rd(f).count('data-pwd-item')==3 and 'data-pwd-count' in rd(f) for f in PAGES),
    'R357 提示框含系统登录 / WiFi / 网桥·WDS 三项状态 + 待改计数')
chk(len(ADMIN)==4 and all(all(k in rd(f) for k in ['data-pwd-cur','data-pwd-new','data-pwd-confirm','data-pwd-save','data-pwd-out']) for f in ADMIN)
    and all(rd(f).count('data-cfg-key')==16 for f in ADMIN),
    'R357 后台 4 套改密区（当前/新/确认/提交），cfg-key 仍 16 项不重复放')
chk(len(set(h(p) for p in CSS))==1
    and all('.pwd-guard{' in rd(p) for p in CSS),
    'R357 三处 CSS 一致，提示框样式走玻璃变量')
# R410：JS「三处一致」是 R405 前合包时代口径；R405 起三模式包共用
# package/ztjm-theme-common 一份 JS 为唯一真值，归档副本不要求同步（分叉属现行架构）。
JSCUR='package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js'
chk('function mirrorClock()' in rd(JSCUR) and rd(JSCUR).count('setInterval(')==1,
    'R410 现行共享 JS 唯一真值：第二时钟镜像并入唯一主心跳')
chk(all(k in Z for k in ['function pwdApply(','function pwdFromSystem(','function pwdSave(','pwdApply(pwdFromSystem(S))',
    'd.passwd_flags) pwdApply','/cgi-bin/ztjm-role?passwd=1','data-pwd-go','data-pwd-save'])
    and Z.count('setInterval(')==1,
    'R357 JS：随同一次批量响应刷新 / 按需改密 / 保存即时消项；唯一主心跳未拆')
chk('failed()' in Z and '取数失败保留上次密码待改提示' in Z,
    'R357 取数失败不清空提示（不改就一直提示）')
chk('登录进系统后会持续提示修改默认密码' in rd('package/ztjm-suite/files/www/luci-static/ztjm/login.htm'),
    'R357 登录窗口既有提示保留，并写明进系统后仍持续提示三项密码')
SH=[p for p in glob.glob(R+'/firmware-integration/**/*.sh',recursive=True)
    if p.endswith('ztjm-install-suite.sh')]
chk(all(h(p)==h(OLD+'/'+os.path.relpath(p,R)) for p in glob.glob(R+'/firmware-integration/**/*.sh',recursive=True) if p not in SH)
    and len(SH)==2 and all(k in rd(p) for p in SH for k in
      ["option ssid_5g 'WDS-Z'","option lan_proto 'static'",'hn="WDS-Z" ;;','hn="WDS-K" ;;','34 项映射齐']),
    'R385 接线补丁未改；两主件仅同步 R384 出厂门禁 4 条断言，34 项映射仍在')

# ---- 3. 后端实桩 ----
T=tempfile.mkdtemp(prefix='ztjm-pwd357-')
try:
    os.makedirs(T+'/bin'); os.makedirs(T+'/state'); os.makedirs(T+'/cfg')
    open(T+'/bin/uci','w').write('''#!/bin/sh
DB="%s/uci.db"
[ "$1" = "-q" ] && shift
case "$1" in
  get) k="${2}"; sed -n "s/^${k}=//p" "$DB" 2>/dev/null | tail -1 ;;
  set) v="${2}"; k="${v%%=*}"; val="${v#*=}";
       grep -v "^${k}=" "$DB" 2>/dev/null > "$DB.t" || : > "$DB.t"
       printf '%%s=%%s\\n' "$k" "$val" >> "$DB.t"; mv "$DB.t" "$DB" ;;
  commit|show) exit 0 ;;
  *) exit 0 ;;
esac
exit 0
'''%T)
    os.chmod(T+'/bin/uci',0o755)
    base={'ztjm.global.key_5g':'WDS123456','ztjm.global.key_ap':'12345678','ztjm.global.key_24':'12345678',
      'ztjm.global.ip_master':'172.10.10.241','ztjm.global.ntp':'172.10.10.254','network.lan.ipaddr':'172.10.10.241'}
    open(T+'/cfg/ztjm','w').write('# stub\n')
    open(T+'/uci.db','w').write(''.join('%s=%s\n'%kv for kv in base.items()))
    # 桩 shadow：root 的 md5crypt("admin")，真 openssl passwd 可校验
    import subprocess as sp
    hh=sp.run(['openssl','passwd','-1','-stdin','-salt','abcdefgh'],input='admin\n',capture_output=True,text=True).stdout.strip()
    open(T+'/shadow','w').write('root:%s:19000:0:99999:7:::\nnobody:*:19000:0:99999:7:::\n'%hh)
    s=E.replace('export PATH=/usr/sbin:/usr/bin:/sbin:/bin','export PATH=%s/bin:/usr/sbin:/usr/bin:/sbin:/bin'%T)
    s=s.replace('CFG=/etc/config/ztjm','CFG=%s/cfg/ztjm'%T).replace('STATE=/etc/ztjm','STATE=%s/state'%T)
    s=s.replace('ROLE=$STATE/role','ROLE=%s/state/role'%T).replace('LOG=/var/log/ztjm-role.log','LOG=%s/state/log'%T)
    s=s.replace('/etc/shadow','%s/shadow'%T)
    head=s[:s.index('# ---------- 入口 ----------')]
    open(T+'/engine','w').write(head+'''\ncase "${1:-}" in
  cfgget) cfgget ;;
  cfgsave) cfgsave "${2:-}" ;;
  passwd) passwd_change "${2:-}" ;;
esac\n''')
    open(T+'/state/role','w').write('ap\n')
    env=dict(os.environ,PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin')
    def run(*a): return subprocess.run(['sh',T+'/engine']+list(a),capture_output=True,text=True,env=env)
    def flags(): return tuple(int(os.path.exists(T+'/state/'+x)) for x in ['need-passwd-change','need-wifi-passwd-change','need-wds-passwd-change'])
    for x in ['need-passwd-change','need-wifi-passwd-change','need-wds-passwd-change']: open(T+'/state/'+x,'w').write('')
    d=json.loads(run('cfgget').stdout)
    chk(d.get('ok') is True and d['passwd_flags']=={'sys':1,'wifi':1,'wds':1},
        '桩 cfgget：三项待改真值随按需响应返回（不进 13 段批量响应）')
    # 填回出厂默认：不算已改，标记不动
    f=T+'/s0'; open(f,'w').write('key_ap=12345678\nkey_5g=WDS123456\n')
    d=json.loads(run('cfgsave',f).stdout); chk(d['ok'] and d['passwd_flags']=={'sys':1,'wifi':1,'wds':1} and flags()==(1,1,1),
        '桩 cfgsave：填回出厂默认值不消标记（必须真改掉）')
    # 真改 WiFi + WDS 密码
    f=T+'/s1'; open(f,'w').write('key_ap=NewWifi_8899\nkey_5g=NewWds_7788\n')
    d=json.loads(run('cfgsave',f).stdout); chk(d['ok'] and d['changed']==2 and d['passwd_flags']=={'sys':1,'wifi':0,'wds':0} and flags()==(1,0,0),
        '桩 cfgsave：真改 WiFi/网桥密码后消 wifi/wds 两项，系统登录项仍在（一直提示）')
    # passwd_change 拒改三形态
    def pw(cur,new,cf):
        f=T+'/pw'; open(f,'w').write('cur=%s\nnew=%s\nconfirm=%s\n'%(cur,new,cf)); return json.loads(run('passwd',f).stdout)
    d=pw('wrong','NewSys_12345','NewSys_12345'); chk(not d['ok'] and flags()==(1,0,0),'桩 passwd：当前口令错误拒改、标记不清')
    d=pw('admin','short','short'); chk(not d['ok'] and flags()==(1,0,0),'桩 passwd：新密码过短拒改')
    d=pw('admin','NewSys_12345','Other_999'); chk(not d['ok'],'桩 passwd：两次不一致拒改')
    d=pw('admin','admin','admin'); chk(not d['ok'],'桩 passwd：新密码等于当前拒改')
    sh0=open(T+'/shadow').read()
    d=pw('admin','NewSys_12345','NewSys_12345')
    sh1=open(T+'/shadow').read()
    chk(d.get('ok') is True and d['passwd_flags']=={'sys':0,'wifi':0,'wds':0} and flags()==(0,0,0)
        and sh0!=sh1 and sh1.splitlines()[0].startswith('root:$'),
        '桩 passwd：成功改 shadow 真值并清最后一项，三项全清后提示才消失')
    # 13 段 system 片段桩：真拼一段并 json.loads
    seg=D[D.index('printf \'"system":{\''):D.index('# --- network')]
    funcs=D[D.index('jstr() {'):D.index('# ---------- 无线 ----------')]
    frag='''#!/bin/sh
%s
V_host=h; V_model=m; V_fw=f; V_kernel=k; V_board=b; V_uptime=1; V_mem=1; V_cpu=1
V_memtotal=1; V_memavail=1; V_load=1; V_disk=1; V_temp=1; V_POLL=5; V_coord=null
printf '{'
%s
printf ',"x":1}}\\n'
'''%(funcs,seg.rsplit("printf '},'",1)[0])
    open(T+'/seg','w').write(frag)
    rr=subprocess.run(['sh',T+'/seg'],capture_output=True,text=True,env=env)
    try: dd=json.loads(rr.stdout)
    except Exception: dd={}
    SY=dd.get('system',{})
    chk(SY.get('need_passwd_change') is False and SY.get('need_wifi_passwd_change') is False
        and SY.get('need_wds_passwd_change') is False and SY.get('hostname')=='h'
        and SY.get('poll_interval')==5,
        '桩 13 段 system：三个 flags 为真值（桩内标记已清→false）、JSON 合法、其余字段不变')
finally:
    shutil.rmtree(T,ignore_errors=True)

chk('== 66.' in rd('scripts/local-check.sh') and len(glob.glob(R+'/scripts/verify-*.sh'))>=38,
    'R357 自检第 66 项挂载 / ≥38 复核脚本（R358 起累加，下限语义）')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R357 复核通过：三项默认密码真值 / 进系统持久提示 / 真改才消标记 / 改密实桩 / 13 段与心跳不变量 全部可复验')
PY
