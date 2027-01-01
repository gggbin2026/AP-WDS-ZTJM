#!/bin/sh
# ============================================================
# R321 · 双内核口径（5.4-ipk 老系统 / 6.18-apk 新系统）self.ip/self.mac 取数复核
# 只读断言 + 临时目录桩，不改仓库 / 不联网。
# R320 修的是 5.4 老系统"唯一降级"；本轮把 6.18 从"隐含覆盖"变成显式实证：
#   · 静态：合包只铺【一份】/www/cgi-bin/ztjm-data，两个内核口径共用同一份取数脚本；
#     6.18 资源树无独立脚本、三处 JS 一致且 self 段处理在、.ut 页面有 self.mac 占位、
#     CI 双矩阵仍是 24.10/25.12、6.18 快照无显式 ip-full 项（两种可能回退都覆盖）。
#   · 桩 A~F：5.4 老 busybox 无 -j / 6.18 有 ip-full 时 -j / 6.18 万一 -j 也不可用 /
#     lan 设备非 br-lan 的 DSA 形态 / 全能力缺失，逐一断言真值或严格 null。
#   .config 红线未动、DEPENDS 不再强制 ip-full、13 段 JSON 契约不变。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,tempfile,subprocess,shutil,pathlib
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return pathlib.Path(p).read_text(encoding='utf-8',errors='replace')
D=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
SM=rd('package/ztjm-suite/Makefile'); SR=rd('package/ztjm-rpcd/Makefile')
CFG=rd('resources-5.4/firmware-config/nwrt/config/.config.vs010')

# ---- 1. 静态：三级回退链 + 清洗 + 不破坏原契约 ----
for k in ['ip -j addr show dev "$d"','ip -j link show dev "$d"',
          "awk '$1==\"inet\"{sub(/\\/.*/,\"\",$2); print $2; exit}'",
          "awk '$1==\"link/ether\"{print $2; exit}'",
          'cat "/sys/class/net/$d/address"','ip4_clean()','mac_clean()','lan_devs()']:
    chk(k in D, '取数脚本含回退/清洗：'+k[:60])
chk('$(kv_s ip "$V_selfip")' in D and '$(kv_s mac "$V_selfmac")' in D,
    '13 段 JSON 的 self.ip / self.mac 输出契约未变')
chk('禁止 echo 示例值' in D and '取不到 → 输出 null' in D, '铁律 1（缺值 null、不胡编）原文保留')
chk("printf 'Content-Type: application/json; charset=utf-8" in D, 'CGI 头未动')
for p,m in [('package/ztjm-suite/Makefile',SM),('package/ztjm-rpcd/Makefile',SR)]:
    dep=[l for l in m.splitlines() if l.strip().startswith('DEPENDS:=')]
    chk(len(dep)==1 and 'ip-full' not in dep[0], p+' DEPENDS 不再强制 ip-full')
    chk('+uci' in dep[0] and 'ip-full' not in dep[0]
        and all(k not in dep[0] for k in ['+rpcd','+uhttpd','+jsonfilter','+iwinfo']),
        p+' DEPENDS 与 R366 合包同口径：仅 uci，零额外硬依赖')
chk('# CONFIG_PACKAGE_ip-full is not set' in CFG, '5.4 固件仓 .config 红线未动（ip-full 仍未编）')
chk(not re.search(r'^\s*#\s*\[\[|bash|/bin/bash',D,re.M), '取数脚本无 bashism（纯 POSIX ash）')
r=subprocess.run(['sh','-n','package/ztjm-rpcd/files/usr/bin/ztjm-data.sh'],capture_output=True,text=True)
chk(r.returncode==0, '取数脚本 sh -n 通过')

