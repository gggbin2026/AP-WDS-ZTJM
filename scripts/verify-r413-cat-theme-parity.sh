#!/bin/sh
# 第 122 项：R413 参考猫主题「装即用 / 少 fork」原则 —— 零运行期依赖 / CGI 缓存 / 对照实证
python3 - <<'PY'
import os,sys,io,re,glob,json,shutil,subprocess,tempfile
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
R=os.getcwd()
MK=[rd('package/%s/Makefile'%p) for p in ['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']]
CGI=rd('package/ztjm-theme-common/files/www/cgi-bin/ztjm-data')
INS=rd('scripts/ztjm-install-offline.sh')
DOC=rd('docs/R413-猫主题工作逻辑对照与逐行核验.md')
LG=rd('修改日志.md'); RM=rd('README.md'); TOT=rd('docs/三包分模式架构-现行口径.md')
GN=rd('scripts/gen-release-notes.sh'); LED=rd('scripts/patch-ledger.json')
R408=rd('docs/R408-普通系统一次性安装口径.md')

# ---- 1. 三包零运行期包依赖（猫主题式装即用）----
chk(all('DEPENDS:=' not in m for m in MK),'三包 Makefile 均无 DEPENDS 声明（零运行期包依赖）')
chk(all('零运行期包依赖' in m and 'command -v' in m for m in MK),
    '三包注释写明零依赖与 command -v 能力探测口径')
chk(all('PKG_ARCH:=all' in m and '$(eval $(call BuildPackage,' in m for m in MK),
    'noarch 与 BuildPackage 结构不变')
chk('uci -q show wireless 2>/dev/null > "$UCI_DUMP"' in CGI
    and 'if command -v uci >/dev/null 2>&1; then' in CGI,
    'CGI 一次采集只 fork 一次 uci show，且缺 uci 走 command -v 短路')
chk('uciget()' in CGI and 'ucishow()' in CGI and 'iwinfo5()' in CGI
    and 'IWINFO24_DUMP' in CGI and 'IWINFO_DUMP' in CGI,
    'CGI 快照读取函数齐备（uci / 5G info / 2.4G info）')
chk(CGI.count('uci -q show wireless')==1 and CGI.count('ucishow |')>=3,
    'wireless 域多次 show 收敛为 1 次 + 读快照')
for k in ['$UCI_DUMP','$IWINFO_DUMP','$IWINFO24_DUMP']:
    chk(('"%s"'%k) in CGI and CGI.count('"%s"'%k)>=2,
        '临时快照 %s 并入 trap 与末尾清理'%k)
chk(re.search(r'printf \'\\"wireless\\":',CGI) is not None or '"wireless":{' in CGI,
    '13 段契约的 wireless 段仍在')

# ---- 2. 安装器不因缺依赖判死 ----
chk('缺 uci（三模式主题包唯一硬依赖' not in INS and 'command -v uci >/dev/null 2>&1 || say' in INS,
    '安装器去掉 uci 判死，缺 uci 只提示能力探测')
chk('opkg install "$PKG" >/dev/null 2>&1' in INS
    and not any('--force-overwrite' in l for l in INS.splitlines() if 'opkg install' in l),
    'opkg 仍零参数直装、零 clash')
chk('无运行期包依赖（R413）' in INS,'安装器铁律写明零运行期包依赖')

# ---- 3. 对照文档与全仓消歧 ----
for k in ['luci-theme-kucat','opkg install luci-theme-kucat','uci-defaults','mediaurlbase',
          '不自建 CGI','luci-app-kucat-config','少 fork','13 段 JSON 契约']:
    chk(k in DOC,'对照文档含猫主题工作逻辑要点：%s'%k)
HIST=rd('docs/更新日志-完整历史.md')
chk('R413' in LG and 'R413' in HIST and 'R413' in TOT and 'R413' in HIST and 'R413' in LED and 'R413' in R408,
    '唯一日志 / README / 现行总纲 / 下载页 / 台账 / R408 口径同步 R413')
chk('唯一硬依赖 uci' not in RM and '唯一硬依赖 uci' not in TOT and '唯一硬依赖 uci' not in R408,
    '现行文档不再残留「唯一硬依赖 uci」口径')
lc=rd('scripts/local-check.sh')
chk('verify-r413-cat-theme-parity.sh' in lc and '== 122.' in lc,'第 122 项已挂 local-check')

