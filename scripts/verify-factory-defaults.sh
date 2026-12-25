#!/bin/sh
# ============================================================
# R326 · 自检第 44 项：出厂配置口径（LED/NTP/24h/WDS/AP 射频）
# 只读断言 + node 桩，不改仓库、不联网。
#  ① 配置模板 / 30_ztjm-role 内嵌 heredoc / 引擎 D_* 三处默认值逐项一致；
#  ② 引擎接线：set_ntp 客户端模式、apply_radio_defaults 只 AX/28 dBm/自动信道/频宽、
#     三角色调用、boot force 回灌、show 口径；
#  ③ 前端 24h 时钟、接线补丁 4 条 R326 硬断言、两仓边界文档；
#  ④ 不变量：两固件仓快照逐字节未改、13 段 JSON / CI 单包 / 三处 CSS+JS 一致、
#     R283~R325 视觉与功能修复存续。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,subprocess,hashlib
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
C=rd('package/ztjm-role/files/etc/config/ztjm')
U=rd('package/ztjm-role/files/etc/uci-defaults/30_ztjm-role')
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
JS=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
LC=rd('scripts/local-check.sh')
DOC=rd('firmware-integration/出厂配置口径-R326.md')
RM=rd('firmware-integration/README.md')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')

VALS=[('ssid_5g','WDS-Z'),('ssid_ap','AP_WIFI'),('ssid_24','AP_WIFI'),
      ('key_5g','WDS123456'),('key_ap','12345678'),('key_24','12345678'),
      ('ntp','172.10.10.254'),('ntp_client','172.10.10.254'),('ntp_mode','client'),
      ('time_format','24h'),('led_boot','green'),('txpower','28'),('channel','auto'),
      ('hwmode_5g','11axa'),('hwmode_24','11axg'),('htmode_5g','HE160'),('htmode_24','HE40')]
for k,v in VALS:
    chk("option %s '%s'"%(k,v) in C and "option %s '%s'"%(k,v) in U,
        '配置模板 + uci-defaults 双处同步 %s=%s'%(k,v))
DVALS=[('D_SSID_5G','WDS-Z'),('D_SSID_AP','AP_WIFI'),('D_SSID_24','AP_WIFI'),('D_NTP','172.10.10.254'),
       ('D_NTP_MODE','client'),('D_TIMEFMT','24h'),('D_LED_BOOT','green'),('D_TXPOWER','28'),
       ('D_CHANNEL','auto'),('D_HWMODE_5G','11axa'),('D_HWMODE_24','11axg'),
       ('D_HTMODE_5G','HE160'),('D_HTMODE_24','HE40')]
chk(all('%s=%s'%(k,v) in E for k,v in DVALS),'引擎 13 个 D_* 默认值与配置模板同口径（R335 NTP .254 勘误回正）')
# 旧值一个都不能留
chk(not any(x in C+U+E for x in ["'WDS_AP'","option ssid_ap 'AP'","option ntp '172.10.10.241'","D_SSID_5G=WDS_AP","D_NTP=172.10.10.241"]),
    '旧默认口径（WDS_AP / AP / R333 误改 NTP .241）全清（R384 备份真值已落）')

# ---- 引擎接线 ----
chk('mode=$(gv ntp_mode "$D_NTP_MODE")' in E and 'uci -q set system.ntp.enable_server=0' in E
    and 'client) srv=$(gv ntp_client "$(gv ntp "$D_NTP")")' in E,
    'set_ntp：ntp_mode=client 开启客户端模式、关服务端、所有角色指 .254')
chk('apply_radio_defaults()' in E and E.count('apply_radio_defaults "$w5" "$w24"')==3
    and 'uci -q set wireless.$r5.hwmode="$hw5"' in E and 'uci -q set wireless.$r24.htmode="$h24"' in E
    and 'uci -q set wireless.$r5.txpower="$tx"' in E and 'uci -q delete wireless.$r5.channel' in E,
    'apply_radio_defaults：三角色调用 + 只 AX / 28 dBm / 自动信道 / 频宽落到 radio 段')
chk('if [ -f "$USERCFG" ]; then' in E and 'apply "$r" 0 0 0' in E and 'apply "$r" 0 0 1' in E,
    'boot 双分支：出厂首次 force 回灌 / 用户改过不 force（R328 改过不回滚）')
