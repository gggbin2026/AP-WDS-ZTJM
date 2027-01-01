#!/bin/sh
# 第 133 项：R424 —— 假 uci 桩真跑复现 AP 截图、_if 同口径、w24_snr 不写死、
#            prepare 单链收敛静态断言 + 全仓消歧
python3 - <<'PYEOF'
import os,sys,io,json,re,tempfile,subprocess,shutil
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
CGI_SRC='package/ztjm-theme-common/files/www/cgi-bin/ztjm-data'
CGI=rd(CGI_SRC); YML=rd('.github/workflows/release.yml')
DOC=rd('firmware-integration/R424-618AP无线未启动与编译链精简意见.md')
LC=rd('scripts/local-check.sh'); LOG=rd('修改日志.md'); RM=rd('README.md')
TOT=rd('docs/三包分模式架构-现行口径.md'); LED=rd('scripts/patch-ledger.json')
GEN=rd('scripts/gen-release-notes.sh')

# ---- 1. CGI 静态：_if 同口径 / w24_snr 真值设备 ----
chk('V24_if="$R24_DEV"' in CGI and 'R430：页面「射频接口」显示真实 VAP netdev' in CGI,
    'R430：w24._if 显示 radio_dev 映射后的真实 netdev，与 5G 同口径')
chk('dump="$(iw dev "$R24_DEV" station dump 2>/dev/null)"' in CGI and 'R24_DEV="$(radio_dev "$W24_DEV")"' in CGI,
    'R429：w24_snr() 用 radio_dev 映射后的真值 netdev，不再写死 radio0')
chk(CGI.count('"_if":"')==3 and 'jstr "$R5_DEV"' in CGI and 'jstr "$V24_if"' in CGI,
    '三个 _if 输出位仍在（wireless/w24/traffic，13 段契约不破）')

# ---- 2. 假 uci 桩真跑 CGI（PATH 注入副本，逐字节仅 PATH 行不同）----
tmp=tempfile.mkdtemp(prefix='ztjm-r424-')
try:
    stub=tmp+'/uci'
    io.open(stub,'w').write(r'''#!/bin/sh
if [ "$1" = "-q" ] && [ "$2" = "show" ] && [ "$3" = "wireless" ]; then cat <<'D'
wireless.radio0=wifi-device
wireless.radio0.band='2g'
wireless.radio0.htmode='HE40'
wireless.radio1=wifi-device
wireless.radio1.band='5g'
wireless.radio1.htmode='HE160'
wireless.@wifi-iface[0]=wifi-iface
wireless.@wifi-iface[0].device='radio0'
wireless.@wifi-iface[0].ssid='AP_WIFI'
wireless.@wifi-iface[1]=wifi-iface
wireless.@wifi-iface[1].device='radio1'
wireless.@wifi-iface[1].ssid='WDS-Z'
D
exit 0; fi
exit 0
''')
    os.chmod(stub,0o755)
    test=tmp+'/ztjm-data-test'
    body=CGI.replace('PATH=/usr/sbin:/usr/bin:/sbin:/bin',
                     'PATH=%s:/usr/sbin:/usr/bin:/sbin:/bin'%tmp,1)
    io.open(test,'w').write(body); os.chmod(test,0o755)
    for f in ['/tmp/ztjm-data.cache','/tmp/ztjm-data.ts']:
        try: os.remove(f)
        except OSError: pass
    shutil.rmtree('/tmp/ztjm-data.lock',ignore_errors=True)
    p=subprocess.run(['sh',test],capture_output=True,text=True,timeout=90)
    try:
        s=p.stdout; d=json.loads(s[s.index('{'):])
    except Exception as e:
        d=None; chk(False,'CGI 真跑输出合法 13 段 JSON（%s / %s）'%(e,p.stderr[:300]))
    if d:
        chk(len(d)==13,'CGI 真跑 13 段合法')
        print('  [复现] wireless._if=%s ssid=%s ht=%s / w24._if=%s ssid=%s ht=%s'%(
            d['wireless']['_if'],d['wireless']['ssid'],d['wireless']['ht_mhz'],
            d['w24']['_if'],d['w24']['ssid'],d['w24']['ht_mhz']))
        chk(d['wireless']['_if']=='radio1' and d['wireless']['ssid']=='WDS-Z',
            '5G 复现截图：radio1 / WDS-Z（AP 固件串了 WDS 主段）')
        chk(d['w24']['_if']=='radio0' and d['w24']['ssid']=='AP_WIFI',
            '2.4G 复现截图且 _if 已是 radio0（不再是 @wifi-iface[1]）')
        chk('@wifi-iface' not in json.dumps([d['wireless']['_if'],d['w24']['_if']]),
            '两个 _if 都不再外显 UCI 段名')
        chk(d['wireless']['ht_mhz']==160 and d['w24']['ht_mhz']==40,
            '频宽真值 160 / 40 与截图一致')
        checks=[('channel',None),('freq_mhz',None),('txpower',None),('noise',None)]
        # iwinfo 缺能力 → null → 页面 --（截图全 -- 的自然结果）
        chk(all(d['wireless'][k] is None for k,_ in checks),
            '信道/频点/功率/噪声缺能力为 null → 页面 --，不编造')
