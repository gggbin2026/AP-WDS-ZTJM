#!/bin/sh
# R384 · 自检第 92 项：5.4.213 备份对齐 / 默认 AP 界面 / 主客 IP 随切 / 清单与主页
set -u
cd "$(dirname "$0")/.." || exit 1
python3 - <<'PY'
import os,re,sys,tempfile,subprocess,shutil,hashlib,json
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
CFG=rd('package/ztjm-role/files/etc/config/ztjm')
ENG=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
CGI=rd('package/ztjm-suite/files/www/cgi-bin/ztjm-entry')
JS=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
RM=rd('README.md'); LG=rd('修改日志.md'); GEN=rd('scripts/gen-release-notes.sh')
LIST='firmware-integration/最新配置与设置清单-R384.md'
DIFF='firmware-integration/备份配置差异对照-R384.md'

# ---- 1. 备份真值对齐 ----
pairs=[('ssid_5g','WDS-Z'),('ssid_ap','AP_WIFI'),('ssid_24','AP_WIFI'),('lan_proto','static'),
       ('key_5g','WDS123456'),('key_ap','12345678'),('ntp','172.10.10.254'),('ntp_client','172.10.10.254')]
bad=[k for k,v in pairs if ("option %s '%s'"%(k,v)) not in CFG]
chk(not bad,'出厂配置按 5.4.213 备份对齐（SSID/密码/NTP/lan_proto）：'+str(bad))
chk('D_SSID_5G=WDS-Z' in ENG and 'D_SSID_AP=AP_WIFI' in ENG
    and 'D_SSID_24=AP_WIFI' in ENG and 'D_LAN_PROTO=static' in ENG,
    '引擎默认常量与出厂配置同真值（uci 缺值时也不回落旧口径）')
chk('ap)     hn="AP-$mid" ;;' in ENG and 'master) hn="WDS-Z" ;;' in ENG and 'client) hn="WDS-K" ;;' in ENG,
    'set_hostname 按备份真值 AP / WDS-Z / WDS-K')
chk(ENG.count('psk2+ccmp')>=4,'三角色无线下发统一 psk2+ccmp（key 与 encryption 配套）')
# ---- 2. 主客切换 IP 随切 ----
chk('gv ip_master "$D_IP_MASTER"' in ENG and 'gv ip_client "$D_IP_CLIENT"' in ENG
    and 'gv ip_ap "$D_IP_AP"' in ENG and 'set_ip "$ip" "master"' in ENG
    and 'set_ip "$ip" "client"' in ENG and 'set_ip "$ip" "ap"' in ENG,
    'apply() 按角色取 ip_master/.241 ip_client/.242 ip_ap/.241 并传入 set_ip')
chk("option ip_master '172.10.10.241'" in CFG and "option ip_client '172.10.10.242'" in CFG
    and "option ip_ap '172.10.10.241'" in CFG and "option mask '255.255.252.0'" in CFG,
    '三角色 IP 与 /22 掩码真值在出厂配置')
# ---- 3. 默认 AP 界面（断登录循环）----
chk('INTENT=0' in CGI and 'SKIP_ROLE=1' in CGI
    and '*)             TGT=/luci-static/ztjm/ap.htm' in CGI
    and 'master|client) TGT=/luci-static/ztjm/wds.htm' in CGI,
    'ztjm-entry：裸根按 role 分流默认 AP 界面，仅显式后台意图走登录')
chk("_scope !== 'admin'" in JS and len(set(hashlib.sha256(open(p,'rb').read()).hexdigest()
    for p in ['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
              'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
              'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']))==1,
    '三份 ztjm.js 逐字节一致且仅 admin 页要登录（模式页只读展示）')
chk('role-unconfirmed' not in ENG.split('\tboot)')[1].split('\trefresh)')[0].split('refresh "$r"')[0]
    or ': > "$STATE/role-unconfirmed"' not in ENG,
    'boot 不再写 role-unconfirmed（首刷默认 AP 即下发无线）')