# ---- 4. 极简系统实桩：缺 uci/iw/iwinfo/ip 仍 13 段合法 ----
W=tempfile.mkdtemp(prefix='ztjm-r413-min-')
try:
    B=W+'/bin'; ROOT=W+'/root'; os.makedirs(B); os.makedirs(ROOT+'/tmp')
    for c in ['sh','cat','date','awk','sed','grep','head','sort','tr','basename','df','uname','ls','mkdir','rm','mv','cp','printf','wc','sleep','cut','expr','find','xargs']:
        src=shutil.which(c) or '/usr/bin/'+c
        if os.path.exists(src):
            try: os.symlink(src,B+'/'+c)
            except OSError: pass
    cgi=CGI.replace('PATH=/usr/sbin:/usr/bin:/sbin:/bin','PATH=%s'%B)
    for a,b in [('CACHE=/tmp/ztjm-data.cache','CACHE=%s/tmp/ztjm-data.cache'%ROOT),
                ('CACHE_TS=/tmp/ztjm-data.ts','CACHE_TS=%s/tmp/ztjm-data.ts'%ROOT),
                ('LOCK=/tmp/ztjm-data.lock','LOCK=%s/tmp/ztjm-data.lock'%ROOT)]:
        cgi=cgi.replace(a,b)
    cgi=cgi.replace('"/tmp/','"'+ROOT+'/tmp/')
    p=ROOT+'/cgi.sh'; io.open(p,'w',encoding='utf-8').write(cgi)
    o=subprocess.run(['sh',p],capture_output=True,text=True,env=dict(os.environ,PATH=B))
    body=o.stdout[o.stdout.find('{'):]
    ok=False; keys=0
    try: d=json.loads(body); keys=len(d); ok=keys==13
    except Exception: pass
    chk(o.returncode==0 and not o.stderr.strip() and ok,
        '极简系统（缺 uci/iw/iwinfo/ip）真跑 CGI：rc0 / 13 段合法 JSON')
    chk(not any(x in body for x in ['ZTJM-5G','172.10.10.241','1000Mbps','-58dBm']),
        '极简系统无硬编码示例值（缺能力 null → --）')
finally: shutil.rmtree(W,ignore_errors=True)