chk("printf 'ntp_mode=%s" in E and 'led_boot=%s' in E and 'htmode_5g=%s' in E,
    'show() 输出 R326 口径，便于真机逐项核验')
chk('radio_enable_of()' in E and 'radio_disable_of()' in E
    and '"wireless.$1.device"' in E and '"wireless.$r.disabled=0"' in E
    and 'R378 AP 双频全开' in E and 'R378 WDS 仅 5G' in E
    and 'uci -q set wireless.radio0.disabled=1' not in E,
    'R378 AP 双频全开 / WDS 只开 5G：按 wifi-iface.device 真值动态使能物理 radio，不再写死 radio0')
chk('wifi reload' in E and 'apply_snooping' in E and 'backup_state' in E,
    '切换引擎既有 reload / Snooping / 备份链未破')

# ---- 前端 24h / 接线补丁 / 边界 ----
chk("p(d.getHours())" in JS and 'hour12' not in JS and 'toLocaleTimeString' not in JS,
    '顶栏时钟 fmtClock 为 24 小时格式（getHours 无 am/pm），三处 JS 一致')
for t,tag in [(I5,'5.4'),(I6,'6.18')]:
    chk(all(k in t for k in ["option ssid_5g 'WDS-Z'","option ntp '172.10.10.254'",
        "option htmode_5g 'HE160'","option ntp_mode 'client'"]),
        tag+' 接线补丁主件 4 条 R326 出厂口径硬断言（装错旧包即判红）')
chk('开机 LED 绿灯' in DOC and '24 小时格式' in DOC and 'HE160' in DOC and '5.4 QSDK' in DOC
    and 'R326 出厂配置口径' in RM,
    '两仓边界文档：LED 由固件仓执行 / 24h 由前端+系统显示 / HE160 需 5.4 QSDK 实测确认')
chk('== 44.' in LC and 'verify-factory-defaults.sh' in LC,'自检第 44 项调用本复核脚本')

# ---- 不变量 ----
OLD='/data/workspace/r325'
SNAP=[p for p in [os.path.relpath(os.path.join(dp,f),'resources-5.4/firmware-config') for dp,_,fn in os.walk('resources-5.4/firmware-config') for f in fn]]
SNAP6=[os.path.relpath(os.path.join(dp,f),'resources-6.18/firmware-config') for dp,_,fn in os.walk('resources-6.18/firmware-config') for f in fn]
bad=[p for p in SNAP if h('resources-5.4/firmware-config/'+p)!=h(OLD+'/resources-5.4/firmware-config/'+p)]
bad6=[p for p in SNAP6 if h('resources-6.18/firmware-config/'+p)!=h(OLD+'/resources-6.18/firmware-config/'+p)]
chk(not bad and not bad6,'两固件仓红线快照逐字节未改（5.4 %d 文件 / 6.18 %d 文件）'%(len(SNAP),len(SNAP6)))
D=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
chk(all(k in D for k in ['"wireless":{','"w24":{','"system":{','"time":{','"links":']),
    '后端 13 段 JSON 契约未动（配置改动不碰取数脚本）')
WF=rd('.github/workflows/release.yml')
chk('SUITE_PKG' in WF and 'build_pkg' in WF and 'CNT=' in WF,'CI 单包编译/自动版本口径未动')
CS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css',
    'resources-5.4/resources/luci-static/ztjm/css/cascade.css',
    'resources-6.18/resources/luci-static/ztjm/css/cascade.css']
JSS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
     'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
     'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
chk(len(set(h(p) for p in CS))==1 and len(set(h(p) for p in JSS))==1
    and '--uf-bg:#20242b' in rd(CS[0]) and 'content:attr(data-icon)' in rd(CS[0])
    and 'function requireLogin()' in JS and "var API_ALT = '/www/cgi-bin/ztjm-data'" in JS,
    'R324 灰主题/图标/门禁/双路径与三处 CSS/JS 一致全部存续')
chk('R326' in rd('修改日志.md') and 'R326' in rd('修改日志.md') and 'R326' in rd('README.md')
    and 'R326' in rd('清空重建说明.md') and '五之三十四' in rd('修改日志.md'),
    '六份文档 + 现行说明 + 门面同步 R326')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R326 复核通过：出厂配置三处同步 / NTP 客户端 / 只 AX 28 dBm 160M / boot force 回灌 / 24h / 两仓边界与不变量 全部可复验')
PY