finally:
    shutil.rmtree(tmp,ignore_errors=True)

# ---- 3. prepare 单链收敛静态断言 ----
for k in ['R424 · SDK 选取单链收敛','自仓缓存优先选定 SDK','if [ -n "$S54" ] && [ -n "$S618" ]; then',
          'R417 官方可达性探测：仅缓存未命中','R424 消歧：只在真走官方兜底时提示']:
    chk(k in YML,'prepare 单链收敛：%s'%k)
a=YML.find('R424 · SDK 选取单链收敛'); b=YML.find('# 严格单行输出')
seg=YML[a:b]
hit=seg.find('if [ -n "$S54" ] && [ -n "$S618" ]; then')
miss=seg.find('echo "--- R419 SDK 来源：缓存页不可达')
chk(hit>=0 and miss>hit,'命中分支在前、兜底分支在后')
hitbody=seg[hit:miss]
chk('pick "${TARGET' not in hitbody and 'fallback_pick "${FALLBACK' not in hitbody,
    '缓存命中分支里不再跑 pick / fallback_pick（消除白跑一轮）')
missbody=seg[miss:]
chk('pick "${TARGET' in missbody and 'fallback_pick "${FALLBACK' in missbody,
    'R417 探测只存在于未命中兜底分支')
for k in ['sdk54)  echo "$V" | grep -qE','sdk618) echo "$V" | grep -qE','CONFIG_USE_APK',
          '- label: 5.4-ipk','- label: 6.18-apk','R417 根修','R417 SDK 可达性',
          '回退官方下载（curl×2 → wget×2 / 240s 上限）']:
    chk(k in YML,'硬断言/不变量零删除：%s'%k)
try:
    import yaml; yaml.safe_load(io.open('.github/workflows/release.yml',encoding='utf-8'))
    chk(True,'release.yml YAML 解析通过')
except Exception as e: chk(False,'release.yml YAML 解析通过（%s）'%e)

# ---- 4. 意见单 / 全仓消歧 ----
for k in ['截图逐项复现','不是','WDS-Z','wifi-iface','BDF','caldata','hostapd','单链收敛',
          '一条硬断言都没删','占用低 / 丝滑','红线']:
    chk(k in DOC,'意见单含判据：%s'%k)
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('唯一日志',LOG),('现行总纲',TOT),('台账',LED),('完整历轮',HIST)]:
    chk('R424' in s,'%s 同步 R424 口径'%nm)
chk('verify-r424-iface-and-single-chain.sh' in LC and '== 133.' in LC,'第 133 项已挂 local-check')

print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R424 复核通过：AP 截图假 uci 桩真跑复现 / _if 同口径 / w24_snr 真值设备 / 单链收敛无白跑 / 硬断言零删除 / 全仓消歧')
PYEOF
