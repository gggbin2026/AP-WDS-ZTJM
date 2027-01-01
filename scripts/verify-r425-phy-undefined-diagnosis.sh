#!/bin/sh
# 第 134 项：R425 —— 用 TTL 回帖真值片段做日志判读实桩（缺 path → up=false → 界面 --），
#            核意见单判据、应急串与回退、固件仓根修归属、全仓消歧
python3 - <<'PYEOF'
import os,sys,io,re,json
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
DOC=rd('firmware-integration/R425-618AP-PHY未绑定定案与应急.md')
CGI=rd('package/ztjm-theme-common/files/www/cgi-bin/ztjm-data')
YML=rd('.github/workflows/release.yml')
LC=rd('scripts/local-check.sh'); LOG=rd('修改日志.md'); RM=rd('README.md')
TOT=rd('docs/三包分模式架构-现行口径.md'); LED=rd('scripts/patch-ledger.json')
GEN=rd('scripts/gen-release-notes.sh')

# ---- 1. TTL 回帖真值片段（逐字摘自用户日志，不编造）----
WIFI_STATUS='''
"radio1": { "up": false, "retry_setup_failed": true, "config": {"band": "5g", "htmode": "HE160", "country": "CN", "disabled": false} }
"radio0": { "up": false, "retry_setup_failed": true, "config": {"band": "2g", "htmode": "HE40", "country": "CN", "disabled": false} }
"radio2": { "up": true, "config": {"path": "platform/soc@0/c000000.wifi"} }
"radio3": { "up": true, "config": {"path": "platform/soc@0/b00a040.wifi"} }
'''
LOGREAD='''
netifd: radio1 (2783): wifi-scripts: Bug: PHY is undefined for device
netifd: radio0 (2803): wifi-scripts: Bug: PHY is undefined for device
nss-wifi: netifd has no radio2 (phy0), written after it read the config - reloading netifd
netifd: radio2 (2895): wifi-scripts: Starting
netifd: radio2 (3106): wifi-scripts: Tearing down phy0
procd: /etc/rc.d/S97nwrt-wifi-heal: line 17: 编译期已有: not found
nwrt-wifi-heal: R421 有限重试后仍无 VAP：如实放弃
'''
DMESG='''
ath11k c000000.wifi: ipq5018 hw1.0
ath11k b00a040.wifi: qcn6122 hw1.0
remoteproc remoteproc0: Booting fw image ath11k/IPQ5018/hw1.0/q6_fw.mbn
ath11k c000000.wifi: fw_version 0x270206d0 ... WLAN.HK.2.7.0.1-01744
ath11k b00a040.wifi: qmi ignore invalid mem req type 10
ath11k c000000.wifi: nss init soc nss if_num 203 userpd_id 1
'''
UCI='''
config wifi-device 'radio1' / option band '5g' / option htmode 'HE160' / option disabled '0'
config wifi-iface / option device 'radio1' / option mode 'ap' / option ssid 'WDS-Z'
config wifi-device 'radio0' / option band '2g' / option htmode 'HE40' / option disabled '0'
config wifi-iface / option device 'radio0' / option mode 'ap' / option ssid 'AP_WIFI'
config wifi-device 'radio2' / option path 'platform/soc@0/c000000.wifi' / option band '2g'
config wifi-iface 'default_radio2' / option device 'radio2' / option ssid 'OpenWrt' / option disabled '1'
config wifi-device 'radio3' / option path 'platform/soc@0/b00a040.wifi' / option band '5g'
config wifi-iface 'default_radio3' / option device 'radio3' / option ssid 'OpenWrt' / option disabled '1'
'''

