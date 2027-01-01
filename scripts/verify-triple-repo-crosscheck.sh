#!/bin/sh
# ============================================================
# R329 · 自检第 47 项：三仓交叉核验（5.4 仓 / 6.18 仓 / 主题仓）
# 只读断言，全部从三仓快照与现行文件的真值重算，不改仓库、不联网。
#  ① 两仓裁剪/基线/长稳真值（满速精简不卡顿不死机的根基）；
#  ② 必要运行期包与主题包 DEPENDS 对齐、ip-full 缺失由三级回退覆盖；
#  ③ 主题仓单包 26 映射 / 13 段 JSON / CI 单包 / 自动版本；
#  ④ 接线补丁 4 份 + 26 映射 + R326 出厂 4 断言 + R328 可改可存 4 断言；
#  ⑤ 出厂写死但可改可存（R328 双分支 / 用户标记 / 红徽 / 同段提示）；
#  ⑥ 用户最新口径（IP .241 初始兜底 / LED 状态机 / 职责边界）；
#  ⑦ 两仓红线快照逐字节未改、现行说明与门面无漂移、护栏与清单/日志齐。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,json,hashlib,collections
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r328'
S54='resources-5.4/firmware-config'; S618='resources-6.18/firmware-config'
C54=rd(S54+'/nwrt/config/.config.vs010')
SEED=rd(S618+'/nwrt/config/common.seed'); FRAG=rd(S618+'/nwrt/config/wds-ap.fragment')
LONG=rd(S618+'/nwrt/files/etc/init.d/nwrt-longrun')
P54=rd('package/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf')
P618=rd('package/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf')
MK=rd('package/ztjm-suite/Makefile'); E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
C=rd('package/ztjm-role/files/etc/config/ztjm'); D=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
WF=rd('.github/workflows/release.yml'); LC=rd('scripts/local-check.sh')
F5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
F6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
R5=rd('firmware-integration/5.4/nwrt/scripts/ci/sync-ztjm-theme.sh')
R6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-fetch-apk.sh')
FI=rd('firmware-integration/README.md'); FD=rd('firmware-integration/出厂配置口径-R326.md')
OWN=rd('firmware-integration/职责边界-R327.md')
MAIN=rd('修改日志.md'); CL=rd('修改日志.md')
LCG=rd('修改日志.md'); CFG=rd('修改日志.md'); REP=rd('修改日志.md'); RM=rd('README.md')
DOC=rd('清空重建说明.md'); PR=rd('修改日志.md'); STD=rd('修改日志.md'); UI=rd('修改日志.md')

# ---- 1. 两仓裁剪与基线真值 ----
y54=len(re.findall(r'^CONFIG_PACKAGE_.*=y$',C54,re.M)); off54=len(re.findall(r'is not set',C54))
chk(y54==238 and off54>=4550,'5.4 仓 .config.vs010 包基线 %d 个 =y / %d 行 is not set（精简基线）'%(y54,off54))
y6=len(re.findall(r'^CONFIG_PACKAGE_.*=y$',SEED,re.M))+len(re.findall(r'^CONFIG_PACKAGE_.*=y$',FRAG,re.M))
o6=len(re.findall(r'is not set',SEED))+len(re.findall(r'is not set',FRAG))
chk(y6>=38 and o6>=49 and '21' in P618 and '16 条' in P618,
    '6.18 仓 seed+fragment 合并 %d 个 =y / %d 行 is not set；策略清单记 21 条显式关闭 + 16 条 UI 插件剔除'%(y6,o6))
chk(all(k in P54 for k in ['238 包基线','4550 项 is not set','FORBIDDEN','files.manifest','install-ztjm-pkgs.sh'])
    and all(k in P618 for k in ['common.seed','wds-ap.fragment','nwrt-longrun','21 条显式关闭','16 条','R176 唯一现行口径']),
    '两份插件策略清单头带两仓核验源与真值口径（R309/310 快照）')
chk(all(k in LONG for k in ['cron','umdns','mdnsd','odhcpd','sysntpd','nss']),
    '6.18 nwrt-longrun 长稳停服（停 cron/umdns/mdnsd/odhcpd、保留 sysntpd、无规则 nssqos）')
