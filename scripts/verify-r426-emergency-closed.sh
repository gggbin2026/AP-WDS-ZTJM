#!/bin/sh
# 第 135 项：R426 —— 应急回帖真值判读实桩（up=true / ifname / txpower 钳位 / 密钥残留），
#            新段名（radio2/radio3 带 path）假 uci 桩真跑 CGI 验证 13 段与 _if，零越界与全仓消歧
python3 - <<'PYEOF'
import os,sys,io,re,json,tempfile,shutil,subprocess
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
DOC=rd('firmware-integration/R426-应急闭环与固件仓固化清单.md')
CGI_SRC='package/ztjm-theme-common/files/www/cgi-bin/ztjm-data'; CGI=rd(CGI_SRC)
YML=rd('.github/workflows/release.yml')
LC=rd('scripts/local-check.sh'); LOG=rd('修改日志.md'); RM=rd('README.md')
TOT=rd('docs/三包分模式架构-现行口径.md'); LED=rd('scripts/patch-ledger.json')
GEN=rd('scripts/gen-release-notes.sh')

# ---- 1. 应急回帖真值片段（逐字摘自用户日志）----
STATUS='''
"radio2": { "up": true, "retry_setup_failed": false,
  "config": {"type":"mac80211","band":"2g","channel":"auto","country":"CN",
             "htmode":"HE40","path":"platform/soc@0/c000000.wifi","txpower":28},
  "interfaces": [{"config":{"mode":"ap","ssid":"AP_WIFI","key":"12345678","device":["radio2"]},
                   "ifname":"phy0-ap0"}] }
"radio3": { "up": true, "retry_setup_failed": false,
  "config": {"type":"mac80211","band":"5g","channel":"auto","country":"CN",
             "htmode":"HE160","path":"platform/soc@0/b00a040.wifi","txpower":28},
  "interfaces": [{"config":{"mode":"ap","ssid":"AP_5G","key":"WDS123456","device":["radio3"]},
                   "ifname":"phy1-ap0"}] }
'''
IWDEV='''
phy#1
  Interface phy1-ap0
    type AP
    txpower 24.00 dBm
phy#0
  Interface phy0-ap0
    type AP
    txpower 25.00 dBm
'''

ups=set(re.findall(r'"(radio\d)": \{ "up": true, "retry_setup_failed": false',STATUS))
paths=dict(re.findall(r'"htmode":"(\w+)","path":"([^"]+)"',STATUS))
ifnames=set(re.findall(r'"ifname":"([^"]+)"',STATUS))
ssids=re.findall(r'"ssid":"([^"]+)"',STATUS)
keys=re.findall(r'"key":"([^"]+)"',STATUS)
chk(ups=={'radio2','radio3'},'判读：应急后恰好两段 up=true 且 retry_setup_failed=false（实得 %s）'%sorted(ups))
chk(len(ifnames)==2 and all(x.startswith('phy') and x.endswith('-ap0') for x in ifnames),
    '判读：两个真 AP 接口 phy0-ap0/phy1-ap0（不是 wlan*）')
chk('wlan' not in IWDEV,'判读：iw dev 无 wlan* → ip a|grep wlan 空不是故障')
chk(set(paths)=={'HE40','HE160'} and 'c000000.wifi' in str(paths) and 'b00a040.wifi' in str(paths),
    '判读：HE40/HE160 与两段 path 逐字对应')
real=sorted(float(x) for x in re.findall(r'txpower ([0-9.]+) dBm',IWDEV))
chk(real==[24.0,25.0] and all(x<28 for x in real),
    '判读：实测 24/25 dBm < UCI 28 → regulatory/eFuse 钳位真值（实得 %s）'%real)
chk(set(ssids)=={'AP_WIFI','AP_5G'},'判读：AP 口径双频 SSID（实得 %s）'%ssids)
chk('WDS123456' in keys,'判读：5G 密钥仍是 WDS 主残留 → 固件仓须按模式分离密钥')
chk('WDS-Z' not in ssids,'判读：应急后 5G SSID 已不是 WDS-Z')

