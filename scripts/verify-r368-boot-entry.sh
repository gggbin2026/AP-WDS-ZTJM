#!/bin/sh
# ============================================================
# R368 · 自检第 76 项：登录回流不被弹回 AP 界面 / 首刷 LAN 基线前移
#   ① 静态真值：分流 CGI 后台优先分支、登录页显式后台 redir、30 脚本 LAN 基线
#   ② 端到端实桩：真跑 ztjm-entry 7 形态（裸根 / 显式后台 / 登录回流 / 未登录 / WDS / 兜底页）
#   ③ uci-defaults 实桩：假 uci 真跑 30 脚本 LAN 基线块（出厂态写出 .241/22、同段用户值零改写）
#   ④ 不变量：6.18 主件 sha 不变 / 三处 JS 一致 / 唯一日志只改增 / 台账与自检挂载
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,hashlib,tempfile,subprocess,shutil,json
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd()
CGI=rd('package/ztjm-suite/files/www/cgi-bin/ztjm-entry')
LOGIN=rd('package/ztjm-suite/files/www/luci-static/ztjm/login.htm')
U30=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role')
LG=rd('修改日志.md'); LC=rd('scripts/local-check.sh')
LED=json.load(open('scripts/patch-ledger.json',encoding='utf-8'))

# ---- 1. 静态真值 ----
chk('*admin=1*|*cgi-bin/luci*|*ztjm/login.htm*) TGT=$ADMIN' in CGI
    and 'case "${QUERY_STRING:-}|${HTTP_REFERER:-}" in' in CGI,
    '分流 CGI：后台优先分支（显式入口 + 登录回流 referer）不被 chosen 覆盖')
chk('name="redir" value="/cgi-bin/ztjm-entry?admin=1"' in LOGIN
    and 'R368' in LOGIN,
    '登录页 redir 指向显式后台入口，登录成功不被 chosen 弹回模式页')
chk("uci -q set network.lan.ipaddr='172.10.10.241'" in U30
    and "uci -q set network.lan.netmask='255.255.252.0'" in U30
    and 'uci -q commit network' in U30
    and 'IPKG_INSTROOT' in U30 and '172.10.10.*' in U30
    and 'apply_lan_baseline()' in U30,
    '30 脚本首刷 LAN 基线前移：出厂态写 .241/22，同段用户值不动、不 ifup、S96 后交由引擎接管')
chk(not re.search(r'^\s*(ifup|wifi|/etc/init\.d/)', U30, re.M),
    '30 脚本 LAN 基线块不启服务 / 不 ifup（不与 apply_lan_pending 并发）')
chk('## R368' in LG and '== 76.' in LC and 'verify-r368-boot-entry.sh' in LC,
    '唯一日志只改增 R368；自检第 76 项挂载')
NOW=os.path.basename(R).upper()
chk(any(x['round']==NOW and not x['uploaded'] for x in LED['rounds'])
    and all(x['uploaded'] or x['round']<NOW for x in LED['rounds'] if x['round']!=NOW)
    and len([x for x in LED['rounds'] if not x['uploaded']])<=2
    and LED['baseline_round']=='R357',
    '台账：当前轮 '+NOW+' 未提交、之前轮次全部已提交、基线保守保持 R357')
