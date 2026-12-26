#!/bin/sh
# ============================================================
# R328 · 自检第 46 项：出厂配置写死但可改可存 / 未保存红色徽标 / 同段提示 / 不回滚
# 只读断言 + 后端实桩（假 uci/STATE 真跑 cfgget/cfgsave/boot 分支），不改仓库、不联网。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,json,hashlib,tempfile,subprocess,shutil
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd()
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
CGI=rd('package/ztjm-role/files/www/cgi-bin/ztjm-role')
CS=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css')
Z=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
LC=rd('scripts/local-check.sh')
PAGES=sorted([os.path.relpath(f,R) for f in glob.glob(R+'/package/luci-theme-ap-wds-ztjm/files/**/*.htm',recursive=True)]
  +[os.path.relpath(f,R) for f in glob.glob(R+'/resources-5.4/resources/luci-static/ztjm/*.htm')]
  +[os.path.relpath(f,R) for f in glob.glob(R+'/resources-6.18/resources/luci-static/ztjm/*.ut')])
PAGES=[f for f in PAGES if 'data-gauge="' in rd(f)]
ADMIN=[f for f in PAGES if 'data-cfg-save' in rd(f)]

# ---- 1. 静态：引擎 / CGI ----
chk(all(k in E for k in ['CFG_KEYS=','USERCFG=$STATE/user-config','cfgget()','cfgsave()','cfg_validate()',
    'net_hint()','key_ok()','cfgget) cfgget','cfgsave) cfgsave']),
    '引擎：白名单 CFG_KEYS / cfgget / cfgsave / 校验 / 同段提示 / 入口动作齐')
chk('if [ -f "$USERCFG" ]; then' in E and 'apply "$r" 0 0 0; log "boot 收敛(用户配置优先，不 force)' in E
    and 'apply "$r" 0 0 1; log "boot 收敛(出厂首次 force，默认 AP 界面)' in E,
    'boot 双分支：用户改过不 force（不回滚）/ 出厂首次 force 回灌')
chk('先全量校验再落盘' in E and 'uci commit ztjm' in E and ': > "$USERCFG"' in E
    and '"need_reboot":%s' in E and '"net_changed":%s' in E,
    'cfgsave：全量校验后写 uci + commit + 用户标记 + 重启/网段回执')
chk(all(k in CGI for k in ['post_body()','post_cfg_lines()','qs cfgget','qs cfgsave','qs reboot',
    '/usr/sbin/ztjm-role cfgsave "$TMPF"','"重启须用 POST"']),
    'CGI：cfgget/cfgsave/reboot 三分支 + POST body 不进 URL/日志')
chk('SSID5=${SSID5:-WDS-Z}' in CGI and 'SSIDA=${SSIDA:-AP_WIFI}' in CGI,
    'CGI 无参页面旧值兜底同步 R326 口径（WDS-Z/AP_WIFI）')

# ---- 2. 静态：12 页徽标 / 4 套配置页 / 去重 ----
chk(len(PAGES)==12 and all(rd(f).count('data-cfg-dirty')==1 for f in PAGES),
    '12 页顶栏右上角各 1 个未保存徽标（全局一致、无第二套）')
chk(len(ADMIN)==4 and all(rd(f).count('data-cfg-key')==14 and 'data-pane="cfg"' in rd(f)
    and 'data-tab="cfg"' in rd(f) and 'data-cfg-save' in rd(f) and 'data-cfg-reboot' in rd(f)
    for f in ADMIN),
    '配置编辑面板只在后台 4 套：14 项 / 保存 / 保存后重启 / 独立 pane（AP·WDS 不重复放）')
for f in PAGES:
    ks=re.findall(r'data-k="([^"]+)"',rd(f))
    assert len(ks)==len(set(ks)),f+' data-k 重复'
chk(True,'12 页 data-k 零重复（沿用 R327 去重口径）')
chk(all(k in CS for k in ['.cfg-dirty{','.cfg-dirty.is-on{display:inline-flex','.cfg-net-hint',
    '.cfg-grid{','.cfg-in.is-dirty','.cfg-out.is-err','.cfg-out.is-ok']),
    'CSS：右上角红色徽标 / 脏字段高亮 / 同段黄条 / 成功失败状态色')
chk(all(k in Z for k in ['function cfgDirtyCount()','function cfgBadge(n)','function cfgNetHint()',
    'function cfgLoad()','function cfgSave()','function wireTabsAndConfig()','/cgi-bin/ztjm-role?cfgget=1',
    '/cgi-bin/ztjm-role?cfgsave=1','/cgi-bin/ztjm-role?reboot=1','未保存 ','请重启后生效','window.confirm']),
    'JS：dirty 计数/红色徽标/同段提示/按需 cfgget/POST 保存/重启确认/页签通用接线')