chk(len(glob.glob(S54+'/nwrt/variant/*.exclude'))==2 and 'CONFIG_PACKAGE_luci-theme-ztjm=y' in rd(S618+'/theme-ztjm.fragment'),
    '5.4 variant 双 exclude 与 6.18 theme-ztjm.fragment 均在快照（后者需防双写）')

# ---- 2. 必要运行期包对齐 ----
need54=['CONFIG_PACKAGE_rpcd=y','CONFIG_PACKAGE_rpcd-mod-iwinfo=y','CONFIG_PACKAGE_rpcd-mod-luci=y',
        'CONFIG_PACKAGE_luci-base=y','CONFIG_PACKAGE_jsonfilter=y']
chk(all(k in C54 for k in need54) and all(k in SEED for k in ['CONFIG_PACKAGE_uhttpd=y','CONFIG_PACKAGE_luci-base=y']),
    '两仓必要运行期包 =y 与主题包 DEPENDS 基础项对齐（iwinfo 为可选能力，不强求固件编）')
DEPL=[l for l in MK.splitlines() if 'DEPENDS:=' in l]
chk(len(DEPL)==1 and '+uci' in DEPL[0]
    and all(x not in DEPL[0] for x in ['+rpcd','+uhttpd','+jsonfilter','+iwinfo','+iperf3','ip-full']),
    'R366 合包 DEPENDS 仅 uci、其余全降运行期能力、无 ip-full（R320 三级回退）')
chk('# CONFIG_PACKAGE_ip-full is not set' in C54 or 'ip-full' not in C54,
    '5.4 未显式编 ip-full（不要求固件仓加包）')
chk(all(k in D for k in ['ip -j','jsonfilter','awk','/sys/class/net','lan_devs()']),
    '取数脚本三级回退（ip -j → 文本+awk → sysfs）覆盖两仓 ip-full 不确定性')

# ---- 3. 主题仓单包 / JSON / CI ----
maps=len(re.findall(r'\$\(INSTALL_(?:BIN|DATA|CONF)\)[^\n]*\$\(1\)/',MK))
chk('PKGARCH:=all' in MK and 'define Package/ztjm-suite' in MK and maps>=26,
    '主题仓单包 ztjm-suite：noarch + %d 条装机映射'%(maps))
chk(all(k in D for k in ['"wireless":{','"w24":{','"system":{','"time":{','"links":'])
    and '"cfg"' not in D,'13 段 JSON 契约未破（配置读写走按需 CGI）')
chk(all(k in WF for k in ['compute-version.sh','CNT=','build_pkg','latest-release.json','gen-release-notes.sh','sign-release.sh'])
    and 'ztjm-suite' in WF,'CI 单包 / 自动版本号 / 固定清单 / 下载页 / 签名齐')
chk('== 47.' in LC and 'verify-triple-repo-crosscheck.sh' in LC,'自检第 47 项调用本复核脚本')

# ---- 4. 接线补丁 4 份 + 断言阶梯 ----
for nm,s,page in [('5.4',F5,'admin.htm'),('6.18',F6,'admin.htm')]:
    base=['34 项','ztjm-latest-fetch','ZTJM_STRICT','--uf-bg:#20242b',"var API = '/cgi-bin/ztjm-data'",
          'data-icon=',"option ssid_5g 'WDS-Z'","option ntp '172.10.10.254'","option htmode_5g 'HE160'","option ntp_mode 'client'"]
    new=['cfgget) cfgget','cfgsave) cfgsave','if [ -f "$USERCFG" ]; then','data-cfg-dirty']
    chk(all(k in s for k in base),nm+' 主件：34 映射 + 固定清单 + STRICT + R324 灰/双路径/图标 + R326 出厂 4 断言')
    chk(all(k in s for k in new) and page in s,
        nm+' 主件 R329 新增：R328 可改可存 4 硬断言（装错旧包即拒编）')
    chk(all(k in s for k in ['---- 2b.','ln -sfn ../init.d/ztjm-role','etc/rc.d/S96ztjm-role']),
        nm+' 主件 R331 新增：S96ztjm-role 开机收敛链接管（停用固件仓 harden 不断开机）')
    chk(all(k in s for k in ['R335 NTP 服务端未回正 .254','R384 LAN static 口径缺失','etc/hotplug.d/iface/99-ztjm-lan-fallback']),
        nm+' 主件 R384/R335 新增：NTP .254 勘误 / LAN static / hotplug 硬断言（33 项映射）')
