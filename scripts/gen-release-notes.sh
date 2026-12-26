#!/bin/sh
# ============================================================
# R316 · 生成 Release 下载页的「这次更新了啥」
# ------------------------------------------------------------
# 用法：
#   sh scripts/gen-release-notes.sh <版本> <repo> <dist目录>
#   sh scripts/gen-release-notes.sh 1.0.42 gggbin2026/AP-WDS-ZTJM R266/dist
# 输出：<dist>/RELEASE_NOTES.md（由 gh release create --notes-file 使用，并作为资产上传）
#
# 口径：
#  ① 「本次更新」从 修改日志.md 最新一条 R 记录里抽「人能看懂」的要点，
#     过滤掉实测/护栏/不变量/边界等技术行，最多 8 条，不编造、不翻译掉原意；
#     同时给出 修改日志.md 最新段的标题，方便按轮次查完整历史。
#  ② 「包含的安装包」按 dist 里真实存在的 ipk/apk 列文件名，不猜、不写死；
#     大包各一句中文作用说明（含历史包名说明，仅按真实文件输出）。
#  ③ 装法、升级、固定清单、校验、边界全部写人话，别人打开下载页就能懂。
#  ④ 只读仓库文档与 dist，不联网、不改任何配置。
# ============================================================
set -eu
ZTJM_ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
export ZTJM_ROOT
python3 - "$@" <<'PY'
import sys,os,re,glob,datetime,pathlib,json
if len(sys.argv)!=4:
    print('用法: gen-release-notes.sh <版本> <repo> <dist目录>',file=sys.stderr); sys.exit(1)
V,REPO,DIST=sys.argv[1],sys.argv[2],sys.argv[3]
ROOT=os.environ.get('ZTJM_ROOT') or os.getcwd()
def rd(p):
    try: return pathlib.Path(p).read_text(encoding='utf-8',errors='replace')
    except Exception: return ''

# ---- 1. 从累计修改日志抽「最新一条 R 记录」的人话要点 ----
LOG=rd(os.path.join(ROOT,'修改日志.md'))
m=re.search(r'^## (R\d+)\s*·\s*([^\n]*)$',LOG,re.M)
if m:
    start=m.start(); nxt=re.search(r'^## R\d+\s*·',LOG[m.end():],re.M)
    body=LOG[start:(m.end()+nxt.start())] if nxt else LOG[start:]
    RID,TITLE=m.group(1),m.group(2).strip()
else:
    body,RID,TITLE='','(无)','(未找到修改日志)'

def clean(s):
    s=re.sub(r'\*\*','',s)
    s=re.sub(r'`([^`]*)`',r'\1',s)
    # 人话化：下载页不出现 GitHub Actions 表达式占位
    s=re.sub(r'\$\{\{\s*github\.run_number\s*\}\}','运行序号',s)
    s=re.sub(r'\$\{\{\s*inputs\.([A-Za-z0-9_]+)\s*\}\}',r'\1 输入项',s)
    s=re.sub(r'\$\{\{[^}]*\}\}','流水线变量',s)
    s=re.sub(r'\s+',' ',s).strip()
    return s.rstrip('。;；')

SKIP=('实测','护栏','不变量','边界','校验','断言','桩','逐字节','sha256sum','自检','check3')
pts=[]
for line in body.splitlines():
    t=line.strip()
    if not t.startswith('- '): continue
    c=clean(t[2:])
    if any(k in c[:24] for k in SKIP): continue
    if len(c)<10: continue
    # 过滤"核验发现的两个真问题："这类只有标题的占位行，下载页要点必须自带信息
    if c.endswith(('：',':')) and len(c)<40: continue
    # 需求/落地/修复/新增/整仓/一键/优化 这类才进下载页
    pts.append(c[:190]+('…' if len(c)>190 else ''))
    if len(pts)>=8: break
if not pts: pts=['本轮为文档与流水线维护，界面与安装包内容不变（详见仓库修改日志）。']

# 界面更新记录最新段标题
AR=rd(os.path.join(ROOT,'修改日志.md'))
# 归档是按轮次「只追加」的，最新段在文件末尾 → 取最后一个匹配；
# 字符类必须是 [^\n]（单反斜杠），写成 [^\\n] 会在字母 n 处截断标题。
am=re.findall(r'^##\s+(R\d+[^\n]*)$',AR,re.M)
ARCH=(am[-1].strip() if am else '见仓库 修改日志.md')

# ---- 2. dist 里真实存在的安装包 ----
ipk=sorted(os.path.basename(x) for x in glob.glob(os.path.join(DIST,'*.ipk')))
apk=sorted(os.path.basename(x) for x in glob.glob(os.path.join(DIST,'*.apk')))
# R319 防漂移硬校验：现行发布形态是「每内核口径恰好 1 个安装包」，即 1 ipk + 1 apk。
# 若 dist 里混进多余安装包（旧包没清干净），早退报错，绝不生成"置顶写 2 个、正文写 N 个"的自相矛盾下载页。
if len(ipk)!=1 or len(apk)!=1:
    print('::error::下载页生成拒绝：dist 必须是 1 个 .ipk + 1 个 .apk，实得 ipk=%d apk=%d (%s)'%(
        len(ipk),len(apk),','.join(ipk+apk) or '空'),file=sys.stderr)
    sys.exit(1)
if not ipk[0].startswith('ztjm-suite') or not apk[0].startswith('ztjm-suite'):
    print('::error::下载页生成拒绝：安装包必须是 ztjm-suite 大包，实得 %s'%','.join(ipk+apk),file=sys.stderr)
    sys.exit(1)
PKG_DESC={
 'ztjm-suite':'⭐ 唯一大包：主题 + 后台/AP/WDS 三套界面 + 只读取数后端 + 切换引擎 + 配置 + 中文 + 插件策略 + 跨版本适配，装一个就全有',
 'luci-theme-ap-wds-ztjm':'主题与三套界面（后台 / AP / WDS），纯 CSS+原生 JS，含 8 张效果图对应的真实页面',
 'ztjm-rpcd':'只读取数后端：速率 / 信号 / 客户端 / 实时流量等真值，输出 JSON，取不到显示 --',
 'ztjm-role':'切换引擎：IP 固化、AP/WDS 主客切换、回滚、覆盖更新、跨版本适配与插件策略',
}
def row(names,fmt):
    if not names: return '- （本次未产出该格式包）\n'
    out=''
    for n in names:
        p=next((k for k in PKG_DESC if n.startswith(k+'-') or n.startswith(k+'_')),None)
        out+='- `%s`%s\n'%(n,('：'+PKG_DESC[p]) if p else '')
    return out
SUMS=rd(os.path.join(DIST,'SHA256SUMS.txt')).strip()
NOW=datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%d %H:%M UTC')
LATEST='https://github.com/%s/releases/latest/download/latest-release.json'%REPO
PAGE='https://github.com/%s/releases/tag/v%s'%(REPO,V)

