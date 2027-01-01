#!/bin/sh
# 第 121 项：R412 精简优化 / 有线无线 / 桥接 / 满速 的分工边界与主题仓轻量度
python3 - <<'PY'
import os,sys,io,re,glob
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
R=os.getcwd()
JS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')
OP=rd('firmware-integration/R412-精简优化与有线无线桥接满速意见.md')
LG=rd('修改日志.md'); RM=rd('README.md'); DOC=rd('docs/三包分模式架构-现行口径.md')
GN=rd('scripts/gen-release-notes.sh'); LED=rd('scripts/patch-ledger.json')

# ---- 1. 主题包体轻量（无配置层 / 无引擎 / 无测速二进制）----
shared=glob.glob('package/ztjm-theme-common/files/**/*',recursive=True)
shared=[f for f in shared if os.path.isfile(f)]
chk(len(shared)==8,'共享静态/取数文件恰好 8 个（实测 %d）'%len(shared))
tot=0
for p in ['ap','wds-master','wds-client']:
    fs=[f for f in glob.glob('package/ztjm-theme-%s/files/**/*'%p,recursive=True) if os.path.isfile(f)]
    chk(len(fs)==3,'%s 模式包恰好 3 个文件（实测 %d）'%(p,len(fs)))
    chk(all('/etc/config' not in f and '/init.d/' not in f and '/uci-defaults/' not in f and '/hotplug.d/' not in f
            for f in fs),'%s 不含配置/服务/热插拔层'%p)
    tot+=sum(os.path.getsize(f) for f in fs)
sb=sum(os.path.getsize(f) for f in shared)
chk(sb+tot/3<250000 and tot/3<50000,'共享 %d B + 每模式均 %d B ≈ 每包 11 文件 %d B <250KB 未压缩'%(sb,tot/3,sb+tot/3))
allf=shared+[f for p in ['ap','wds-master','wds-client'] for f in glob.glob('package/ztjm-theme-%s/files/**/*'%p,recursive=True) if os.path.isfile(f)]
chk(not any('iperf' in f or 'ztjm-role' in f or 'rpcd' in f for f in allf),
    '三模式包 + 共享件不含 iperf3 / 切换引擎 / rpcd 二进制')

# ---- 2. 现行 JS：不变量不破 + R412 文案消歧 ----
chk(JS.count('setInterval(')==1 and 'timerClock = setInterval(beat, 1000);' in JS,
    '唯一 1s 主心跳不破')
chk('function fireFileTransfer()' in JS and 'fireFileTransfer();' in JS and 'x.timeout = 1200;' in JS,
    'R411 探测让首屏（finish 后触发 / 1200ms）不破')
chk('inflight' in JS and 'sigCache' in JS and 'setTimeout(pull, pollMs)' in JS,
    'inflight 闸 / 签名缓存 / 链式 setTimeout 不破')
HIST=rd('docs/更新日志-完整历史.md')
chk('R397：WDS 主/客两端' not in JS
    and "speed: '测速：点即测本端↔对端无线桥接链路（WDS 主/客两端随包自动起" not in JS
    and 'R397 的「随包自动起 iperf3 -s」是合包引擎时代归档口径，已作废' in JS,
    'R397 过期口径只以「归档口径，已作废」声明存在，工具说明与注释现行描述已清除')
chk('R412：R405 起主题包**不装 iperf3' in JS and '需固件仓提供测速能力' in JS,
    '测速能力缺口明确归固件仓、缺能力提示不假装测过')
chk("x.open('POST', '/ubus', true);" in JS and "/cgi-bin/ztjm-role?speed=1" in JS,
    '测速调用逻辑零改动（ubus 优先 + 1.2s CGI 兜底）')

# ---- 3. 意见单判据齐备 ----
for k in ['别裁','可减','有线无线都能用','桥接稳定','无线满速','iperf3','F12','判定分界','边界如实']:
    chk(k in OP,'意见单含判据/分界：%s'%k)
chk('R397 的「WDS 主/客两端随包自动起 iperf3 -s」是合包引擎时代归档口径' in OP,
    '意见单写明测速能力分工缺口的来龙去脉')
chk('6391 行当时 `is not set`' in OP and '不代替两仓现行 `.config` 真值' in OP,
    '意见单如实标注快照时点性，不把归档真值当现行')
chk('R411' in OP and 'R407' in OP,'意见单与 R411 卡顿归因 / R407 接线核验表互相引用不另立口径')

# ---- 4. 快照真值引用不漂移（抽查意见单点名的必留件）----
C=rd('resources-5.4/firmware-config/nwrt/config/.config.vs010')
for k in ['uhttpd','luci-base','rpcd','cgi-io','netifd','iw','iwinfo','libiwinfo','wireless-regdb',
          'kmod-ath11k','ath11k-firmware-ipq5018','ath11k-firmware-qcn6122','ipq-wifi-cucc_vs010',
          'kmod-cfg80211','kmod-mac80211','hostapd-common','wpad-wolfssl','kmod-qca-nss-drv-wifi-meshmgr','luci-app-opkg']:
    chk('CONFIG_PACKAGE_%s=y'%k in C,'快照必留件 =y：%s'%k)
chk('# CONFIG_PACKAGE_iperf3 is not set' in C,'快照 iperf3 时点态与意见单描述一致')

# ---- 5. 全仓消歧与挂载 ----
chk('## R412' in LG or 'R412 补记' in LG,'唯一日志含 R412 补记')
chk('R412' in HIST and 'R412' in DOC and 'R412' in HIST and 'R412' in LED,
    '完整历轮 / 现行总纲 / 台账同步 R412 口径')
lc=rd('scripts/local-check.sh')
chk('verify-r412-slim-perf-boundary.sh' in lc and '== 121.' in lc,'第 121 项已挂 local-check')
# 下载页命名域护栏不破（第 114 项硬约束）
for bad in ['UBOOT','-SYS.bin','.ubi','六段式','18 份','18 直链','<大小标识>','-factory.ubi']:
    chk(bad not in GN,'下载页生成器不含固件镜像命名词 %s'%bad)
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R412 复核通过：主题包 11 文件轻量 / 不变量不破 / 测速分工去歧义 / 意见单判据与快照真值 / 全仓消歧')
PY