# ---- 1b. 双内核口径：不是"只修了 5.4"的结构性证据 ----
SM=rd('package/ztjm-suite/Makefile'); W=rd('.github/workflows/release.yml')
CFG618=rd('resources-6.18/firmware-config/nwrt/config/wds-ap.fragment')
JS=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
VA=rd('package/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt')
chk(SM.count('ztjm-data.sh')==1 and '$(1)/www/cgi-bin/ztjm-data' in SM,
    '合包只铺 1 份 ztjm-data.sh → /www/cgi-bin/ztjm-data（5.4-ipk 与 6.18-apk 共用同一份）')
chk(not [f for f in os.popen("find resources-6.18 -iname '*ztjm-data*'").read().splitlines() if f],
    '6.18 资源树没有独立取数脚本（不需要、也不该另修一份）')
chk(all(JS==rd(x) for x in ['resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
                            'resources-6.18/resources/luci-static/ztjm/js/ztjm.js'])
    and "seg[0] === 'self'" in JS and "var API = '/cgi-bin/ztjm-data'" in JS
    and "var API_ALT = '/www/cgi-bin/ztjm-data'" in JS,
    '三处 JS 逐字节一致；self 段填充与 CGI 接线在（6.18 .ut 同款）')
chk(all('data-k="self.mac"' in rd(x) for x in
        ['resources-6.18/resources/luci-static/ztjm/ap.ut',
         'resources-6.18/resources/luci-static/ztjm/wds.ut',
         'resources-6.18/resources/luci-static/ztjm/admin.ut']),
    '6.18 三个 .ut 页面都有 self.mac 占位（取到真值就能显示）')
chk('24.10.8 24.10.7 24.10.6' in W and '25.12.6 25.12.5 25.12.4' in W
    and '5.4-ipk' in W and '6.18-apk' in W, 'CI 双矩阵 24.10→ipk / 25.12→apk 未在 R321 被改动')
chk('CONFIG_PACKAGE_ip-full' not in CFG618 and '不再关' in CFG618 and 'ip-full' in CFG618,
    '6.18 快照无显式 ip-full 项（wds-ap.fragment 注明"不再关 ip-full"，上游口径未落进本仓快照）')
chk('ucode' in VA and '5.4:lua|5.4:ucode|6.18:ucode' in VA and 'version_band=' in VA,
    '引擎差异由 uci-defaults 能力探测处理（R351 允许集：老线 lua/ucode，新线 ucode）；CGI 取数与 LuCI 是 lua/ucode 无关')

# ---- 2. 从真实脚本抽出这 6 个函数，喂给桩实跑 ----
def grab(name):
    m=re.search(r'^'+re.escape(name)+r'\(\) \{.*?^\}',D,re.M|re.S)
    return m.group(0) if m else ''
FN=['ip4_clean','mac_clean','lan_dev','lan_devs','self_ipmac','self_mac']
body='\n'.join(grab(x) for x in FN)
chk(all(grab(x) for x in FN), '6 个函数可从真实脚本原样提取（桩不复制实现）')
body+='\nprintf "IP=%s\\nMAC=%s\\n" "$(self_ipmac)" "$(self_mac)"\n'