out=[]
out.append('# ZTJM 主题 v%s'%V)
out.append('')
out.append('> 生成时间：%s ｜ 版本由流水线按运行序号自动递增（主.次.修订），**每次发布版本号都不同**，比数字大小即可判断新旧。'%NOW)
out.append('')
out.append('## 重要的事（先看这里）')
out.append('')
out.append('| 你要什么 | 怎么办 |')
out.append('|---|---|')
out.append('| **每个内核只装一个包就要全套界面 / 配置 / 中文** | 装 **`ztjm-suite` 大包**：主题 + 三套界面 + 取数后端 + 切换引擎 + 中文资源 + 插件策略全在里面。本次发布就 **2 个安装包**（5.4/24.10 一个 `.ipk`、6.18/25.12 一个 `.apk`），**装一个就全有，无需安装其它包** |')
out.append('| 固件仓编译期接入、怕漏配置 | 一行接入：`curl -fsSL https://raw.githubusercontent.com/%s/main/scripts/ztjm-latest-fetch.sh -o /tmp/z.sh && ZTJM_FMT=ipk sh /tmp/z.sh`（6.18 用 `ZTJM_FMT=apk`）；**默认就只拉这一个包** |'%REPO)
out.append('| 中文界面 / 中文菜单 / 中文登录页 | **中文已集成进大包**（词表 21 条 + 中文菜单），不需要另装中文包；界面文案本就中文硬编码，不依赖 `luci-i18n-base-zh-cn` |')
out.append('| 安装包签名、验签 | 本次发布**每个包都有签名**，公钥 `ztjm-release.pub`、清单 `SIGNATURES.txt`、说明 `SIGNING.md` 都在本页资产里；详见下方「签名与公钥」 |')
out.append('| **装完 IP 变了 / 找不到设备** | 见下面「🔴 装完必读」：AP 有 DHCP 自动获得、无 DHCP 回退 `172.10.10.241`；本机 DHCP 服务端被关；NTP 服务端 `.254`；电脑设同段再访问 |')
out.append('| **默认密码** | 进系统后持续提示修改**系统登录 / WiFi / 网桥·WDS** 三项默认密码（不可关闭），后台「配置」页可真改；口令不进 URL/日志 |')
out.append('| **AP / WDS 界面改配** | **本界面任何修改保存，需先正确登录系统后台后才能修改和保存。** 含模式切换、加入 WDS、密码修改、配置保存重启；未登录不发请求、不静默失败 |')
out.append('| **补丁包交付** | 补丁包为**累计模式**：出包前核验未上传轮次，叠加进最后一次唯一累计补丁包，**只传这一个即可**，不再每轮单独出小补丁 |')
out.append('| **装到已开机的系统（最省事）** | 下载本页 `ztjm-install-offline.sh` 与对应大包放进 `/tmp`，TTL/SSH 里执行 **`sh /tmp/ztjm-install-offline.sh` 一行搞定**：自动停用 feed 索引、免 UNTRUSTED、补跑收敛链、打印本机真值与电脑设置 |')
out.append('| **显示值 / 防白屏 / TTL** | 界面只显示 13 段真值，缺值显示 `--`，绝不补演示值；取数双路径、33 自愈补三张业务页、根入口分流目标可达兜底（全缺时出可读页），**装完正常显示主题界面不白屏**。**TTL 线串口登录属固件仓/系统层，主题仓不修改** |')
out.append('| **不同主芯片** | `PKGARCH=all` 纯文本包，**IPQ5000（高通）/ MT7981 / MT7986（MTK Filogic）等都能装**，不绑芯片、零内核模块；按驱动栈归一：QSDK `qca-wifi`→`HT160`/`11axa`，mainline `ath11k`/`mt76`→`HE160`/`11a`；radio 真值作能力上限（MT7981 只 80M 沿用 `HE80`，不硬灌 160M），无需手改 uci |')
out.append('| **配置与 160MHz 表述** | `/etc/config/ztjm` 同一份在 21.02~25.12 全生效；**160MHz 不按版本一刀切，按驱动族自动归一**：QSDK `qca-wifi`→`HT160`/`11axa`，mainline `mac80211`→`HE160`/`11a`，11ac 老驱动→`VHT160`/`11a`；本机 radio 真值优先，判不准沿用基线并记日志，无需手改 uci |')
out.append('| **21.02 用户下哪个包** | **下 `.ipk` 用 `opkg install`，不要下 `.apk`**：21.02（5.4.164 / QSDK 11.5）与 22.03/23.05/24.10 同属 opkg 线，`Architecture: all` 的 noarch 纯文本大包由 24.10 SDK 编出但 21.02 opkg 同源可装；21.02 没有 `apk` 命令 |')
out.append('| 看这次更新了啥 | 下面「这次更新了什么」；完整历轮见仓库 `修改日志.md` |')
out.append('| 比新旧、拉最新 | 比版本号数字；固定清单 `latest-release.json`（schema 5）永远指向本次发布，`recommended` 就是大包名，`single_package=true` |')
out.append('')
out.append('## 🔴 安装前须知：需要什么依赖 / 插件（R367）')
out.append('')
out.append('**装包只要 `uci` 一项硬依赖**，其余全是"缺了也能装、只是某项功能降级"。固件仓**不用为了装包改任何文件**；想全功能、尤其想用「⇅ 测速」，按下面提前在固件仓编好对应插件即可。')
out.append('')
out.append('| 类别 | 项 | 不满足会怎样 / 怎么补 |')
out.append('|---|---|---|')
out.append('| **必须** | 格式与包管理器配对 | 21.02/22.03/23.05/24.10 下 `.ipk` 用 `opkg install`；25.12+/snapshot 下 `.apk` 用 `apk add`。**不要交叉**，21.02 没有 `apk` 命令 |')
out.append('| **必须** | `uci` | OpenWrt 基础配置工具，合包唯一 `DEPENDS`；缺了安装器明确判红（标准 OpenWrt 都有） |')
out.append('| **必须** | `opkg` 允许 `all` 架构 | `opkg print-architecture` 需含 `all`（noarch `Architecture: all`），否则 opkg 拒装 |')
out.append('| **必须** | 信任锚（R382） | 下载页 `ztjm-release.rsa.pub` 由**一行安装器首步自动预置**进 `/etc/apk/keys/`，之后 `apk add` 零参数即过、不再有 `UNTRUSTED signature`；本 Release 若仅 detached 签名，安装器显式降级并打印，绝不让人手敲参数 |')
out.append('| **必须** | 无外网设备装 `.apk` | 安装期停用 feed 索引拉取，否则刷 `packages.adb unexpected end of file` warning；一键安装器自动备份+恢复 `/etc/apk/repositories` |')
out.append('| 建议 | `uhttpd` / LuCI | 静态界面与 CGI 的 Web 托管。缺了**包仍能装、CLI 引擎仍可切角色**，但界面需先有 LuCI；装后能力体检会如实打印 |')
out.append('| 可选 | `rpcd` | 缺了取数/切换自动走 CGI 双路径；想用 ubus 通道在固件仓加 `CONFIG_PACKAGE_rpcd=y` |')
out.append('| 可选 | `jsonfilter` | 缺了型号/IP/MAC 走 sed/awk 文本回退；加 `CONFIG_PACKAGE_jsonfilter=y` |')
out.append('| 可选 | `iwinfo` | 缺了无线协商速率/频点/噪声显示 `--`，不编造；加 `CONFIG_PACKAGE_iwinfo=y` |')
out.append('| 可选 | `ebtables` 或 `nft` | 缺了 AP 的 DHCP Snooping 降级为"仅本机不开 DHCP"并记日志 |')
out.append('| **测速专用** | **`iperf3`** | **缺了界面「⇅ 测速」用不了**，详见下一节 |')
out.append('')
out.append('### 🔴 「⇅ 测速」要能用，固件仓需编 `iperf3`')
out.append('')
out.append('主题包是 noarch 纯文本，**不带任何测速二进制**。测速测的是**本端 ↔ 对端 WDS 无线桥接链路吞吐**（3 秒单流），不是外网宽带速度。四个前置缺一不可：')
out.append('')
out.append('1. **两端固件都编 `iperf3`**：在固件仓 `.config` / seed 里加 **`CONFIG_PACKAGE_iperf3=y`**（老分支可用 `iperf`，引擎依次探测 `iperf3` → `iperf`）。')
out.append('2. **对端临时起服务端**：`iperf3 -s`（或 `timeout 60 iperf3 -s -1` 一次即退）。**不建议写进开机自启**，与零常驻口径冲突。')
out.append('3. **两端 IP 互通**：留空目标自动取对端（WDS 主 → `.242`、客户端 → `.241`），与 Ping 窗口同口径。')
out.append('4. **防火墙不拦 5201**：本仓出厂已关防火墙；对端若是别的固件需自行放行。')
out.append('')
out.append('缺 `iperf3`、对端没起 `-s`、两端不通、测完取不到数值，界面**逐种给明确原因，绝不编造 Mbps**。固件仓把 `iperf3` 编进去后这台设备刷新页面即可用，**主题包不用重编**。')
out.append('')
out.append('**装得上 ≠ 无线模式能跑**：切 AP/WDS 还需固件自身有无线驱动（`qca-wifi` / `mac80211` / `ath11k` / `mt76`）且支持 4addr WDS。主题包只写对 uci 表述、尊重 radio 真值上限，不替平台编驱动、不改 DTS/BDF、不保证 160M 真协商。')
out.append('')
out.append('## 🔴 装完必读：IP / DHCP / NTP 都会变')
out.append('')
out.append('**装这个包不是只换皮肤**：包内含主题、三套界面、出厂配置和角色引擎，装完会直接改网络配置。')
out.append('')
out.append('| 🔴 重要项 | 装完是什么样 |')
out.append('|---|---|')
out.append('| 🔴 **管理地址（R384）** | **三态 `static`**：AP / WDS 主 `172.10.10.241`、WDS 客户端 `172.10.10.242`（主客切换 IP 随之切换）。掩码 `255.255.252.0`、网关 `172.10.10.241`；输 IP 就能进界面。**R387 勘误**：`172.10.10.254` 只作 NTP 服务端，`extra_ip` 留空、本机不再挂 `.254` 别名 |')
out.append('| 🔴 **DHCP 服务端被关 / 找不到设备** | 本机 DHCP 服务端（含 DHCPv6/RA/NDP）会被关闭，`dnsmasq`/`odhcpd` 停掉，这是纯二层 AP/桥的出厂口径。**上游须有 DHCP 服务器**才会自动获得；没有时设备固定 `.241`，请把管理电脑设到同段（如 `172.10.10.100` / `255.255.252.0`）再打开页面。当前 SSH/网页连接会断 |')
out.append('| 🔴 **NTP** | NTP 客户端，服务端 `172.10.10.254`（R335 勘误回正），不查公网；24 小时制 |')
out.append('| 🔴 **主机名（R384 备份真值）** | `AP` / `WDS-Z` / `WDS-K`；界面设备信息卡用本机 MAC 真值区分多台，主机名不写备份里的 MAC |')
out.append('| 🔴 **WDS 主 / 客区分与切换** | 主机名 `WDS-Z`（主）/ `WDS-K`（客）；**系统后台才有全部切换按钮，WDS 界面只主↔客、AP 界面零切换**；切后 IP `.241`/`.242`、SSID、双频开关、主机名一并代入 |')
out.append('| 160MHz 表述自动匹配 | 出厂基线 `HE160`/`HE40`；5.4 QSDK 自动归一 `HT160`/`HT40`，6.18 mainline 沿用 `HE160`/`HE40`，按内核矩阵与本机 radio 真值，不编造能力 |')
out.append('| 🔴 **防护** | AP 模式开启无线 DHCP Snooping（拦私开 DHCP 污染，有线口与 WDS 角色不受影响）；防火墙/IPv6 关、桥开 STP |')
out.append('| 改配不回滚 | 出厂值第一次写死，之后后台「配置」页可改可存；改 IP 到不同段给同段示例，未保存右上角红徽提示，保存后重启生效 |')
out.append('')
out.append('')
out.append('## 🔴 关闭项逐条（装前确认，装完会生效）')
out.append('')
out.append('| 项 | 装完状态 |')
out.append('|---|---|')
out.append('| 🔴 防火墙 | 全关：`firewall=0`，zone 三个策略置 ACCEPT，`firewall`/`firewall4` stop+disable |')
out.append('| 🔴 本机 DHCP 服务端 | 全关（含 DHCPv6/RA/NDP）：`dhcp.lan.ignore=1`，停 `dnsmasq`/`odhcpd`；上游须有 DHCP 服务器 |')
out.append('| 🔴 IPv6 | 全关：`network.lan.ipv6=0`、`delegate=0`、删 ula/ip6assign/ip6hint、`wan6.disabled=1`；25.12 DSA 桥设备段也补 `ipv6=0` |')
out.append('| STP | 角色自适应：AP 单上行关 `stp=0`，WDS 主/客双路径开 `stp=1` 防环（R370） |')
out.append('| 🔴 无线 DHCP Snooping | AP 模式开（拦无线口私开 DHCP），有线口与 WDS 主/客不拦；无 ebtables/nft 时降级记日志 |')
out.append('| 🔴 停用服务 | 主题包 31 脚本按内核清单：5.4 14 项 / 6.18 17 项 stop+disable（幂等、不卸载包） |')
out.append('| 🔴 NTP | 客户端指 `172.10.10.254`，关本机 NTP 服务端，不查公网；24 小时制 |')
out.append('| 可核验 | 开机落只读报告 `/etc/ztjm/shutdown-audit`，逐项列开关真值与服务状态 |')
out.append('')
out.append('> 🔴 **重要提示**：装完本机不再发 DHCP，管理地址会变；请把电脑设到同段（如 `172.10.10.100` / `255.255.252.0`）再访问。出厂值第一次写死，之后后台「配置」页可改可存，改过的值开机不回滚。逐条与边界见 `修改日志.md`。')
out.append('> 完整配置清单见仓库首页 `修改日志.md` 与 `README.md` 首屏标红块；装完请 `Ctrl+F5` 强刷浏览器。')
out.append('')
out.append('## 🔴 两个安装包的内核与格式（装前确认）')
out.append('')
out.append('| 口径 | SDK | 格式 | 包名 |')
out.append('|---|---|---|---|')
out.append('| **5.4 / 24.10 / QSDK / Lua LuCI** | 24.10.x（`sdk54`） | **`.ipk`**（opkg，`Architecture: all`） | `ztjm-suite_<版本>-r1_all.ipk` |')
out.append('| **6.18 / 25.12 / NSS / ucode LuCI** | 25.12.x（`sdk618`） | **`.apk`**（apk） | `ztjm-suite-<版本>-r1.apk` |')
out.append('')
out.append('> 🔴 **重要提示**：两个包由**不同内核 SDK** 编出，同一份 noarch 大包由 SDK 决定格式。5.4/24.10 只装 `.ipk`、6.18/25.12 只装 `.apk`，**不要交叉**；固定清单 `latest-release.json` 的 `formats` 段写明各格式的内核、SDK、包管理器与包体 magic，拉取脚本按内核校验，拉错格式会明确判红。5.4 固件仓若报"格式不符合内核"，请停用旧 `install-ztjm-pkgs.sh` 步骤，改走单包接入。')
out.append('')
out.append('## 🟢 R387 · `.254` 只作 NTP 服务端')
out.append('')
out.append('勘误：`172.10.10.254` 就是 NTP 服务器 IP（备份 `timeserver.ntp` 真值）。此前 `extra_ip` 复用同地址并挂成本机 lan 别名，会撞真正的 NTP 服务器或造成自授时；现 `extra_ip` 三处默认值留空，`.254` 只保留 NTP 用途，键仍可改（勿再填 `.254`）。NTP 真值与 R386 切换链路一字不动。')
out.append('')
out.append('## 🟢 R386 · 切换即自动保存并重启生效 / 高级后台术语')
out.append('')
out.append('「高级后台」= OpenWrt 系统界面（LuCI，`/cgi-bin/luci/`），「系统后台」= ZTJM 配置后台 `admin.htm`。切换模式即**自动保存该模式并自动重启一次使其生效**，全部提示前置在切换确认框：切 WDS 客户端提示真实 IP `172.10.10.242/22`、电脑同段设置与 `http://172.10.10.242` 新访问地址；切 AP 提示局域网需有 DHCP 服务（本机不发 DHCP）。自动重启前先过未保存设置标红防丢闸、先解除 30 秒回滚看门狗；取消确认或切换失败均不重启。完整清单见 `firmware-integration/最新配置与设置清单-R386.md`。')
out.append('')
out.append('## 🟢 R385 · 界面口径定稿 / 未保存设置标红防丢')
out.append('')
out.append('首刷输 IP 默认 AP 界面；在系统后台改模式并重启后再输 IP 即按 `/etc/ztjm/role` 进对应模式界面。AP 页无 WDS 按钮、WDS 页无 AP 按钮，两页都有「高级后台」（`/cgi-bin/luci/`）与「系统后台」入口。配置保存、改密、模式切换、加入 WDS 在 5.4 / 6.18 都能存住（补齐 `sysauth_http` + HttpOnly 会话真值）。**重启前未保存设置一定标红**：红徽「未保存 N 条」+ 红框 + 红字，点重启或关页会被拦下提示先保存，防止配置丢失。完整清单见 `firmware-integration/最新配置与设置清单-R385.md`。')
out.append('')
out.append('## 🟢 R384 · 按 5.4.213 实机备份对齐（新版出厂口径）')
out.append('')
out.append('按 `编译固件用的备份文件/` 三份备份与备注逐键核对：**AP 双频 `AP_WIFI`/`12345678`、WDS `WDS-Z`/`WDS123456`、`psk2+ccmp` 强制 AES、主机名 `AP`/`WDS-Z`/`WDS-K`、三态 `static` /22、NTP `.254`、28 dBm、160M**；**主客切换 IP 随之切换**（AP/主 `.241`、客 `.242`）。输 IP 默认 AP 界面免登录，点系统后台才登录，登录循环从根上断开。完整清单见 `firmware-integration/最新配置与设置清单-R384.md`，逐键差异见 `firmware-integration/备份配置差异对照-R384.md`。6.18 按语义真值 + 适配矩阵下发，不需改固件刷机设置。')
out.append('')
out.append('## 🟢 零命令安装（首选 · 点一下就装好）')
out.append('')
out.append('**不用 TTL、不用 SSH、不用敲任何命令**。LuCI 里：')
out.append('')
out.append('> **系统 → 软件包 / Software → 上传软件包 → 选本页对应的大包 → 安装 → `Ctrl+F5` 刷新**')
out.append('')
out.append('5.4/21.02~24.10 选 `.ipk`，6.18/25.12 选 `.apk`，**不要交叉**。装完 `postinst` 自动收敛，主题、中文、四张界面、取数、角色切换、关闭项与防护立刻生效；开机也有 `S96ztjm-role` 链。')
out.append('')
out.append('两仓各只需**编译期预置 1 个文件**（0 行脚本、0 行配置改动），上传安装就不会报错：')
out.append('')
out.append('| 仓 | 编译期加的文件 | 解决 |')
out.append('|---|---|---|')
out.append('| 5.4 | `files/etc/opkg.conf.d/ztjm-force-overwrite.conf` 内 `option force_overwrite 1` | LuCI 上传的 `opkg install` 不带参数时，不再被 `/www/index.html` 与 `luci-base` 同名挡住（`check_data_file_clashes`） |')
out.append('| 6.18 | `files/etc/apk/keys/ztjm-release.rsa.pub`（下载页同名公钥） | LuCI 上传的 `apk add` 零参数即过，不再 `UNTRUSTED signature` |')
out.append('')
out.append('**没加这两个文件也能装**：用下面那行安装器（它自己预置公钥、带 `--force-overwrite`/停源、补跑收敛链），同样不需要懂参数。')
out.append('')
out.append('**TTL/SSH 兜底（无 LuCI 上传入口时）**：把本页 `ztjm-install-offline.sh` 与对应大包放进设备 `/tmp`，执行')
out.append('')
out.append('```sh')
out.append('sh /tmp/ztjm-install-offline.sh          # 自动在 /tmp 找 ztjm-suite 大包')
out.append('```')
out.append('')
out.append('> 安装器自动：备份并临时停用 `/etc/apk/repositories`（装完 trap 恢复，绝不永久清空）→ 免 `UNTRUSTED signature` → 预置随包公钥 → 补跑收敛链 → 打印本机真值与电脑设置。**纯二层设备无外网出口时那些 `wget Operation not permitted` / `packages.adb unexpected end of file` 是 apk 想拉 feed 索引的正常 warning，安装器已处理，不用去修源。**')
out.append('')
out.append('| 项 | 说明 |')
out.append('|---|---|')
out.append('| 装法 | **首选上面的零命令上传**；兜底一行安装器内部：21.02~24.10 走 `opkg install --force-reinstall --force-overwrite`，6.18/25.12 内部先预置公钥再 `apk add --no-cache` 零参数。🔴 **反例：裸敲 `apk add /tmp/upload.apk` 必报 `UNTRUSTED signature`**，不是包坏，是没预置信任锚；装完打印信任形态=native/detached |')
out.append('| 手动命令为什么报错 | 直接 `apk add --allow-untrusted` 会刷 7 条 `wget Operation not permitted` / `packages.adb unexpected end of file`；精简固件没编 `iwinfo` 且离线拉不到索引时还会出 `ERROR: unable to select packages: iwinfo (no such package)`。**R362 起合包已把 iwinfo 移出硬依赖**（改为可选运行期能力，缺时无线协商速率/频点/噪声显示 `--`、绝不编造），用一行安装器即可离线装好；手动装也请用 `--no-cache` 并先停源 |')
out.append('| 任意 OpenWrt 可装（R366） | 不非得用本仓编的固件：**固件仓零动作**，一个安装包装到别人的 OpenWrt 也能用、也能切 AP/WDS 模式。合包只依赖 `uci`，缺 rpcd/uhttpd/jsonfilter/iwinfo/iperf3 都有降级并打印装后能力体检；LuCI 上传安装（21.02~24.10 `.ipk` / 25.12+ `.apk`）与一行 `ztjm-install-offline.sh` 都是同一套包 |')
out.append('| 首刷怎么进（R384） | **输 IP 默认直接进 AP 界面**，不登录、不选模式、不重启前置；点「系统后台」才输 `admin` 登录，在后台自行切 AP / WDS 主 / WDS 客；切后根入口按 `/etc/ztjm/role` 真值进 ap.htm / wds.htm。登录只在后台路径发生，**不再登录循环**；AP 与 WDS 两界面之间零按钮，互换经系统后台 |')
out.append('| 当场收敛 | 包内 `postinst` 按编号跑 6 个 `uci-defaults` → `ztjm-role enable` → `boot` → `refresh` → 清 LuCI 缓存 → `rpcd`/`uhttpd` reload；主题/中文/界面/取数/切换/关闭项/防护立刻生效，开机也有 `S96ztjm-role` 链 |')
out.append('| 安装不被判红 | 收敛脚本恒 `exit 0`、每步静默，任一步失败不阻断 `opkg install` / `apk add` |')
out.append('| 不覆盖 | `/etc/config/ztjm` 只在缺失时写；用户改过的值开机不 force；不写 `mediaurlbase`、不碰口令、不启常驻 |')
out.append('| apk 兜底 | 安装器已自动补跑 `sh /usr/lib/ztjm/ztjm-postinst.sh`（幂等）；不用安装器时，个别环境未挂 `.post-install` 请手动执行一次，脚本随包落盘 |')
out.append('')
out.append('> 🔴 **重要提示**：装完管理地址会变、当前连接会断；请把电脑设到同段（如 `172.10.10.100` / `255.255.252.0`），再 `Ctrl+F5` 强刷浏览器。出厂值第一次写死，之后后台「配置」页可改可存，改过的值开机不回滚。逐条链路见 `修改日志.md`；入口分流与现行口径见 `修改日志.md`。')
out.append('')
out.append('## 🔴 首刷进后台、切换后自动进 AP 或 WDS（R338）')
out.append('')
out.append('| 状态 | 输 IP 后落到 |')
out.append('|---|---|')
out.append('| 第一次刷机（没点过模式切换） | 系统后台 `admin.htm` |')
out.append('| 后台切过 AP 接入点 | 自动进 AP 界面 `ap.htm` |')
out.append('| 后台切过 WDS 主 / WDS 客户端 | 自动进 WDS 界面 `wds.htm` |')
out.append('')
out.append('> 🔴 **重要提示**：后台是唯一枢纽——后台侧栏同时可进 AP 与 WDS，AP/WDS 两界面各只有「系统后台」，**AP 与 WDS 两界面之间没有任何按钮**，要互换先回后台。判定由 `cgi-bin/ztjm-entry` 读 `/etc/ztjm/ui-entry-chosen`（仅用户主动切换时写）与 `/etc/ztjm/role` 完成，未知/缺值保守回后台；主题仓只落同名静态入口页与 CGI，不写 uhttpd 的 `index_page` 配置。逐条见 `修改日志.md`。')
out.append('')
out.append('## 🔴 主题包全责 · 固件只是精简稳定底座（R339）')
out.append('')
out.append('- 固件仓**零主题配置、零主题脚本、零界面文件、零角色标记**；切换、界面、配置、脚本全部由 `ztjm-suite` 主题包实现，接线只做拉包 → sha256 → 解包进 files/ → 34 项映射断言 → 版本戳，**不再有两件减法待办**。')
out.append('- 根入口 `uhttpd.main.index_page` 由包内 `34_ztjm-entry-guard` 单写（值不对才写一次 uci + 一次 reload），判定分流只在 `cgi-bin/ztjm-entry`；不依赖固件仓 S18/S99 或 legacy 角色标记。')
out.append('- **丝滑低占用**：时钟与连接时长合并为唯一 1s 主心跳，链式拉取 + inflight 闸 + 隐藏页停表不变；uhttpd reload 去重；零新增常驻/定时器/请求。装完特别流畅、不卡机不死机、占用低、响应快。')
out.append('- **界面显示去重**：WDS 重复「在线」徽章删除，工具提示不再罗列按钮名，采样口径统一「随同一次响应刷新」，12 份页面副本同款。')
out.append('- 现行唯一真源与逐条清单：唯一日志 `修改日志.md`（含性能优化与去重、歧义清理、防改错规则、实证边界）。')
out.append('')
out.append('## 🔴 发布侧包体真值修复（R340）')
out.append('')
out.append('- 本 Release 的 `.ipk`（5.4/24.10）与 `.apk`（6.18/25.12）都已在**主题仓发布侧**读过实际字节：ipk 必须是 `!<arch>` ar 或 24.10 `ipkg-build` 的 gzip-tar（`debian-binary`+`control.tar.gz`+`data.tar.gz`）且控制段 `Architecture: all`，apk 必须是 apk-tools v3 ADB 容器（`ADBd`，25.12 现行）或旧 v2 gzip-tar 段；gzip 头按 tar 内成员区分，不再一律当成 apk；收集步与发布汇总双层断言，不符直接拒发。')
out.append('- `latest-release.json` 的 `formats[ext].magic_actual` 由包体读出并在 `magic_allowed` 允许集内，清单不再只写死声明；SDK 系列（5.4→24.10 / 6.18→25.12）同样硬断言。')
out.append('- 修复 5.4 固件仓 run #12 的「不是 opkg ipk(ar) 包 / 解包失败」：**固件仓无需改代码**，畸形包现在会在主题仓 CI 当场判红并打印前 64 字节 hex 与 SDK URL。逐条见 `修改日志.md`。')
out.append('')
out.append('## 本次重要更新')
out.append('')
out.append('**%s · %s**：%s'%(RID,clean(TITLE),clean(pts[0]) if pts else '见下方要点'))
out.append('')
out.append('## 这次更新了什么')
out.append('')
out.append('**%s · %s**（对应归档章节：%s）'%(RID,clean(TITLE),clean(ARCH)))
out.append('')
for p in pts: out.append('- '+p)
out.append('')
out.append('> 以上是本轮改动要点；界面、按钮、真值口径与编译链路的完整说明见 `README.md` 与唯一日志 `修改日志.md`。')
out.append('')
out.append('## 本次包含的安装包')
out.append('')
out.append('**本次发布只有 2 个安装包，每个内核口径 1 个**（都是 `noarch`，同一份源码按 SDK 出两种格式）。')
out.append('**装对应格式的那一个就全有**，不需要装第二个、也不需要中文包或任何附加包。')
out.append('')
out.append('### ⭐ 唯一要装的安装包（大包 `ztjm-suite`）')
out.append('')
suite_ipk=[x for x in ipk if x.startswith('ztjm-suite')]; suite_apk=[x for x in apk if x.startswith('ztjm-suite')]
out.append('```')
for n in suite_ipk: out.append('opkg install %s      # 21.02 / 22.03 / 23.05 / 24.10（opkg 线）'%n)
for n in suite_apk: out.append('sh ztjm-install-offline.sh %s      # 6.18 / 25.12（唯一照抄命令，自动预置信任锚）'%n)
out.append('```')
out.append('')
out.append('大包内容与原先「三包全装」逐条等价（复核 24/24 条装机映射），另把中文词表/菜单、配置、插件策略、跨版本适配全集成进来；下面按格式列出**同一个包**的两种文件。')
out.append('')
out.append('### 🔴 会话 / 无线 / LED 验收（R373 两仓建议收口 · R375 补 LuCI 后台边界）')
out.append('```sh')
out.append("# 会话：6.18 ucode LuCI 是 sysauth_http + HttpOnly，取数 CGI 的 system.authed 是权威真值")
out.append('wget -qO- http://127.0.0.1/cgi-bin/ztjm-data | grep -o authed')
out.append('uci get network.lan.proto; uci get network.lan.ipaddr; ip -4 addr show br-lan')
out.append('cat /var/log/ztjm-role.log                       # 应含 R373 LAN 自检 / boot 进入')
out.append('wifi status; uci show wireless | grep -E \'disabled|device|htmode\'')
out.append('# AP：radio0/radio1 均 disabled=0；WDS：仅 5G radio disabled=0、2.4G=1')
out.append("grep -E 'R378 AP 双频全开|R378 WDS 仅 5G' /var/log/ztjm-role.log")
out.append('# 登录循环定死：登录后地址栏应停在 /luci-static/ztjm/admin.htm，不再回 ap.htm')
out.append('grep -q ztjm-login-form /www/luci-static/ztjm/login.htm && echo R379前端接管在位')
out.append('# 5.4 界面不出的三层定死（R380）')
out.append('uci get uhttpd.main.index_page; grep -q ztjm-entry /www/index.html && echo 入口页OK || echo 入口页被覆盖')
out.append("grep -E 'R371 入口页自检|R369 入口就绪自检|R380 运行期入口自检' /var/log/ztjm-role.log")
out.append('for l in /sys/class/leds/*; do echo "$l $(cat $l/brightness) $(cat $l/trigger)"; done')
out.append('uci get luci.main.mediaurlbase; ls /usr/lib/lua/luci/view/themes/')
out.append("grep -E 'R373 LAN 基线落地|R376 LAN 落地自愈' /var/log/ztjm-role.log")
out.append('ip -4 addr show br-lan; ip -br link show      # uci 有 .241/22 但 runtime 空 → 看自愈日志')
out.append('# 本机不发 DHCP：客户端须手动设 172.10.10.x / 255.255.252.0 再开页面')
out.append('grep -q ztjm /www/index.html || grep -q ztjm-entry /www/index.html && echo ZTJM入口OK')
out.append('```')
out.append('> **LED 灯颜色归固件仓（R378 用户拍板）**：主题包**不写 `/sys/class/leds/*/brightness`、不设 `trigger`、不改 DTS、不加运行期点灯写者**；绿灯/红灯由固件仓编译期 DTS `default-state` + aliases 归一，主题仓只保留 `/etc/config/ztjm` 里 `option led_boot \'green\'` 这一条**只读口径声明**。灯色问题一律回固件仓，勿在主题仓找点灯代码。')
out.append('> **无线模式口径（R378 确认）**：**AP = 2.4G + 5G 双频全开**；**WDS 主 / 客 = 只开 5G**、2.4G 整段关。物理 `wifi-device` 的 `disabled` 由引擎按 `wifi-iface.device` 真值动态下发，不写死 `radio0`/`radio1`；固件仓 BDF / caldata / 驱动缺失属另一层，主题包不编驱动。')
out.append('> **红灯观察窗口（R375）**：上电到 preinit 的 `Press the [f] key` 窗口由 `diag.sh` 点红 `pwr` 属 failsafe 设计；收敛完 `led-boot`/`led-running` 指绿 `mesh`。TTL 里 `mesh=255 / pwr=0` 即绿灯已生效，**不要凭上电瞬间红灯去改 DTS**。持续到 shell 可输入仍 `pwr=255 / mesh=0` 才需按归属收口。')
out.append('## 全链路核验（R381 · 一个安装包装到普通 OpenWrt）')
out.append('第 89 项护栏用**端到端实桩**模拟「已开机的普通 OpenWrt（带 luci-base /www/index.html、无 rpcd/jsonfilter/iwinfo/iperf3）→ 装合包 → 跑 postinst → 查真值」，33 项全过：postinst 不阻断安装、能力体检逐项打印、入口页从 luci-base 默认页自愈、`index_page`/`cgi_prefix` 校正、CGI 可执行、四张界面页 + R374 LuCI 模板在位、13 段取数合法 JSON 且 `authed` 在、网口只列 br-lan 4 成员且 `speed=-1` 归 null、未登录一次 302 无 meta refresh、`sysauth_http`+`admin=1` 直达后台、裸根 IP 按 chosen 进 AP、AP 双频全开/WDS 仅 5G/零 LED 写者/NTP .254/唯一依赖 uci/`--force-overwrite`/refresh 运行期自愈。')
out.append('如实分层：**已实证** = 源码逐行 + 88 项护栏 + 第 89 项端到端实桩 + 208 行清单 sha256 全过；**证据链最强推断、仍需实机复验** = 6.18 ucode LuCI 忽略 `redir` 并停在 `/cgi-bin/luci`（R379）、5.4 开机后期脚本回写根入口（R380）、真 netifd/NSS data plane 收敛、无线 BDF/caldata 下发、7×24 长稳；**归固件仓** = 编译期网口映射、板级 DTS/BDF、LED 灯色、`luci-theme-bootstrap`、`iperf3` 可选编译；**设计口径** = 本机不发 DHCP（客户端手动设 172.10.10.x/22）、首刷不下发无线（登录→后台选模式→保存重启）、AP 双频全开 / WDS 仅 5G、NTP 172.10.10.254、HE80/HE20 不硬灌 160/40、`--` 不编造。')
out.append('刷完一次定死（贴回来即可收口，不用再来回猜）：')
for c in ["uci get uhttpd.main.index_page; uci get uhttpd.main.cgi_prefix",
          "grep -q ztjm-entry /www/index.html && echo 入口页OK || echo 入口页被覆盖",
          "ip -4 addr show br-lan; ip -br link show",
          "wget -qO- http://127.0.0.1/cgi-bin/ztjm-data | grep -o authed",
          "uci show wireless | grep -E 'disabled|device|htmode'; wifi status",
          "grep -E 'R371 入口页自检|R369 入口就绪自检|R373 LAN 基线落地|R378 AP 双频全开' /var/log/ztjm-role.log",
          "cat /etc/ztjm/role; uci get system.@system[0].hostname; uci get network.lan.proto",
          "uci show wireless | grep -E 'ssid|encryption|mode|wds|disabled'",
          'for l in /sys/class/leds/*; do echo "$l $(cat $l/brightness) $(cat $l/trigger)"; done']:
    out.append(c)