# 实桩真跑根入口 CGI
T=tempfile.mkdtemp(prefix='ztjm-r384-')
try:
    ST=T+'/state'; os.makedirs(ST); W=T+'/www'; os.makedirs(W+'/luci-static/ztjm')
    for pg in ['ap','wds','admin']: open(W+'/luci-static/ztjm/'+pg+'.htm','w').write('<html>ztjm</html>')
    c=CGI.replace('STATE=/etc/ztjm','STATE='+ST).replace('WWW=/www','WWW='+W)
    cp=T+'/entry'; open(cp,'w').write(c); os.chmod(cp,0o755)
    def go(cookie='',qs='',role='ap'):
        open(ST+'/role','w').write(role+'\n')
        r=subprocess.run(['sh',cp],capture_output=True,text=True,
            env=dict(os.environ,HTTP_COOKIE=cookie,QUERY_STRING=qs))
        m=re.search(r'Location: (\S+)',r.stdout); return (m.group(1) if m else ''),r.stdout
    chk(go('')[0]=='/luci-static/ztjm/ap.htm','实桩 裸根 IP 未登录 → 默认 AP 界面（不登录）')
    chk(go('sysauth_http=stub')[0]=='/luci-static/ztjm/ap.htm','实桩 已登录裸根 → 仍按 role 进 AP 界面')
    chk(go('',role='master')[0]=='/luci-static/ztjm/wds.htm','实桩 WDS 主裸根 → wds.htm（IP .241）')
    chk(go('',role='client')[0]=='/luci-static/ztjm/wds.htm','实桩 WDS 客裸根 → wds.htm（IP .242）')
    chk(go('',qs='admin=1')[0]=='/cgi-bin/luci' and os.path.isfile(ST+'/login-pending'),
        '实桩 显式后台意图 ?admin=1 未登录 → LuCI 登录页 + login-pending')
    chk(go('sysauth_http=stub')[0]=='/luci-static/ztjm/admin.htm'
        and not os.path.isfile(ST+'/login-pending'),
        '实桩 登录回流 → 系统后台（标记消费，不弹回 AP，无循环）')
    chk(go('sysauth_http=stub',qs='admin=1')[0]=='/luci-static/ztjm/admin.htm',
        '实桩 sysauth_http(HttpOnly) + admin=1 → 直达后台')
finally: shutil.rmtree(T,ignore_errors=True)
# ---- 4. 6.18 语义矩阵 / 不变量 ----
M=rd('package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf')
chk('htfam|6.18|*|mac80211|HE160|HE40' in M and 'htmode|5.4|24.10/QSDK11.5|HT160|HT40' in M,
    '适配矩阵：5.4 QSDK HT160/HT40、6.18 mac80211 HE160/HE40（不照抄 QSDK 专属键）')
chk(hashlib.sha256(open('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh','rb').read()).hexdigest()
    =='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
    '6.18 接线主件 sha 不变（固件仓 6 处锚点不动）')
# ---- 5. 交付物 / 文档 ----
chk(os.path.isfile(LIST) and os.path.isfile(DIFF),'最新配置与设置清单 + 备份差异对照两份交付物在')
chk('## 🟢 R384 本轮修复介绍' in RM and '默认就是 AP 界面' in RM and '主客切换' in RM,
    '仓库主页有 R384 修改修复介绍（默认 AP 界面 / 主客切换）')
chk('## R384 ·' in LG and '| R384 | 现行 |' in LG and '## R405 · 唯一日志（现行）' in LG
    and '最后一节（## 135）为现行口径' in LG,'唯一日志 R384 要点 / 变更历史 / 现行节 / 章节号齐')
HIST=rd('docs/更新日志-完整历史.md')
chk('R384' in HIST and 'AP_WIFI' in GEN and 'WDS-Z' in GEN,'发版说明同步 R384 出厂口径')
chk('DEPENDS:=+uci' in rd('package/ztjm-suite/Makefile'),'单包唯一硬依赖 uci（保证能编译/能装）')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R384 复核通过：备份真值对齐 / 默认 AP 界面免登录 / 主客 IP 随切 / 6.18 语义矩阵 / 清单与主页介绍 / 编译安装不变量 全部可复验')
PY