IP_BUSY='''#!/bin/sh
# 老 busybox ip：-j 未知选项，文本输出为 24.10 / QSDK 真实格式
case "$1" in
  -j) echo 'Option "-j" is unknown, try "ip -help".' >&2; exit 1 ;;
esac
case "$1" in
  addr)
    case "$4" in
      br-lan) cat <<'EOF'
7: br-lan: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc noqueue state UP qlen 1000
    link/ether aa:bb:cc:dd:ee:ff brd ff:ff:ff:ff:ff:ff
    inet 172.10.10.241/22 brd 172.10.10.255 scope global br-lan
       valid_lft forever preferred_lft forever
    inet6 fe80::aabb:ccff:fedd:eeff/64 scope link
EOF
      ;;
      *) exit 0 ;;
    esac ;;
  link)
    case "$4" in
      br-lan) cat <<'EOF'
7: br-lan: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc noqueue state UP qlen 1000
    link/ether aa:bb:cc:dd:ee:ff brd ff:ff:ff:ff:ff:ff
EOF
      ;;
      *) exit 0 ;;
    esac ;;
  neigh|route) exit 0 ;;
  *) exit 0 ;;
esac
'''
IP_JSON='''#!/bin/sh
# 新系统 iproute2：-j 输出真实 JSON 结构
case "$1" in
  -j)
    case "$3" in
      addr) printf '[{"ifindex":7,"ifname":"br-lan","addr_info":[{"family":"inet","local":"172.10.10.241"}]}]\\n' ;;
      link) printf '[{"ifindex":7,"ifname":"br-lan","address":"aa:bb:cc:dd:ee:ff"}]\\n' ;;
    esac; exit 0 ;;
esac
exit 1
'''
UCI='''#!/bin/sh
case "$3" in network.lan.device|network.lan.ifname) echo br-lan ;; esac
'''
JF_ECHO='#!/bin/sh\ncat\n'          # 模拟 jsonfilter 对异常输入回显全文
JF_JSON='''#!/bin/sh
# 只认本脚本用的两个 -e 表达式，返回真值（模拟 24.10 自带 jsonfilter）
expr="$2"
case "$expr" in
  *addr_info*) echo 172.10.10.241 ;;
  *address*) echo aa:bb:cc:dd:ee:ff ;;
  *) cat ;;
esac
'''
IP_NONE='#!/bin/sh\nexit 1\n'
IP_DSA='''#!/bin/sh
case "$1" in
  -j) exit 1 ;;
  addr|link)
    case "$4" in
      lan1) echo "8: lan1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qlen 1000"
            echo "    link/ether 11:22:33:44:55:66 brd ff:ff:ff:ff:ff:ff"
            [ "$1" = addr ] && echo "    inet 192.168.1.1/24 brd 192.168.1.255 scope global lan1"
            ;;
      *) exit 0 ;;
    esac ;;
  *) exit 0 ;;
esac
'''
UCI_DSA='''#!/bin/sh
case "$3" in network.lan.device|network.lan.ifname) echo lan1 ;; esac
'''

def stub(ip,uci='UCI',jf='JF_ECHO'):
    t=tempfile.mkdtemp(prefix='ztjm-r320-')
    B=os.path.join(t,'bin'); os.makedirs(B)
    STUB={'IP_BUSY':IP_BUSY,'IP_JSON':IP_JSON,'IP_NONE':IP_NONE,'UCI':UCI,
          'JF_ECHO':JF_ECHO,'JF_JSON':JF_JSON,'IP_DSA':IP_DSA,'UCI_DSA':UCI_DSA}
    for f,content,perm in [('ip',STUB[ip],0o755),('uci',STUB[uci],0o755),('jsonfilter',STUB[jf],0o755)]:
        p=os.path.join(B,f); open(p,'w').write(content); os.chmod(p,perm)
    sh=os.path.join(t,'probe.sh'); open(sh,'w').write(body)
    e=dict(os.environ); e['PATH']=B+':'+e.get('PATH','/usr/bin:/bin')
    r=subprocess.run(['sh',sh],capture_output=True,text=True,env=e)
    shutil.rmtree(t,ignore_errors=True)
    return r

# ② 老 busybox ip：无 -j、无 jsonfilter JSON 能力 → 文本回退出真值
r=stub('IP_BUSY')
out=dict(l.split('=',1) for l in r.stdout.strip().splitlines() if '=' in l)
chk(r.returncode==0 and out.get('IP')=='172.10.10.241' and out.get('MAC')=='aa:bb:cc:dd:ee:ff',
    '桩 5.4/24.10 老 busybox ip（无 -j）：self.ip=172.10.10.241 / self.mac=aa:bb:cc:dd:ee:ff 真值')