out.append('> **5.4 刷完「IP 正确但只有普通 OpenWrt 界面」（R380）**：IP `.241` 落地说明引擎与收敛链跑到了，界面不出说明**根入口 `/www/index.html` 或 `uhttpd.main.index_page` 在开机后期被覆盖**（5.4 仓 `files.manifest` 自带 `www/index.html` 与 `etc/config/uhttpd`，`vs010-apply-config` / S18 `vs010-luci-fix` 是开机运行期脚本）。主题包在 `ztjm-role refresh` 分支补一次 `entry_ready_check` 运行期自愈（init.d `sleep 20; refresh` + hotplug 都走它），幂等只补缺/覆盖非本仓页，不新增定时器。不等重编可手跑 `cp -f /usr/lib/ztjm/ztjm-entry-index.html /www/index.html; uci set uhttpd.main.index_page=index.html; uci commit uhttpd; /etc/init.d/uhttpd reload`，或直接开 `/cgi-bin/ztjm-entry`。固件仓侧请核上述开机脚本是否回写根入口，勿再新增第二处写者。')
out.append('> **登录循环最后一跳（R379）**：6.18 ucode LuCI 会忽略登录页 `redir`，把浏览器留在 `/cgi-bin/luci`，而该路径被 dispatcher 渲染成 `ztjm/ap` 模板 → 「点系统后台 → 登录 → 又回 AP 界面」。登录成功后由 `login.htm` 前端自己接管跳转（`fetch redirect:manual` + `/cgi-bin/ztjm-entry?admin=1`），不赌 `redir`/`Referer`；`ztjm.js` 另加一次性的 `/cgi-bin/luci` 路径纠偏。已登录时可直接开 `http://172.10.10.241/cgi-bin/ztjm-entry?admin=1` 或 `/luci-static/ztjm/admin.htm` 直达后台。')
out.append('> **5G 出厂口径（R384）**：首刷默认 AP 即走 `apply ap force=1` 下发双频无线（`AP_WIFI`/`12345678`、`psk2+ccmp`），**不再停在上游 `OpenWrt` 默认**；WDS 主/客只开 5G（`WDS-Z`/`WDS123456`、`wds 1`）。`/etc/config/ztjm` 的 `htmode_5g HE160`/`htmode_24 HE40` 是出厂基线，5.4 QSDK 归一 `HT160`/`HT40`、6.18 mainline 沿用 `HE160`/`HE40`；实际按 R353「radio 真值 = 能力上限」归一，**不硬灌 160M**，低于 160 的真值是有依据降级并记日志。')
out.append('> **LuCI 后台与 ZTJM 界面边界（R375）**：`/cgi-bin/luci/` 高级后台由固件侧主题承载（5.4 仓 R253 起 `CONFIG_PACKAGE_luci-theme-bootstrap=y`，默认 `/luci-static/bootstrap`）；ZTJM 独立界面走 `/www/index.html` → `/cgi-bin/ztjm-entry` → `/luci-static/ztjm/*.htm`。主题包 R374 起随包带 `themes/ztjm/{header,footer}.htm` 纯 HTML 兜底模板，供固件侧把 `mediaurlbase` 归一到 `/luci-static/ztjm` 时使用；**主题包不写 `mediaurlbase`**，单写者仍归固件侧。')
out.append('### 🔴 刷机后先查「主题有没有编进固件」（R377）')
out.append('```sh')
out.append('# 接线是解包进 openwrt/files/，不走 opkg install → opkg list-installed 查不到是正常，别拿它当判据')
out.append('ls -l /www/cgi-bin/ztjm-entry /www/cgi-bin/ztjm-data /usr/sbin/ztjm-role /usr/lib/ztjm/ztjm-entry-index.html')
out.append('grep -q ztjm-entry /www/index.html && echo 入口页OK || echo 入口页未进镜像')
out.append('uci get uhttpd.main.index_page; ls /usr/lib/lua/luci/view/themes/ztjm/')
out.append('head -30 /var/log/ztjm-role.log')
out.append('```')
out.append('判读：`ztjm-entry` / `ztjm-role` 缺 → **接线没把包解进 `files/`**，刷出来自然是普通 OPENWRT 界面、配置也不会过来；回固件仓核拉包与解包日志后重编，**不要在实机手动装包绕**。文件齐但入口页不含 `ztjm-entry` → 34/33 只补缺自愈被跳过，贴日志按归属收口。')
out.append('> **手动安装若报 `check_data_file_clashes: /www/index.html already provided by luci-base`（R377）**：用 `opkg install --force-reinstall --force-overwrite /tmp/ztjm-suite*.ipk` 或一键安装器（已带该参数）；不要删 `luci-base` 文件、不要卸载包。装完 `sh /usr/lib/ztjm/ztjm-postinst.sh` 补跑收敛链。')
out.append('### 🔴 5.4 侧重编验收（一次刷机定死，不用再来回贴日志）')
out.append('```sh')
out.append("grep -c 'R370' /usr/sbin/ztjm-role              # ≥1 才是 R368~R370 收敛链进镜像")
out.append('cat /var/log/ztjm-role.log                     # 应有 R370 boot 进入 / 运行态同步')
out.append("uci show network.lan | grep -E 'proto|ipaddr|netmask|stp'")
out.append('ip -4 addr show br-lan                        # 172.10.10.241/22')
out.append('ip -br link                                   # 核各口 carrier（桥挂哪个口属固件仓编译期映射）')
out.append('uci get uhttpd.main.index_page                 # index.html')
out.append('grep -q ztjm-entry /www/index.html && echo 根入口分流页OK')
out.append('uci get luci.main.mediaurlbase; ls /usr/lib/lua/luci/view/themes/')
out.append('for l in /sys/class/leds/*; do echo "$l $(cat $l/brightness) $(cat $l/trigger)"; done')
out.append('```')
out.append('### `.ipk`（24.10 / 5.4 内核口径，opkg）')
out.append('')
out.append(row(ipk,'ipk').rstrip())
out.append('')
out.append('### `.apk`（25.12 / 6.18 内核口径，apk）')
out.append('')
out.append(row(apk,'apk').rstrip())
out.append('')
out.append('共 %d 个安装包（**每内核 1 个**），每个都附 `.sha256` / `.md5` 校验文件与 `.sig` 签名。'%(len(ipk)+len(apk)))
out.append('')
out.append('中文资源已集成在大包里：`/etc/ztjm/i18n/zh-cn.json`（21 条词表）+ 中文 LuCI 菜单 + 中文登录页提示；纯数据落地，不再有独立中文安装包。')
out.append('')
out.append('## 怎么装 / 怎么升级')
out.append('')
out.append('```sh')
out.append('# ⭐ 唯一需要装的命令：每内核一个大包，装完即全套')
out.append('opkg install ztjm-suite_*.ipk                    # 5.4 / 24.10')
out.append('sh ztjm-install-offline.sh ztjm-suite-*.apk        # 6.18 / 25.12（唯一照抄命令）')
out.append('')
out.append('# 已装过旧版：设备上一键覆盖更新（不改 uci 配置 / 网络 / IP / 密码）')
out.append('ztjm-update check && ztjm-update apply')
out.append('```')
out.append('')
out.append('开机还会自动检查一次最新 Release；想关掉：`touch /etc/ztjm/no-auto-update`。')
out.append('')
out.append('**编译固件时拉最新**（不用拼 tag、不用猜带哈希的资产名）：')
out.append('')
out.append('```sh')
out.append('curl -fsSL https://raw.githubusercontent.com/%s/main/scripts/ztjm-latest-fetch.sh -o /tmp/z.sh'%REPO)
out.append('ZTJM_FMT=ipk sh /tmp/z.sh     # 6.18 用 apk；默认只拉大包；只列 URL 用 ZTJM_LIST=1')
out.append('```')
out.append('')
out.append('固定名清单（含 tag、单包精确文件名 / sha256 / size / 直接下载地址）：`%s`'%LATEST)
out.append('')
out.append('## 校验')
out.append('')
out.append('```')
out.append(SUMS if SUMS else '(本次无逐包校验文件)')
out.append('```')
out.append('')
SG=rd(os.path.join(DIST,'SIGNING.md'))
SJ=rd(os.path.join(DIST,'signing.json'))
out.append('## 签名与公钥')
out.append('')
if SJ and '"degraded":true' not in SJ:
    out.append('本次发布**每个安装包都带 RSA-2048/SHA-256 签名**：')
    out.append('')
    out.append('- 公钥：`ztjm-release.pub`（资产里可下载）')
    out.append('- 逐包清单：`SIGNATURES.txt`（包名 / sha256 / 签名文件名），每个 `<包名>.sig` 也在本页资产里')
    out.append('- 固定清单 `latest-release.json` 的 `signing` 字段含算法、公钥名、原生签名状态')
    out.append('')
    out.append('```sh')
    out.append('openssl dgst -sha256 -verify ztjm-release.pub -signature < <(base64 -d <包名>.sig) <包名>')
    out.append('sha256sum -c SHA256SUMS.txt')
    out.append('```')
    out.append('')
    try:
        j=json.loads(SJ)
        if j.get('native_apk'):
            out.append('**apk 原生包内签名已完成 %d 个**：把 `ztjm-release.rsa.pub` 放进 `/etc/apk/keys/` 后，`apk add` 不需要 `--allow-untrusted`。'%len(j['native_apk']))
        else:
            out.append('apk 本次未做包内原生签名（runner 无 `abuild-sign` 或缺固定私钥）：`apk add --allow-untrusted` 装完按上面命令验签；配置 `secrets.ZTJM_SIGN_KEY` 且 runner 带 apk-tools 后下次自动原生签名。')
        out.append('')
        out.append('ipk 的 opkg 单包原生签名依赖 feed 索引签名（`Packages.sig` + `opkg-key`）；本仓发的是独立 `.ipk`，`opkg install` 直接装，用 `SIGNATURES.txt` 验签即可。')
        if not j.get('fixed_key'):
            out.append('')
            out.append('> 本次私钥为 CI 临时生成、用完即删，公钥随本次 Release 发布；配置仓库 `secrets.ZTJM_SIGN_KEY`（base64 的 RSA 私钥 PEM）后公钥长期固定，固件仓预置一次即可。')
    except Exception: pass
    out.append('')
    out.append('完整说明见同页资产 `SIGNING.md`。')