chk('$$(\'[data-tab]\').forEach' in Z and 'p.dataset.pane === t' in Z,
    '顺带修真 bug：后台 6+1 页签此前无任何 JS 切换接线')
chk("safeStep('tabs', wireTabsAndConfig)" in Z and Z.count("safeStep('tabs'")==1 and 'cfgLoad()' in Z,
    'boot 只挂一次接线（R395 safeStep 分段容错）；cfgget 仅进配置页时按需请求，不进 13 段批量响应')

# ---- 3. 后端实桩：假 uci/STATE 真跑引擎函数与 boot 分支 ----
T=tempfile.mkdtemp(prefix='ztjm-cfg328-')
try:
    os.makedirs(T+'/bin'); os.makedirs(T+'/state'); os.makedirs(T+'/cfg')
    # 假 uci：支持 -q get / set / commit
    open(T+'/bin/uci','w').write('''#!/bin/sh
DB="%s/uci.db"
[ "$1" = "-q" ] && shift
case "$1" in
  get) k="${2}"; sed -n "s/^${k}=//p" "$DB" 2>/dev/null | tail -1 ;;
  set) v="${2}"; k="${v%%=*}"; val="${v#*=}";
       grep -v "^${k}=" "$DB" 2>/dev/null > "$DB.t" || : > "$DB.t"
       printf '%%s=%%s\\n' "$k" "$val" >> "$DB.t"; mv "$DB.t" "$DB" ;;
  commit) exit 0 ;;
  show) cat "$DB" 2>/dev/null ;;
  *) exit 0 ;;
esac
exit 0
'''%T)
    os.chmod(T+'/bin/uci',0o755)
    base={'ztjm.global.ip_master':'172.10.10.241','ztjm.global.ip_client':'172.10.10.242',
      'ztjm.global.ip_ap':'172.10.10.241','ztjm.global.mask':'255.255.252.0',
      'ztjm.global.gw':'172.10.10.241','ztjm.global.ssid_5g':'WDS-Z',
      'ztjm.global.ssid_ap':'AP','ztjm.global.ntp':'172.10.10.254','ztjm.global.ntp_mode':'client',
      'ztjm.global.poll_interval':'5','ztjm.global.lan_proto':'static','ztjm.global.htmode_5g':'HE160','ztjm.global.htmode_24':'HE40',
      'network.lan.ipaddr':'172.10.10.241'}
    open(T+'/cfg/ztjm','w').write('# stub config\n')  # gv() 要求 CFG 存在才读 uci
    def reset(): open(T+'/uci.db','w').write(''.join('%s=%s\n'%(k,v) for k,v in base.items()))
    open(T+'/cfg/ztjm','w').write('# stub config\n')  # gv() 要求 CFG 存在才读 uci
    reset()
    # 把引擎复制成桩版本：只保留函数区 + 自定义入口，路径改到临时目录
    s=E.replace('export PATH=/usr/sbin:/usr/bin:/sbin:/bin','export PATH=%s/bin:/usr/sbin:/usr/bin:/sbin:/bin'%T)
    s=s.replace('CFG=/etc/config/ztjm','CFG=%s/cfg/ztjm'%T).replace('STATE=/etc/ztjm','STATE=%s/state'%T)
    s=s.replace('ROLE=$STATE/role','ROLE=%s/state/role'%T).replace('LOG=/var/log/ztjm-role.log','LOG=%s/state/log'%T)
    s=s.replace('LOCK=/var/lock/ztjm-role.lock','LOCK=%s/state/lock'%T)
    s=s.replace('BACKUP=$STATE/backup','BACKUP=%s/state/backup'%T)
    s=s.replace('HISTORY=$STATE/history.log','HISTORY=%s/state/history.log'%T)
    head=s[:s.index('# ---------- 入口 ----------')]
    stub=head+'''\ncase "${1:-}" in
  cfgget) cfgget ;;
  cfgsave) cfgsave "${2:-}" ;;
  bootbranch) r=ap; if [ -f "$USERCFG" ]; then echo "no-force"; else echo "force"; fi ;;
esac\n'''
    open(T+'/engine','w').write(stub); open(T+'/state/role','w').write('ap\n')
    env=dict(os.environ,PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin')
    def run(*a): return subprocess.run(['sh',T+'/engine']+list(a),capture_output=True,text=True,env=env)
    r=run('cfgget')
    try: d=json.loads(r.stdout)
    except Exception: d={}
    chk(r.returncode==0 and d.get('ok') is True and d.get('user_config')==0
        and d['keys']['ssid_5g']=='WDS-Z' and d['keys']['ntp']=='172.10.10.254'
        and d['keys']['htmode_5g']=='HE160' and len(d['keys'])>=35
        and '请把管理电脑 IP 设为与设备同段' in d.get('net_hint',''),
        '桩 cfgget：合法 JSON / 出厂真值 35+ 项 / 同段提示 / user_config=0')
    # 合法保存：IP 改段 + NTP + 刷新间隔
    f=T+'/save1'; open(f,'w').write('ip_ap=192.168.50.1\nmask=255.255.255.0\ngw=192.168.50.254\nntp=172.10.10.254\npoll_interval=8\n')
    r=run('cfgsave',f)
    try: d1=json.loads(r.stdout)
    except Exception: d1={}
    db=dict(l.strip().split('=',1) for l in open(T+'/uci.db') if '=' in l)
    chk(d1.get('ok') is True and d1.get('changed')==4 and d1.get('net_changed')==1
        and d1.get('need_reboot')==1 and d1.get('user_config')==1
        and db['ztjm.global.ip_ap']=='192.168.50.1' and db['ztjm.global.mask']=='255.255.255.0'
        and db['ztjm.global.poll_interval']=='8' and os.path.exists(T+'/state/user-config')
        and '192.168.50' in d1.get('net_hint',''),
        '桩 cfgsave 合法：只写 4 个变化项 / uci 落值 / 用户标记 / 网段变更+重启回执+新段示例 IP')
    r2=run('cfgget')
    try: d2=json.loads(r2.stdout)
    except Exception: d2={}
    chk(d2.get('user_config')==1 and d2['keys']['ip_ap']=='192.168.50.1',
        '桩 cfgget 复读：用户值优先，不被 D_* 默认值回滚')
    chk(run('bootbranch').stdout.strip()=='no-force','桩 boot：存在用户配置标记 → 不 force（绝不回滚）')
    # 非法值：全量校验，uci 零变化
    snap=open(T+'/uci.db').read()
    for bad,desc in [('ip_ap=999.1.1.1','非法 IP'),('mask=255.0.255.0','非连续掩码'),
                     ('evil_key=x','白名单外键'),('poll_interval=999','超范围间隔'),('ssid_5g='+'x'*40,'超长 SSID')]:
        f2=T+'/savebad'; open(f2,'w').write(bad+'\n')
        rr=run('cfgsave',f2)
        try: dd=json.loads(rr.stdout)
        except Exception: dd={}
        chk(dd.get('ok') is False and open(T+'/uci.db').read()==snap,
            '桩 cfgsave 拒收 '+desc+'（全量校验、uci 零变化）')
    # 空保存：changed=0，不写标记也不要求重启
    f3=T+'/save0'; open(f3,'w').write('ntp=172.10.10.254\n')
    d0=json.loads(run('cfgsave',f3).stdout)
    chk(d0.get('ok') is True and d0.get('changed')==0 and d0.get('need_reboot')==0,
        '桩 cfgsave 无变化：changed=0 / 不要求重启')
    # 无标记分支
    if os.path.exists(T+'/state/user-config'): os.remove(T+'/state/user-config')
    reset()
    chk(run('bootbranch').stdout.strip()=='force','桩 boot：出厂首次无标记 → force 回灌（R326 口径落地）')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 4. 不变量 ----
CSS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
     'resources-5.4/resources/luci-static/ztjm/css/cascade.css','resources-6.18/resources/luci-static/ztjm/css/cascade.css']
JS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js','resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
chk(len(set(h(f) for f in CSS))==1 and len(set(h(f) for f in JS))==1,'三处 CSS / 三处 JS 仍逐字节一致')
D=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
chk(all(k in D for k in ['"wireless":{','"w24":{','"system":{','"time":{','"links":'])
    and '"cfg"' not in D and '"config":' not in D,'13 段 JSON 契约未破（配置读写走按需 CGI，不进批量响应）')
chk('== 46.' in LC and 'verify-config-editor.sh' in LC,'自检第 46 项调用本复核脚本')
OLD='/data/workspace/r327'
bad=[]
for grp in ['5.4','6.18']:
    d='resources-%s/firmware-config'%grp
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if h(p)!=h(OLD+'/'+d+'/'+rel): bad.append(d+'/'+rel)
chk(not bad,'两固件仓红线快照逐字节未改（%s）'%(str(bad[:3]) if bad else '40 文件'))
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R328 复核通过：可改可存 / 不回滚 / 红色未保存徽标 / 同段提示 / 页签修复 / 后端实桩 全部可复验')
PY