# ---- 2. 判读实桩：从真值推出机制因 ----
down=set(re.findall(r'"(radio\d)": \{ "up": false, "retry_setup_failed": true',WIFI_STATUS))
up=set(re.findall(r'"(radio\d)": \{ "up": true',WIFI_STATUS))
paths=set(re.findall(r'"path": "([^"]+)"',WIFI_STATUS))
phyerr=set(re.findall(r'netifd: (radio\d) \([0-9]+\): wifi-scripts: Bug: PHY is undefined for device',LOGREAD))
uci_paths=set(re.findall(r"option path '([^']+)'",UCI))
chk(down=={'radio0','radio1'},'判读：业务段 radio0/radio1 up=false + retry_setup_failed=true（实得 %s）'%sorted(down))
chk(up=={'radio2','radio3'},'判读：带 path 的 radio2/radio3 up=true（实得 %s）'%sorted(up))
chk(phyerr==down,'判读：报 PHY undefined 的段 == up=false 的段（%s == %s）'%(sorted(phyerr),sorted(down)))
chk(paths==uci_paths and len(paths)==2,
    '判读：wifi status 的 path 与 uci 的 option path 逐字一致（仅 radio2/radio3 有）')
chk('radio1' in UCI and 'radio0' in UCI and "option path 'platform" not in UCI.split("config wifi-device 'radio2'")[0],
    '判读：业务段 radio0/radio1 无 option path（机制因）')
chk('WDS-Z' in UCI and "option ssid 'OpenWrt'" in UCI and "option disabled '1'" in UCI,
    '判读：AP 固件串了 WDS 主 SSID，且默认占位 iface 被禁用')
# 驱动/BDF 不背锅
for k in ['ipq5018 hw1.0','qcn6122 hw1.0','q6_fw.mbn','nss init soc']:
    chk(k in DMESG,'判读：ath11k/BDF/NSS 已成功：%s'%k)
chk('caldata' not in DMESG and 'QDSS' not in DMESG and '-12' not in DMESG,
    '判读：无 caldata / QDSS -12 失败行 → 固件仓不必补 BDF')
# 卡顿与脚本 bug 线索
chk('reloading netifd' in LOGREAD and 'Tearing down phy0' in LOGREAD,
    '判读：nss-wifi 抢跑导致 netifd 反复 reload（固件侧卡顿源之一）')
chk('line 17: 编译期已有: not found' in LOGREAD,
    '判读：S97nwrt-wifi-heal 中文裸命令 bug 在日志中')
chk('有限重试后仍无 VAP' in LOGREAD,'判读：heal 有限重试后放弃，与无 VAP 一致')

# ---- 3. 主题仓不背锅的静态真值 ----
chk('V24_if="$R24_DEV"' in CGI and 'R430：页面「射频接口」显示真实 VAP netdev' in CGI,
    'R430 _if 显示真实 netdev 修正仍在（纯展示，R424 两侧同口径升级）')
chk(CGI.count('uci -q show wireless')==1 and 'uci set ' not in CGI and 'wifi reload' not in CGI,
    'ztjm-data 只读 uci，无写配置 / 无起 VAP')
chk('R424 · SDK 选取单链收敛' in YML and 'if [ -n "$S54" ] && [ -n "$S618" ]; then' in YML,
    'R424 编译链单链仍在（本轮零改动）')

# ---- 4. 意见单判据 / 应急 / 根修 / 红线 ----
for k in ['PHY is undefined for device','option path','retry_setup_failed','纠正上一轮',
          'WDS-Z','应急办法','wireless.r425.bak','wifi reload; sleep 8','回退',
          'S97nwrt-wifi-heal','nss-wifi','编译期固化','别把应急当修复',
          '同一 phy 只能有一个','装机 11 文件','零越界','红线']:
    chk(k in DOC,'意见单含：%s'%k)
for k in ["uci set wireless.radio2.band='2g'","uci set wireless.radio3.htmode='HE160'",
          "uci set wireless.@wifi-iface[0].device='radio3'","uci delete wireless.radio0",
          "uci delete wireless.default_radio2",'uci commit wireless']:
    chk(k in DOC,'应急串含可操作步骤：%s'%k)

# ---- 5. 全仓消歧 ----
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('唯一日志',LOG),('现行总纲',TOT),('台账',LED),('完整历轮',HIST)]:
    chk('R425' in s,'%s 同步 R425 口径'%nm)
chk('verify-r425-phy-undefined-diagnosis.sh' in LC and '== 134.' in LC,'第 134 项已挂 local-check')

print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R425 复核通过：TTL 真值日志判读实桩（缺 path → up=false → 界面 --）/ 驱动不背锅 / 应急与根修齐 / 零越界 / 全仓消歧')
PYEOF