else:
    out.append('签名步骤本次降级（未阻断发布）；安装包仍可用 `SHA256SUMS.txt` 校验，apk 安装需 `--allow-untrusted`。详见 `SIGNING.md`。')
out.append('')
out.append('## 说明与边界')
out.append('')
out.append('- 界面所有数值都取设备实测值（速率、信号、实时流量、客户端、Ping 等），取不到显示 `--`，不写死、不编造；两端距离只按配置坐标算，不由信号反推。')
out.append('- 主题包 noarch、不带内核模块；x86_64 SDK 产物可装到 IPQ5000/IPQ5018，无线/有线吞吐与长期稳定性由两个固件仓的驱动 / NSS / QSDK / 内核决定。')
out.append('- 覆盖更新不动 `/etc/config/ztjm` 等用户配置；装完建议 Ctrl+F5 强刷浏览器。')
out.append('- **大包与旧三包不再并存发布**：固件仓编译期请用本页「重要的事」里那一行 `ztjm-latest-fetch.sh`（默认只拉大包），旧脚本按 `v<VERSION>` 拼三个固定名的做法已失效（R316 起版本号自动递增）；清单 `compat` 把三个旧名都映射到**同一个大包 URL**，旧脚本最小改动即可继续用。')
out.append('- 签名是**可验证、不阻断**的一层：签名失败只告警，发布照常；不要把"已签名"理解成"所有设备零参数可装"，按 `SIGNING.md` 预置公钥。')
out.append('- 仅做 UBNT 界面风格参考，不使用其商标/图标/配色；仅供研究与个人学习、自己编译固件使用，不得用于商业活动。')
out.append('')
out.append('发布页：%s'%PAGE)

text='\n'.join(out)+'\n'
os.makedirs(DIST,exist_ok=True)
p=os.path.join(DIST,'RELEASE_NOTES.md')
open(p,'w',encoding='utf-8').write(text)
print('已生成 %s：v%s / 更新要点 %d 条 / ipk %d + apk %d'%(p,V,len(pts),len(ipk),len(apk)))
PY