# ---- 2. 新段名（radio2/radio3 带 path）假 uci 桩真跑 CGI ----
tmp=tempfile.mkdtemp(prefix='ztjm-r426-')
try:
    stub=tmp+'/uci'
    io.open(stub,'w').write(r'''#!/bin/sh
if [ "$1" = "-q" ] && [ "$2" = "show" ] && [ "$3" = "wireless" ]; then cat <<'D'
wireless.radio2=wifi-device
wireless.radio2.type='mac80211'
wireless.radio2.path='platform/soc@0/c000000.wifi'
wireless.radio2.band='2g'
wireless.radio2.country='CN'
wireless.radio2.channel='auto'
wireless.radio2.htmode='HE40'
wireless.radio2.txpower='28'
wireless.radio2.disabled='0'
wireless.radio3=wifi-device
wireless.radio3.type='mac80211'
wireless.radio3.path='platform/soc@0/b00a040.wifi'
wireless.radio3.band='5g'
wireless.radio3.country='CN'
wireless.radio3.channel='auto'
wireless.radio3.htmode='HE160'
wireless.radio3.txpower='28'
wireless.radio3.disabled='0'
wireless.@wifi-iface[0]=wifi-iface
wireless.@wifi-iface[0].device='radio3'
wireless.@wifi-iface[0].network='lan'
wireless.@wifi-iface[0].mode='ap'
wireless.@wifi-iface[0].ssid='AP_5G'
wireless.@wifi-iface[0].key='WDS123456'
wireless.@wifi-iface[1]=wifi-iface
wireless.@wifi-iface[1].device='radio2'
wireless.@wifi-iface[1].network='lan'
wireless.@wifi-iface[1].mode='ap'
wireless.@wifi-iface[1].ssid='AP_WIFI'
wireless.@wifi-iface[1].key='12345678'
D
exit 0; fi
exit 0
''')
    os.chmod(stub,0o755)
    test=tmp+'/cgi'
    io.open(test,'w').write(CGI.replace('PATH=/usr/sbin:/usr/bin:/sbin:/bin',
        'PATH=%s:/usr/sbin:/usr/bin:/sbin:/bin'%tmp,1)); os.chmod(test,0o755)
    for f in ['/tmp/ztjm-data.cache','/tmp/ztjm-data.ts']:
        try: os.remove(f)
        except OSError: pass
    shutil.rmtree('/tmp/ztjm-data.lock',ignore_errors=True)
    p=subprocess.run(['sh',test],capture_output=True,text=True,timeout=90)
    try: d=json.loads(p.stdout[p.stdout.index('{'):])
    except Exception as e: d=None; chk(False,'新段名 CGI 真跑输出合法 13 段（%s / %s）'%(e,p.stderr[:300]))
    if d:
        chk(len(d)==13,'新段名 CGI 真跑 13 段合法')
        print('  [CGI 新段名] 5G=%s/%s/%s  2.4G=%s/%s/%s  radios=%s'%(
            d['wireless']['_if'],d['wireless']['ssid'],d['wireless']['ht_mhz'],
            d['w24']['_if'],d['w24']['ssid'],d['w24']['ht_mhz'],d['wireless']['radio_count']))
        chk(d['wireless']['_if']=='radio3' and d['wireless']['ssid']=='AP_5G',
            'w5_iface 按 band=5g 找到 radio3（不写死段名）')
        chk(d['w24']['_if']=='radio2' and d['w24']['ssid']=='AP_WIFI',
            'w24_iface 走非 5G 兜底找到 radio2；_if 与 5G 同口径（radio 名）')
        chk(d['wireless']['ht_mhz']==160 and d['w24']['ht_mhz']==40,
            'HE160/HE40 真值与 wifi status 一致')
        chk(d['wireless']['radio_count']==2,'radio_count=2 与两段 up=true 一致')
        chk('@wifi-iface' not in json.dumps([d['wireless']['_if'],d['w24']['_if']]),
            '两个 _if 不外显 UCI 段名（R424 口径保持）')
finally:
    shutil.rmtree(tmp,ignore_errors=True)

# ---- 3. 零越界静态核验 ----
chk('V24_if="$R24_DEV"' in CGI and 'iw dev "$R24_DEV" station dump' in CGI,
    'R424 两处 CGI 修正仍在（R429 起设备名走 radio_dev 真值映射）')
chk(CGI.count('uci -q show wireless')==1 and 'uci set ' not in CGI and 'wifi reload' not in CGI,
    'ztjm-data 只读 uci，无写配置 / 无起 VAP')
chk('R424 · SDK 选取单链收敛' in YML and 'if [ -n "$S54" ] && [ -n "$S618" ]; then' in YML,
    'R424 编译链单链仍在（本轮零改动）')

# ---- 4. 意见单判据 / 固化清单 ----
for k in ['应急结果：成功','唯一机制因','ip a','phy0-ap0','24.00','25.00','WDS123456',
          'overlay','刷机','编译期固化','S97nwrt-wifi-heal','nss-wifi','别动已正常',
          '主题仓没有需要修的代码','零改动','红线']:
    chk(k in DOC,'意见单含：%s'%k)
for k in ["radio2` → `platform/soc@0/c000000.wifi","radio3` → `platform/soc@0/b00a040.wifi",
          '按模式分离','AP 自己的密钥','wds=1','验收口径按真值']:
    chk(k in DOC,'固化清单含：%s'%k)

# ---- 5. 全仓消歧 ----
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('唯一日志',LOG),('现行总纲',TOT),('台账',LED),('完整历轮',HIST)]:
    chk('R426' in s,'%s 同步 R426 口径'%nm)
chk('verify-r426-emergency-closed.sh' in LC and '== 135.' in LC,'第 135 项已挂 local-check')

print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R426 复核通过：应急真值判读 / 新段名 CGI 13 段真桩 / 主题仓无需改码 / 固化清单齐 / 零越界 / 全仓消歧')
PYEOF