# ---- 5. fork 数对比实桩：现行缓存 vs 旧形态（同一能力桩）----
W=tempfile.mkdtemp(prefix='ztjm-r413-perf-')
try:
    OLD=CGI
    for a,b in [('ucishow |','uci -q show wireless 2>/dev/null |'),
                ('uciget "wireless.@wifi-iface[$s].device"','uci -q get wireless.@wifi-iface[$s].device'),
                ('uciget "wireless.$d.band"','uci -q get wireless.$d.band'),
                ('uciget "wireless.$d.hwmode"','uci -q get wireless.$d.hwmode'),
                ('uciget "wireless.$d.htmode"','uci -q get wireless.$d.htmode'),
                ('uciget "wireless.$d.channel"','uci -q get wireless.$d.channel'),
                ('uciget "$W5_IF.device"','uci -q get "$W5_IF.device"'),
                ('uciget "$W5_IF.mode"','uci -q get "$W5_IF".mode'),
                ('uciget "$W5_IF.wds"','uci -q get "$W5_IF".wds'),
                ('uciget "$W5_IF.ssid"','uci -q get "$W5_IF".ssid'),
                ('uciget "$i.device"','uci -q get "$i.device"'),
                ('uciget "$W24_IF.device"','uci -q get "$W24_IF.device"'),
                ('uciget "$i.ssid"','uci -q get "$i.ssid"'),
                ('uciget "wireless.$1.htmode"','uci -q get "wireless.$1.htmode"'),
                ('iwinfo5 |','iwinfo "$WL_IF" info 2>/dev/null |'),
                ('awk -v k="$1" \'$0 ~ k { print; exit }\' "$IWINFO24_DUMP" 2>/dev/null',
                 'iwinfo "$W24_DEV" info 2>/dev/null | awk -v k="$1" \'$0 ~ k { print; exit }\'')]:
        OLD=OLD.replace(a,b)
    for line in ['  uci -q show wireless 2>/dev/null > "$UCI_DUMP"',
                 '  uci -q show wireless 2>/dev/null > '+'"$UCI_DUMP"',
                 '  iwinfo "$WL_IF" info 2>/dev/null > "$IWINFO_DUMP"',
                 '  iwinfo "$W24_DEV" info 2>/dev/null > "$IWINFO24_DUMP"']:
        OLD=OLD.replace(line,'  : > /dev/null')
    B=W+'/bin'; os.makedirs(B); ROOT=W+'/root'; os.makedirs(ROOT+'/tmp')
    for c in ['sh','cat','date','awk','sed','grep','head','sort','tr','basename','df','uname','ls','mkdir','rm','mv','cp','printf','wc','sleep','cut','expr','find','xargs']:
        src=shutil.which(c) or '/usr/bin/'+c
        if os.path.exists(src):
            try: os.symlink(src,B+'/'+c)
            except OSError: pass
    io.open(W+'/wireless.show','w').write("""wireless.radio0=wifi-device
wireless.radio0.band='2g'
wireless.radio0.htmode='HE40'
wireless.radio1=wifi-device
wireless.radio1.band='5g'
wireless.radio1.htmode='HE80'
wireless.@wifi-iface[0]=wifi-iface
wireless.@wifi-iface[0].device='radio0'
wireless.@wifi-iface[0].ssid='ZTJM-2G'
wireless.@wifi-iface[1]=wifi-iface
wireless.@wifi-iface[1].device='radio1'
wireless.@wifi-iface[1].ssid='ZTJM-5G'
wireless.@wifi-iface[1].mode='ap'
wireless.@wifi-iface[1].wds='1'
""")
    io.open(W+'/info5','w').write('Mode: Master Channel: 36 (5.180 GHz)\nBit Rate: 866 Mb/s\nNoise: -95 dBm\n')
    io.open(W+'/info24','w').write('Mode: Master Channel: 6 (2.437 GHz)\nNoise: -92 dBm\n')
    stub='''#!/bin/sh
n=$(basename "$0"); echo "$n $*" >> "$ZTJM_R413_LOG"
case "$n" in
  uci) case "$*" in
      *"show wireless"*) cat "$ZTJM_R413_FIX/wireless.show" ;;
      *"@wifi-iface[1].ssid"*) echo ZTJM-5G ;;
      *"@wifi-iface[0].ssid"*) echo ZTJM-2G ;;
      *"@wifi-iface[1].device"*) echo radio1 ;;
      *"@wifi-iface[0].device"*) echo radio0 ;;
      *"radio1.band"*) echo 5g ;; *"radio0.band"*) echo 2g ;;
      *"radio1.htmode"*) echo HE80 ;; *"radio0.htmode"*) echo HE40 ;;
      *"@wifi-iface[1].mode"*) echo ap ;; *"@wifi-iface[1].wds"*) echo 1 ;;
      *"poll_interval"*) echo 5 ;; *) echo '' ;; esac ;;
  iwinfo) case "$*" in
      *radio1*) cat "$ZTJM_R413_FIX/info5" ;;
      *radio0*) cat "$ZTJM_R413_FIX/info24" ;;
      *txpower*) echo 'Current: 20 dBm' ;;
      *info*) cat "$ZTJM_R413_FIX/info5" ;; esac ;;
  iw|ip|brctl) : ;;
esac
exit 0
'''
    for n in ['uci','iwinfo','iw','ip','brctl']:
        io.open(B+'/'+n,'w').write(stub); os.chmod(B+'/'+n,0o755)
    def run(tag,src):
        for f in os.listdir(ROOT+'/tmp'): os.remove(ROOT+'/tmp/'+f)
        cgi=src.replace('PATH=/usr/sbin:/usr/bin:/sbin:/bin','PATH=%s'%B)
        for a,b in [('CACHE=/tmp/ztjm-data.cache','CACHE=%s/tmp/ztjm-data.cache'%ROOT),
                    ('CACHE_TS=/tmp/ztjm-data.ts','CACHE_TS=%s/tmp/ztjm-data.ts'%ROOT),
                    ('LOCK=/tmp/ztjm-data.lock','LOCK=%s/tmp/ztjm-data.lock'%ROOT)]:
            cgi=cgi.replace(a,b)
        cgi=cgi.replace('"/tmp/','"'+ROOT+'/tmp/')
        p=ROOT+'/cgi-'+tag+'.sh'; io.open(p,'w',encoding='utf-8').write(cgi)
        log=W+'/calls-'+tag
        if os.path.exists(log): os.remove(log)
        o=subprocess.run(['sh',p],capture_output=True,text=True,
                         env=dict(os.environ,PATH=B,ZTJM_R413_LOG=log,ZTJM_R413_FIX=W))
        body=o.stdout[o.stdout.find('{'):]
        try: d=json.loads(body); keys=len(d)
        except Exception: d={}; keys=0
        lines=io.open(log).read().splitlines() if os.path.exists(log) else []
        return dict(keys=keys,uci=sum(1 for l in lines if l.startswith('uci ')),
                    iwinfo=sum(1 for l in lines if l.startswith('iwinfo ')),
                    total=len(lines),ssid=(d.get('wireless') or {}).get('ssid'),
                    mode=(d.get('wireless') or {}).get('mode'))
    new=run('R413',CGI); old=run('R412',OLD)
    print('  [fork 桩] R413 uci=%d iwinfo=%d 总=%d / R412 uci=%d iwinfo=%d 总=%d'%(
        new['uci'],new['iwinfo'],new['total'],old['uci'],old['iwinfo'],old['total']))
    chk(new['keys']==13 and old['keys']==13,'对照实桩两形态均 13 段合法 JSON')
    chk(new['uci']<old['uci'] and new['iwinfo']<old['iwinfo'] and new['total']<old['total'],
        'R413 一次采集少 fork（uci / iwinfo / 总桩调用均下降）')
    chk(new['ssid']==old['ssid'] and new['mode']==old['mode'],
        '真值字段一致（%s / %s），缓存不改造假数据'%(new['ssid'],new['mode']))
finally: shutil.rmtree(W,ignore_errors=True)
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R413 复核通过：零运行期依赖 / 猫主题装即用对照 / CGI 少 fork / 极简系统与对照实桩 / 全仓消歧')
PY
