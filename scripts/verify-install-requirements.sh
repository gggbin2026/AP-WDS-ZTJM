#!/bin/sh
# ============================================================
# R367 · 自检第 75 项：公开安装须知（依赖 / 插件 / 测速前置）完整性
#   ① README 与下载页生成器都写清：必须门槛（格式配对/uci/all 架构/签名/
#      feed 停用/空间）、建议具备（uhttpd）、可选插件降级表（rpcd/jsonfilter/
#      iwinfo/ebtables-nft/iperf3）
#   ② 固件仓可照抄配置行 CONFIG_PACKAGE_iperf3=y 等明确给出，且不误导用户
#      "必须装 iperf3 才能装包"（iperf3 归测速专用，不进必须表）
#   ③ 测速四前置齐全：两端编 iperf3、对端临时 iperf3 -s（不写开机自启）、
#      两端 IP 互通、5201 不拦；说明"主题包不用重编"
#   ④ 真跑引擎 speed_once()：缺 iperf3 → 明确原因且不编造 Mbps；
#      假 iperf3 但对端没起服务端 → 明确原因；有真值 → 只做单位换算
#   ⑤ 文档无"装包必须 iperf3"歧义；唯一日志只改增 R367
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,sys,re,tempfile,subprocess,shutil,json
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
RM=rd('README.md'); GN=rd('scripts/gen-release-notes.sh'); LOG=rd('修改日志.md')
ENG=rd('package/ztjm-role/files/usr/sbin/ztjm-role'); MK=rd('package/ztjm-suite/Makefile')

# ---- 1. 两份文档都写清门槛与降级 ----
for tag,doc in [('README',RM),('下载页生成器',GN)]:
    chk('安装前须知' in doc and 'uci' in doc and 'opkg install' in doc and 'apk add' in doc,
        tag+'：安装前须知 + 格式/包管理器配对 + uci')
    chk('print-architecture' in doc and 'UNTRUSTED' in doc and 'packages.adb' in doc
        and 'uhttpd' in doc,
        tag+'：all 架构 / 签名 / feed 停用 / uhttpd 建议具备都写明')
    chk(all(k in doc for k in ['rpcd','jsonfilter','iwinfo','iperf3','ebtables','nft']),
        tag+'：6 项可选插件/能力逐项列名')
    chk(all(k in doc for k in ['CONFIG_PACKAGE_iperf3=y','CONFIG_PACKAGE_rpcd=y',
                               'CONFIG_PACKAGE_jsonfilter=y','CONFIG_PACKAGE_iwinfo=y']),
        tag+'：固件仓可照抄的 4 条 .config 配置行给出')
    chk('iperf3 -s' in doc and '不建议写进开机自启' in doc and '5201' in doc
        and '3 秒单流' in doc and '主题包不用重编' in doc,
        tag+'：测速四前置 + 不常驻 + 无需重编包全写清')
    chk('4addr WDS' in doc and '不替' in doc and 'DTS/BDF' in doc,
        tag+'：驱动/4addr 属固件能力，装得上≠无线能跑，边界不误导')

# iperf3 不得出现在"必须"表里（避免吓退下载者）
must=RM.split('### ① 必须满足')[1].split('### ②')[0]
chk('iperf3' not in must and '测速专用' in RM,
    'README：iperf3 归测速专用/可选，不混进"必须"安装门槛表')
must2=GN.split('| 类别 | 项 |')[1].split('### 🔴')[0]
chk('| **测速专用** | **`iperf3`**' in must2 and '| **必须** | `iperf3`' not in must2,
    '下载页：iperf3 单列"测速专用"行，不伪称装包必须项')
chk('DEPENDS:=+uci' in MK and '+iperf3' not in MK,
    '合包 DEPENDS 仍只 uci（文档与真值一致）')

# ---- 2. 真跑引擎 speed_once() ----
fn=ENG[ENG.index('speed_once() {'):ENG.index('# ---------- 踢除关联用户')]
T=tempfile.mkdtemp(prefix='ztjm-r367-')
stub='''#!/bin/sh
valid_ipv4(){ case "$1" in *[!0-9.]*) return 1;; *) return 0;; esac; }
speed_peer_ip(){ echo 172.10.10.242; }
log(){ :; }
'''+fn+'\nspeed_once "$1"\n'
open(T+'/sp','w').write(stub)
ENV0=dict(os.environ,PATH='/usr/sbin:/usr/bin:/sbin:/bin')
r=subprocess.run(['sh',T+'/sp','172.10.10.242'],capture_output=True,text=True,env=ENV0)
o=r.stdout+r.stderr
chk('固件未安装 iperf3' in o and 'iperf3 -s' in o,
    '实桩 缺 iperf3：明确报"固件未安装 iperf3"+对端 -s 提示')
chk('"ok":false' in o and 'mbps' not in o,
    '实桩 缺 iperf3：返回 ok:false，绝不编造 Mbps')
# 假 iperf3（存在但打不通对端 → 输出空）
os.makedirs(T+'/bin')
open(T+'/bin/iperf3','w').write('#!/bin/sh\nexit 1\n'); os.chmod(T+'/bin/iperf3',0o755)
ENV1=dict(os.environ,PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin')
r=subprocess.run(['sh',T+'/sp','172.10.10.242'],capture_output=True,text=True,env=ENV1)
o=r.stdout+r.stderr
chk('未取到测速结果' in o and 'iperf3 -s' in o and 'mbps' not in o,
    '实桩 有 iperf3 但对端没起 -s：明确报原因，不编造 Mbps')
# 假 iperf3 返回合法 -J 真值 → 只做单位换算
open(T+'/bin/iperf3','w').write('''#!/bin/sh
echo '{"end":{"sum_received":{"bits_per_second": 943450000},"sum_sent":{"bits_per_second": 940000000}}}'
'''); os.chmod(T+'/bin/iperf3',0o755)
# 模拟 OpenWrt 自带 jsonfilter（按 -e 表达式取对应字段）
open(T+'/bin/jsonfilter','w').write('''#!/bin/sh
for a in "$@"; do e="$a"; done
case "$e" in
  *sum_received*) echo 943450000 ;;
  *sum_sent*) echo 940000000 ;;
esac
'''); os.chmod(T+'/bin/jsonfilter',0o755)
r=subprocess.run(['sh',T+'/sp','172.10.10.242'],capture_output=True,text=True,env=ENV1)
o=r.stdout+r.stderr
chk('"ok":true' in o and '943.5' in o and '940.0' in o and '"tool":"iperf3"' in o,
    '实桩 有真值：bits→Mbps 只做单位换算（943.5 / 940.0），不估算')
chk('timeout 8' in fn and '绝不留下后台进程' in ENG,
    '测速单次 8 秒硬护栏、不留后台进程')

chk('## R367' in LOG and 'CONFIG_PACKAGE_iperf3=y' in LOG,
    '唯一日志只改增 R367 安装须知口径')
shutil.rmtree(T,ignore_errors=True)
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R367 复核通过：两份公开文档门槛/降级/固件仓照抄行/测速四前置齐 + speed_once 三形态实桩 全部可复验')
PY