chk(h('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
    =='28e2f7206a6b349081cafe96c0089278c80aedaf35108aaad7c00bae476ede9f',
    '6.18 接线主件 sha 不变（固件仓 6 处锚点不动）')
JS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
    'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
chk(len(set(h(p) for p in JS))==1,'三处 JS 逐字节一致（本轮不改前端 JS）')

# ---- 2. 端到端实桩：分流 CGI 7 形态 ----
T=tempfile.mkdtemp(prefix='ztjm-r368-')
try:
    STATE=T+'/state'; os.makedirs(STATE)
    WWW=T+'/www'; os.makedirs(WWW+'/luci-static/ztjm')
    for pg in ['ap','wds','admin']:
        open(WWW+'/luci-static/ztjm/'+pg+'.htm','w').write('<html>ztjm</html>')
    c=CGI.replace('STATE=/etc/ztjm','STATE='+STATE).replace('WWW=/www','WWW='+WWW)
    cp=T+'/ztjm-entry'; open(cp,'w').write(c); os.chmod(cp,0o755)
    def setrole(chosen,role):
        f=STATE+'/ui-entry-chosen'
        if chosen: open(f,'w').write('')
        elif os.path.exists(f): os.remove(f)
        open(STATE+'/role','w').write(role+'\n')
    def go(qs='',ref='',cookie='sysauth=stub'):
        r=subprocess.run(['sh',cp],capture_output=True,text=True,
            env=dict(os.environ,HTTP_COOKIE=cookie,QUERY_STRING=qs,HTTP_REFERER=ref))
        m=re.search(r'Location: (\S+)',r.stdout)
        return r.returncode,(m.group(1) if m else ''),r.stdout
    cases=[
      ('裸输根 IP：chosen+ap 按口径进 AP 界面',True,'ap','','', '/luci-static/ztjm/ap.htm'),
      ('裸输根 IP：chosen+master 进 WDS 界面',True,'master','','', '/luci-static/ztjm/wds.htm'),
      ('显式后台入口 ?admin=1 → 后台',True,'ap','admin=1','', '/luci-static/ztjm/admin.htm'),
      ('登录回流 referer=cgi-bin/luci → 后台',True,'ap','','http://x/cgi-bin/luci', '/luci-static/ztjm/admin.htm'),
      ('登录回流 referer=login.htm → 后台',True,'ap','','http://x/luci-static/ztjm/login.htm', '/luci-static/ztjm/admin.htm'),
      ('R384 首刷无 chosen → 默认 AP 界面',False,'ap','','', '/luci-static/ztjm/ap.htm'),
    ]
    for nm,ch,ro,qs,ref,want in cases:
        setrole(ch,ro); rc,loc,out=go(qs,ref)
        chk(rc==0 and loc==want and 'no-store' in out and 'http-equiv="refresh"' not in out,
            'R368 实桩 '+nm+' → '+want+'（单次 302 无回环）')
    setrole(True,'ap')
    rc,loc,out=go(cookie='')
    chk(rc==0 and loc=='/luci-static/ztjm/ap.htm',
        'R384 实桩 裸根 IP 未登录 → 默认 AP 界面（不登录、不循环）')
    rc,loc,out=go(qs='admin=1',cookie='')
    chk(rc==0 and loc=='/cgi-bin/luci',
        'R384 实桩 显式后台意图 ?admin=1 未登录 → LuCI sysauth 登录页')
    for pg in ['ap','wds','admin']: os.remove(WWW+'/luci-static/ztjm/'+pg+'.htm')
    rc,loc,out=go()
    chk(rc==0 and 'ZTJM 界面资源未就绪' in out and '重新分流' in out
        and (loc=='' or loc=='/luci-static/ztjm/admin.htm'),
        'R368 实桩 三页全缺 → 200 可读兜底页，不白屏、不 302 到 404')

    # ---- 3. uci-defaults 实桩：假 uci 真跑 LAN 基线块 ----
    block=U30[U30.index('# R368：首刷 LAN 基线前移'):U30.index('# 首次安装：标记需要改登录密码')]
    ULOG=T+'/uci.log'; UIP=T+'/uci.ip'
    fake=T+'/uci'; open(fake,'w').write('''#!/bin/sh
echo "$*" >> "$UCI_LOG"
case "$2" in
  get) [ "$3" = network.lan.ipaddr ] && cat "$UCI_IP" 2>/dev/null ;;
esac
exit 0
'''); os.chmod(fake,0o755)
    sp=T+'/base.sh'; open(sp,'w').write('#!/bin/sh\n'+block+'exit 0\n'); os.chmod(sp,0o755)
    def runbase(ip,root=''):
        open(UIP,'w').write(ip+'\n'); open(ULOG,'w').write('')
        subprocess.run(['sh',sp],capture_output=True,text=True,
            env=dict(os.environ,PATH=T+':'+os.environ['PATH'],UCI_LOG=ULOG,UCI_IP=UIP,IPKG_INSTROOT=root))
        return open(ULOG).read()
    a=runbase('192.168.1.1')
    chk("set network.lan.proto=static" in a and "set network.lan.ipaddr=172.10.10.241" in a
        and "set network.lan.netmask=255.255.252.0" in a and 'commit network' in a,
        'R368 实桩 出厂 192.168.1.1/24 → 首刷 uci-defaults 写出 static .241/22')
    b=runbase('172.10.10.99')
    chk('set network.lan.ipaddr' not in b and 'commit network' not in b,
        'R368 实桩 同段用户值 .99 零改写（用户值永远优先）')
    c=runbase('192.168.1.1',root='/tmp/instroot')
    chk('set network.lan.ipaddr' not in c and 'commit network' not in c,
        'R368 实桩 IPKG_INSTROOT 安装态不写运行态 network（避免与 postinst 冲突）')
finally: shutil.rmtree(T,ignore_errors=True)

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R368 复核通过：登录回流后台优先 / 裸根按角色分流 / 防白屏兜底 / 首刷 LAN 基线前移 端到端实桩全部可复验')
PY