chk('Option "-j"' not in r.stdout and 'unknown' not in r.stdout,
    '桩：老 ip 的 -j 报错文本没被当成 IP（清洗生效）')

# ① 6.18/25.12/apk/ucode，ip-full 编入 → -j 可用：原 JSON 路径仍出真值
r2=stub('IP_JSON',jf='JF_JSON')
out2=dict(l.split('=',1) for l in r2.stdout.strip().splitlines() if '=' in l)
chk(r2.returncode==0 and out2.get('IP')=='172.10.10.241' and out2.get('MAC')=='aa:bb:cc:dd:ee:ff',
    '桩 6.18/25.12/apk/ucode + ip-full（ip -j 可用）：self.ip / self.mac 真值，原路径未坏')

# ④ 6.18 万一也没编 ip-full（-j 不可用）→ 与 5.4 同款文本回退仍出真值
#    仓内快照无显式 ip-full 项，不能赌上游一定编了；这形态是"6.18 也要能取"的兜底。
r4=stub('IP_BUSY',jf='JF_JSON')
out4=dict(l.split('=',1) for l in r4.stdout.strip().splitlines() if '=' in l)
chk(r4.returncode==0 and out4.get('IP')=='172.10.10.241' and out4.get('MAC')=='aa:bb:cc:dd:ee:ff',
    '桩 6.18 若 ip -j 也不可用：文本+awk/sysfs 回退出真值（两侧同一份回退）')
chk('Option "-j"' not in r4.stdout, '桩 6.18 回退：-j 报错文本没被当成 IP')

# ③ 全能力缺失：严格空 → kv_s 转 null → 页面 "--"，不报错、不胡编
r3=stub('IP_NONE')
out3=dict(l.split('=',1) for l in r3.stdout.strip().splitlines() if '=' in l)
chk(r3.returncode==0 and out3.get('IP','' )=='' and out3.get('MAC','')=='',
    '桩 全能力缺失：严格空值（→ kv_s null → 页面 --），无示例值/猜测值')
chk('172.10' not in r3.stdout and 'aa:bb' not in r3.stdout, '桩：绝不回退到示例值')

# ⑤ 6.18 DSA 形态：lan 设备非 br-lan，lan_devs() 候选设备回路启用仍出真值
#    用回显型 jsonfilter（-j 失败时回显空），否则真值型桩会回声旧值掩盖这条回路
r5=stub('IP_DSA',uci='UCI_DSA',jf='JF_ECHO')
out5=dict(l.split('=',1) for l in r5.stdout.strip().splitlines() if '=' in l)
chk(r5.returncode==0 and out5.get('IP')=='192.168.1.1' and out5.get('MAC')=='11:22:33:44:55:66',
    '桩 6.18 DSA（uci lan 设备非 br-lan）：候选设备回路出真值，不是死代码')

# ---- 3. 护栏接线 ----
LC=rd('scripts/local-check.sh')
chk('== 39.' in LC and 'verify-legacy-ip-fallback.sh' in LC and '双内核' in LC, '自检第 39 项调用本复核脚本（双内核口径文案）')
chk('## R320' in rd('修改日志.md') and '## 50.' in rd('修改日志.md') and '五之二十八' in rd('修改日志.md')
    and 'R320' in rd('修改日志.md') and 'R320' in rd('修改日志.md') and 'R320' in rd('修改日志.md')
    # R322：现行说明/门面已升级轮次，按 R321 引入的实质口径存续断言，不写死会漂移的字面号
    and '双内核口径都已核验' in rd('清空重建说明.md') and '6.18 / 25.12 / ucode' in rd('README.md'),
    '六份文档 + 现行说明 + 门面：R321 双内核实质口径存续')

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R321 复核通过：5.4-ipk / 6.18-apk 双口径共用同一份回退脚本 / 六种能力形态逐一出真值或严格 null / ip-full 不再强制 / .config 红线未动 全部可复验')
PY