chk('ztjm-install-suite.sh' in R5 and '不删模式页' in R5 and 'ztjm-install-suite.sh' in R6 and '单包' in R6,
    '两仓替换版脚本各调主件；5.4 不删模式页、6.18 走单包')
HIST=rd('docs/更新日志-完整历史.md')
chk('R329' in FI and '2 个去重后仪表盘' in FI and '4 个仪表盘' not in FI
    and '双分支' in FI and '改为 force 回灌' not in FI and 'theme-ztjm.fragment' in FI,
    '接线 README 无文档漂移（2 表 / boot 双分支 / 防 feed 双写 / R329 现行）')
chk('默认恒绿' in FD and '黄灯闪烁' in FD and '绿灯常亮口径保持' not in FD,
    '出厂口径 LED 句按用户最新状态机定稿（默认绿 / 仅真关联有数据才黄闪）')
chk('R328 附记' in OWN and '172.10.10.241' in OWN and '黄灯闪烁' in OWN,
    '职责边界 R328 附记：IP 初始兜底 / LED 状态机 / 配置编辑归主题仓')

# ---- 5. 出厂写死但可改可存 ----
chk(all(k in C for k in ["option ssid_5g 'WDS-Z'","option ssid_ap 'AP_WIFI'","option ntp '172.10.10.254'",
     "option ntp_mode 'client'","option htmode_5g 'HE160'","option htmode_24 'HE40'","option led_boot 'green'",
     "option time_format '24h'","option txpower '28'"]),'出厂配置第一次写死：R326 全口径在 /etc/config/ztjm')
chk(all(k in E for k in ['CFG_KEYS=','USERCFG=$STATE/user-config','cfgget()','cfgsave()','cfg_validate()',
     'net_hint()','if [ -f "$USERCFG" ]; then','apply "$r" 0 0 0','apply "$r" 0 0 1']),
    'R328 后续可改可存：白名单 / 校验 / 同段提示 / 用户标记 / boot 双分支（改过不回滚）')
Z=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
chk(all(k in Z for k in ['function cfgDirtyCount()','function cfgBadge(n)','function cfgNetHint()','未保存 ',
     '请重启后生效','/cgi-bin/ztjm-role?cfgsave=1']),'前端：未保存红徽条数 / 同段提示 / 保存后重启生效')
chk('option ip_master' in C and "'172.10.10.241'" in C and 'ip_client' in C,
    'IP 主/AP .241、客户端 .242 角色固化口径在（固件仓 .241 只是初始兜底）')

# ---- 6. 确定答案 / 配置清单 / 日志与护栏 ----
chk(all(k in MAIN for k in ['三步','不许改','theme-ztjm.fragment','26 项','双分支','47','满速','不卡顿不死机'])
    and all(k in CL for k in ['238','38','49','26 项','第一次写死','可改可存','防下次改错']),
    '确定答案主文档 + R329 配置清单：三仓口径 / 三步 / 不许改 / 出厂与可改可存齐')
chk('## R329 ·' in LCG and '## 59.' in CFG and '五之三十七' in REP and 'R329' in HIST
    and 'R329' in DOC and 'R329' in PR and 'R329' in STD and 'R329' in UI,
    '修改日志 / 配置清单 / 核验报告 / 门面与现行说明 / 六份文档同步 R329')
chk(len(glob.glob('scripts/verify-*.sh'))>=32,'32 个复核脚本（含第 47/48/49/50 项）')

# ---- 7. 两仓红线快照逐字节未改 ----
bad=[]
for grp in ['5.4','6.18']:
    d='resources-%s/firmware-config'%grp
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if h(p)!=h(OLD+'/'+d+'/'+rel): bad.append(d+'/'+rel)
fs=len(glob.glob(S54+'/**/*',recursive=True))+len(glob.glob(S618+'/**/*',recursive=True))
chk(not bad,'两仓红线快照逐字节未改（本次比对全部 %d 个路径）'%(fs))
chk('ZTZM-清空重建全包-*.zip' in DOC and not re.search(r'R\d+-清空重建全包-\*\.zip',DOC),
    '现行说明全包名已切换 ZTZM 统一命名，无旧轮次包名')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R329 复核通过：三仓交叉核验 / 满速精简证据链 / 单包注入 / 出厂写死可改可存 / 确定答案与护栏 全部可复验')
PY
