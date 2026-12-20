# AP-WDS-ZTJM · 仿 UBNT 风格 OpenWrt LuCI 主题 + 主客切换引擎

> 一套仿 UBNT 风格的 OpenWrt LuCI 界面，含 **系统后台 / AP 接入点 / WDS 网桥** 三套页面与
> 三个角色切换按钮。装包即用：IP 固化、主客切换、实时取数、深浅主题、覆盖更新全带。
> 界面上**所有数值取设备实测值，取不到显示 `--`** —— 不写死、不拿信号强度估距离。

| 关键信息 | 口径 |
|---|---|
| 支持内核 | `5.4.164` QSDK（Lua LuCI）与 `6.18.64` NSS 主线（ucode LuCI） |
| 对应固件 | 24.10.x → `.ipk`/`opkg`；25.12.x → `.apk`/`apk add --allow-untrusted` |
| 产物 | **每次发布只有 2 个安装包**：5.4/24.10 一个 `.ipk`、6.18/25.12 一个 `.apk`，都是 `ztjm-suite` 大包（界面/配置/中文全集成），每包带 `.sha256`/`.md5`/`.sig` |
| 资源开销 | 纯 CSS + 原生 JS + shell CGI，无内核模块、无常驻服务、无外部库/CDN |
| 数值来源 | ubus / `iw` / `ip` / `/proc` 真值，13 段 JSON 一次批量取数，隐藏页停表 |

---

## 这仓库是干嘛的

给 **H3C RAX3000Q / VS010 系列（IPQ50xx）** 的两个固件仓做统一的 Web 界面与角色引擎：

- [gggbin2026/OPNWRT5.4-WDS-AP-RAX3000Q-VS010](https://github.com/gggbin2026/OPNWRT5.4-WDS-AP-RAX3000Q-VS010)（5.4 QSDK）
- [gggbin2026/OPENWRT6.18NSS-RAX3000Q-VS010](https://github.com/gggbin2026/OPENWRT6.18NSS-RAX3000Q-VS010)（6.18 主线）

主题仓只出 **noarch 包** 与 **Release 安装包**；驱动、NSS offload、无线速率与长期稳定性由两个固件仓决定。
别人编译固件时**一行脚本**就能拉到本仓最新 Release 的合包装进固件（见下方「编译期接入：直接拉最新」）。

---

## 重要的事（先看这里）

| 你要什么 | 怎么办 |
|---|---|
| **每个内核只装一个包就要全套界面 / 配置 / 中文** | 装 **`ztjm-suite` 大包**：主题 + 三套界面 + 取数后端 + 切换引擎 + 中文资源 + 插件策略全集成。**装一个就全有，无需安装其它包** |
| 固件仓接入、怕漏界面或配置 | 一行接入：`ZTJM_FMT=ipk sh scripts/ztjm-latest-fetch.sh`（6.18 用 `apk`），**默认只拉这一个大包**且 sha256 校验 |
| 覆盖后确定答案（R331） | 覆盖已完成，**两仓只补两件减法**（5.4 删旧接入/harden 步骤、6.18 停 Theme feed 写出），其余不许改、全由主题仓处理；`S96ztjm-role` 开机链已由接线主件接管。详见 `三仓交叉核验与确定答案-R331.md` |
| 交付物落点（R330） | **包只放主题仓**：单包 ipk/apk 由主题仓 CI 发到主题仓 Release；`ZTZM-*` 全包/补丁包与接线补丁都在主题仓；两固件仓只在编译期临时拉包解包进 `openwrt/files/`，不存包、不发 Release |
| 交付包命名（R330） | 以后全包/补丁/接线补丁/效果图/汇总包一律 `ZTZM-…+MB大小标识` 开头，命名与校验规则见 `交付包命名约定.md` |
| 三仓交叉核验（R329） | **两固件仓只三步**：覆盖接线补丁 → `build.yml` 加一步 → 不再写第二套 ztjm 配置/脚本；其余全由主题仓处理。确定答案见 `三仓交叉核验与确定答案-R329.md`，三仓现行口径见 `R329-配置清单.md` |
| 配置编辑（R328） | 出厂值写死但**可改可存**：后台「配置」页 14 项，右上角红色「未保存 N 条」徽标，改 IP 到不同段给同段示例提示，点保存后重启生效；改过不被默认值回滚 |
| 职责边界（R327） | 主题仓 = 全部主题/界面/配置/脚本唯一真源；固件仓 = 精简满速稳定不死机固件 + 少量开机脚本 + `build.yml` 一行接入。详见 `firmware-integration/职责边界-R327.md` |
| 界面精简（R327） | 资源仪表盘 2 表（删存储 + 剩余内存去重为一行真值）；左侧只 3 个真实可点工具（站点扫描/Ping/测速）且上下铺开；同页 data-k 零重复 |
| 出厂配置（R326） | LED 绿灯 / NTP 客户端 24h 指 `172.10.10.254` / WDS `WDS_AP`+`WDS123456` / AP `AP`+`12345678` / 28dB / 自动信道 / 只 AX / 5G 160M / 2.4G 40M；详见 `R326-配置清单.md` |
| 固件仓怎么把主题编进固件 | `firmware-integration/` 给 5.4/6.18 各一份接线补丁：走 `ztjm-latest-fetch.sh` 固定清单拉 `ztjm-suite` 单包解包进 `openwrt/files/`，26 项装机映射 + 硬断言；两仓 `build.yml` 各加一步。WDS 主/客/AP 模式由 `/etc/vs010/role` 继承保持，主题仓不改模式 |
| 界面配色 / 登录 / 菜单 | UBNT 式中性灰深浅两套；左侧菜单 15px 放大带图标；访问管理页若无 LuCI 会话会跳系统登录页（口令由 LuCI 校验，本仓不存口令）；`data-no-auth` 可关闭门禁 |
| AP / WDS 界面怎么看 CPU、内存、剩余内存 | 四宫格下方是 **4 个仿 UBNT 汽车仪表盘**（CPU / 内存 / 存储 / 剩余内存），绿 0~60 / 黄 60~85 / 红 85~100；指针、数字色、当前段亮边全由同一个真实百分比算出。CPU 取 /proc/stat 相邻两次采样，**首次轮询显示 `--`、5 秒后出真值**；剩余内存大数字是 MemAvailable 真值 MB；取不到一律 `--`，不填示例值 |
| 6.18 / 25.12 / ucode 那侧 self.ip、self.mac 能取吗 | 能取：与 5.4 **共用同一份** `/www/cgi-bin/ztjm-data`（合包 install 段只铺一条），三级回退两侧生效；6.18 资源树无独立脚本、三处 JS 一致、.ut 页面有 self.mac 占位；独立 CGI 不经 LuCI controller，lua/ucode 差异不影响取数；双口径六形态实证见 `verify-legacy-ip-fallback.sh` |
| 老系统（5.4 QSDK / 24.10 / Lua LuCI）装得上吗 | 装得上：大包 noarch、编译期铺文件不触发 opkg 依赖解析；取数侧已做三级回退，**不需要 ip-full、不改固件仓 .config**，`self.ip`/`self.mac` 不再因 busybox ip 无 `-j` 显示 `--` |
| 中文 | **中文已集成进大包**（词表 21 条 + 中文菜单 + 登录页提示），不需要另装中文包；界面文案本就中文硬编码，不依赖 `luci-i18n-base-zh-cn` |
| 签名 | 每次发布**每个安装包都有 RSA 签名**：公钥 `ztjm-release.pub`、清单 `SIGNATURES.txt`、说明 `SIGNING.md` 随 Release 发布；固定清单 `latest-release.json` 的 `signing` 字段记录算法与原生签名状态 |
| 看更新了啥 / 分新旧 | 下载页 `RELEASE_NOTES.md` 有「重要的事 + 本次重要更新 + 这次更新了什么」；版本号按运行序号自动递增，比数字即可 |
| 升级 | `ztjm-update check && ztjm-update apply` 覆盖安装，不动 uci 配置；开机自动检查一次 |

## 能干什么

- **三套界面**：系统后台（角色切换 + 工具）、AP 接入点页（双射频/客户端/网口）、WDS 网桥页（本端/对端/链路拓扑/客户端）
- **一键切角色**：WDS 主 / WDS 客户端 / AP 三按钮 + 进 WDS / 进 AP；AP 与 WDS 互不出现对方入口，都能回后台
- **透明网桥 WDS**：mac80211 4-address 纯二层桥，不跑 relayd/NAT；切角色即收敛关 DHCP 服务端、防火墙、IPv6，开 br-lan STP
- **真值仪表盘**：速率、RSSI、SNR、CCQ、链路质量、网口速率、客户端列表、实时上下行折线、Ping、测速（需固件有 iperf3）
- **无线 DHCP Snooping**：AP 拦无线侧私开 DHCP，WDS 自动放行 5G trusted 上行；`ebtables`/`nft` 能力检测，缺则降级不下规则
- **双内核 / 双版本**：按内核分资源目录、按 SDK 出对应格式包、运行期探测引擎与包格式并清旧缓存
- **深浅主题 + 高清**：整数 px 字形、灰度抗锯齿、纯 CSS 矢量图标，尊重系统"减少动效"
- **覆盖更新**：`ztjm-update` 校验清单 + sha256 后覆盖**单个大包**，开机自动检查一次，不写 uci 配置

---

## 效果图

### AP 接入点页（深色 / 浅色）

| 深色 | 浅色 |
| --- | --- |
| ![AP 页深色](docs/screenshots/AP界面-深色.png) | ![AP 页浅色](docs/screenshots/AP界面-浅色.png) |

### WDS 网桥页（深色 / 浅色）

| 深色 | 浅色 |
| --- | --- |
| ![WDS 页深色](docs/screenshots/WDS界面-深色.png) | ![WDS 页浅色](docs/screenshots/WDS界面-浅色.png) |

### 系统后台与登录页

| 系统后台 | 登录页 |
| --- | --- |
| ![系统后台](docs/screenshots/系统后台-深色.png) | ![登录页](docs/screenshots/登录页.png) |

### 局部高清

| 信号三色条（红/黄/绿实色 + 真实 RSSI 游标） | 上联拓扑卡 |
| --- | --- |
| ![信号三色条](docs/screenshots/信号三色条-局部高清.png) | ![上联拓扑卡](docs/screenshots/上联拓扑卡-局部高清.png) |

> 效果图为本地真实模板 + 真实取数桩渲染，不是示意图；仓库内原图在 `docs/screenshots/`。

---

## 三个包

| 包 | 职责 |
|---|---|
| `luci-theme-ap-wds-ztjm` | 主题 + 后台/AP/WDS 三界面（CSS / JS / htm / ut / Lua 视图） |
| `ztjm-rpcd` | 只读取数 CGI `/www/cgi-bin/ztjm-data`（速率/RSSI/终端，输出 JSON） |
| `ztjm-role` | 切换引擎：IP 固化、主客/AP 切换、NTP、回滚、菜单/ACL/CGI、覆盖更新 |

发布的大包 `PKGARCH:=all`，不带内核模块、不常驻进程；仓库里旧三包/中文包的 Makefile 仅作合包的源码来源，CI 不编译、不发布。5.4 侧资源只有 `.htm`，6.18 侧只有 `.ut`，互不串模板。

## 安装

```sh
# 5.4 / 24.10 / opkg
opkg install luci-theme-ap-wds-ztjm_*.ipk ztjm-rpcd_*.ipk ztjm-role_*.ipk
# 6.18 / 25.12 / apk
apk add --allow-untrusted luci-theme-ap-wds-ztjm-*.apk ztjm-rpcd-*.apk ztjm-role-*.apk

ztjm-role show                  # 看当前角色
curl -s http://IP/www/cgi-bin/ztjm-data | jsonfilter -e '@.wireless.rate_mbps'  # 速率真值
```

装完清 LuCI 缓存、直出三按钮页，不写 `mediaurlbase`（由固件侧设置），不白屏。
登录密码走系统 `passwd`；首次登录提示修改默认 `root/admin`。

---

## 详细配置介绍

**全部默认值都在 `/etc/config/ztjm`，`uci set` 可改，改后不被回滚**（conffile 保护，覆盖更新不动它）。

```sh
uci set ztjm.global.ip_client=172.10.10.243 && uci commit ztjm
```

### IP 固化与角色

| 配置项 | 默认值 | 说明 |
|---|---|---|
| `ip_master` | `172.10.10.241` | WDS 主端 IP |
| `ip_client` | `172.10.10.242` | WDS 客户端 IP |
| `ip_ap` | `172.10.10.241` | AP 模式 IP |
| `mask` | `255.255.252.0` | 掩码 `/22` |
| `gw` | `172.10.10.241` | 网关 |
| `extra_ip` | `172.10.10.254` | 附加管理 IP（别名，不抢主 IP；留空不挂） |

切 WDS 客户端前弹网段提示 + 30 秒未确认自动回滚；主机名带 MAC 后缀防重名。

### 无线 SSID / 密码

| 配置项 | 默认值 | 说明 |
|---|---|---|
| `ssid_5g` | `WDS_AP` | 5G WDS 组（R326） |
| `ssid_ap` / `ssid_24` | `AP` | AP 双频合一（同 SSID 同密，R326） |
| `key_5g` | `WDS123456` | WDS 组密码（R326） |
| `key_ap` / `key_24` | `12345678` | AP 双频密码（R326） |
| `ifname_5g` / `ifname_24` | 空 | 留空自动探测无线 iface 段名，探测不对才手填 |

WDS 关 2.4G 只走 5G 桥接；扫描加入支持锁定主端 BSSID / 信道 / 频点，SSID 按 802.11 的 32 字节上限。

### NTP、刷新与回滚

| 配置项 | 默认值 | 说明 |
|---|---|---|
| `ntp` / `ntp_client` | `172.10.10.254` | NTP 服务端（R326），不查公网 |
| `ntp_mode` | `client` | 客户端模式：关本机 NTP 服务端，所有角色写上游 |
| `time_format` | `24h` | 24 小时格式（顶栏时钟已按此显示） |
| `poll_interval` | `5` | 真值刷新秒数（3~60，非法值回默认 5），随同一次批量响应下发 |
| `rollback_sec` | `30` | 失联回滚秒数，`0` = 关闭 |

### R326 射频与 LED 出厂口径

| 配置项 | 默认值 | 说明 |
|---|---|---|
| `led_boot` | `green` | 开机绿灯口径声明（GPIO 执行属固件仓 LED 脚本） |
| `txpower` | `28` | 两频发射功率 dBm |
| `channel` | `auto` | 自动信道（删 uci channel，驱动自选） |
| `hwmode_5g` / `hwmode_24` | `11axa` / `11axg` | 只 AX 模式 |
| `htmode_5g` | `HE160` | 5G 160MHz；5.4 QSDK 支持情况需固件仓实测 |
| `htmode_24` | `HE40` | 2.4G 40MHz（兼容 20M 终端） |

WDS：2.4 关 / 5G 开；AP：双频开。`ztjm-role boot` 开机 force 回灌一次，不切角色、不起看门狗。完整清单见 `R326-配置清单.md`，两仓边界见 `firmware-integration/出厂配置口径-R326.md`。

### 开关（0 = 关）

| 配置项 | 默认值 | 说明 |
|---|---|---|
| `firewall` | `0` | 防火墙 |
| `dhcpd` | `0` | 本机 DHCP 服务端（含 DHCPv6/RA/NDP） |
| `ipv6` | `0` | IPv6 |
| `stp` | `1` | br-lan STP |
| `dhcp_snooping` | `1` | 无线 DHCP Snooping；`uci set ztjm.global.dhcp_snooping=0` 关闭 |
| `reload_network` | `1` | 切角色时重载网络 |

Snooping 另可用 `snooping_engine`（`auto|ebtables|nft|off`）、`trusted_ports`（空格分隔，空=自动）覆盖。

### 两端坐标（`config location`）

| 配置项 | 默认值 | 说明 |
|---|---|---|
| `latitude` / `longitude` / `altitude` | 空 | 本端坐标 |
| `peer_latitude` / `peer_longitude` / `peer_altitude` | 空 | 对端坐标 |

**留空 = 距离显示 `--`，严禁由 RSSI / 速率反推距离**；两端都填了才按 haversine 大圆距离算真值。

### 取数链路

`ztjm.js` 链式 `setTimeout` + inflight 闸 + 隐藏页停表，`/www/cgi-bin/ztjm-data` 一次返回
`wireless / self / peer / system / network / time / links / interfaces / routes / leases / traffic / w24 / log`
共 13 段 JSON；缺字段输出 `null` → 前端 `--`。三色条段边界、游标与 tone 由真实 RSSI 同源标定。

---

## 覆盖更新与自动更新

```sh
ztjm-update check     # 查最新 Release tag（清单校验：单包 sha256 + size 齐才动）
ztjm-update apply     # 下载对应格式的大包，校验后覆盖安装，清 LuCI 缓存
ztjm-update auto      # 有新版本才 apply
ztjm-update boot      # 开机一次轻量检查（init.d/ztjm-role 后台触发）
```

失败冷却 1 分钟、成功缓存 5 分钟；**不常驻、不建 cron、不写 uci 配置**。
彻底关闭自动更新：`touch /etc/ztjm/no-auto-update`。
更新不碰 `/etc/config/ztjm`、网络、wireless、IP、登录密码；也可直接下载最新 ipk/apk 手动覆盖装。

## 编译期接入：直接拉最新

主题仓每次发布上传固定名清单，永远指向最新 Release：

```
https://github.com/gggbin2026/AP-WDS-ZTJM/releases/latest/download/latest-release.json
```

内含 `tag`、`version`、`run_number`、**单包**在 `ipk`/`apk` 两组下的精确资产名、`sha256`、`size` 与 `latest_url`，
以及 `single_package=true`、`recommended`（大包名）、`signing`（签名/公钥信息）、`compat`（旧三命名→**同一个大包** URL）。
固件仓 CI **推荐一行只拉合包**（不会"只拉主题漏了配置"）：

```sh
curl -fsSL https://raw.githubusercontent.com/gggbin2026/AP-WDS-ZTJM/main/scripts/ztjm-latest-fetch.sh \
  -o /tmp/ztjm-latest-fetch.sh
ZTJM_FMT=ipk ZTJM_DEST=openwrt/ztjm-latest sh /tmp/ztjm-latest-fetch.sh
# 6.18 仓把 ZTJM_FMT 改成 apk；只要大包一个文件，sha256 校验通过才落地
```

旧固件仓若按 `v<VERSION>` 拼三个固定名拉包：R316 起版本号自动递增、旧拼法会拉不到最新，
请换成上面这一行，或用清单 `compat` 字段把三个旧名映射到**同一个大包**的 `/releases/latest/download/<真实名>`。

三路免疫（固定清单 → GitHub API → `main/VERSION`），逐包 sha256 校验，只拉不安装不解压；
已有 5.4 侧 `install-ztjm-pkgs.sh` 与 6.18 侧 `ztjm-fetch-apk.sh` 口径继续兼容。

## 一键清空重建

拿到 **`ZTZM-清空重建全包-*.zip`**（本轮交付，文档口径校准后的干净快照），想把一个已有工作区彻底刷成这份：

```sh
sh scripts/rebuild-from-package.sh --zip ZTZM-清空重建全包-*.zip              # 默认 dry-run，只列不删
sh scripts/rebuild-from-package.sh --zip ZTZM-清空重建全包-*.zip --apply --check
```

默认 **保留 `.git`**（分支/历史/远端不动），只清工作区文件；目标必须含 `.git` 或 `VERSION` 才允许清空；
zip 内路径穿越一律拒绝；`--check` 会跑 `sha256sum -c` 与 `scripts/local-check.sh`。
完整说明见 `清空重建说明.md`。

## 版本号与更新说明

**每次发布版本号都自动递增，不用手改**：`VERSION` 只是「主.次」基线（当前 `1.0`），
发布号 = `基线.${{ github.run_number }}`，由 `scripts/compute-version.sh` 在 CI 里算出。
`github.run_number` 每次运行必然比上一次大，所以 `v1.0.501` < `v1.0.502`，
看数字就能分清新旧；推 `v*` 标签只是触发器，不再决定版本号（避免重复推同一 tag 发同版本）。
手动调试可用 workflow_dispatch 的 `pkgver` 覆盖，留空即自动。

| 在哪看 | 内容 |
|---|---|
| **Release 下载页** | `RELEASE_NOTES.md` 由 `scripts/gen-release-notes.sh` 从 `修改日志.md` 最新一条 R 记录生成：**这次更新了啥**（人话要点）、本次真实产出的 6 个安装包及各自作用、装法 / 覆盖更新 / 编译期拉最新、逐包 sha256、真值口径与边界 |
| `latest-release.json`（固定名清单，schema 5） | `tag` / `version` / `run_number` / 大包精确文件名 / sha256 / size / `single_package` / `recommended` / `release_url` / `release_notes_url` |
| `修改日志.md` / `界面更新记录.md` | 完整历轮记录与界面更新归档 |

大包 `PKG_VERSION`、页面资产 `?v=` 缓存戳、`buildinfo.txt`、Release 标题与资产名全部跟随自动版本号
（**只改 SDK 副本，不改仓库 `VERSION`**，仓库内 16 页版本戳仍与基线一致）。
更新器 `ztjm-update` 通过 `/releases/latest` 的 `tag` 与本地标记比较，版本不同即覆盖安装。

## 编译与发布

**仓库提供编译的源码与流水线，SDK 由 CI 运行时下载**——这是 OpenWrt SDK 单包编译的标准分工，仓库不需要（也不应该）塞一份 SDK 进去。

| 谁来 | 提供什么 |
|---|---|
| 本仓库 | `VERSION`（版本号）、`.github/workflows/release.yml`（双矩阵流水线）、三份 `package/<包>/Makefile`（含 `Package/install` 段）、三份 `files/` 源码树、`scripts/build-packages.sh`（本地自检 + 出包引导） |
| GitHub Actions | `ubuntu-24.04` runner、宿主编译依赖、`downloads.openwrt.org` 上的官方 SDK（`rules.mk`、`include/package.mk`、`.config`、工具链）、`make`、发布令牌 |

**链路**：推 `v*` 标签或在 Actions 手动「编译并发布」→ `prepare` 读 `VERSION` 并探测可用 SDK → `build` 双矩阵并行（`5.4-ipk` 用 24.10 SDK 出 `.ipk`，`6.18-apk` 用 25.12 SDK 出 `.apk`）→ 把大包与作为源码的三包目录拷进 `$D/package/ztjm/`、按 `VERSION` 改 `PKG_VERSION`、**只**写 `CONFIG_PACKAGE_ztjm-suite=m` 并 `make defconfig` → `make package/ztjm/ztjm-suite/compile`（三级兜底）→ 收集产物时硬护栏校验「每格式恰好 1 个安装包」→ 收集产物与逐包 sha256/md5 → `release` 汇总发 Release 并生成 `latest-release.json` 固定清单。

```sh
# 本地没有 SDK 时：只做自检与口径核验（不出真包）
sh scripts/build-packages.sh
sh scripts/verify-build-chain.sh   # 编译链路接线逐项复核
sh scripts/verify-release-notes.sh # 自动版本号与下载页说明复核

# 本地已有对应 SDK 时（与 CI 同口径，只编一个大包）
make package/ztjm/ztjm-suite/compile V=s
```

三份 Makefile 只用 SDK 一定自带的 `$(TOPDIR)/rules.mk` 与 `$(INCLUDE_DIR)/package.mk`（R286 已弃用需 feeds 的 `luci.mk`），并显式定义空的 `Build/Configure` / `Build/Compile`；纯 shell/noarch 包不需要宿主机交叉编译器编译源码，SDK 只负责打包成 ipk/apk。

## 本地自检

```sh
sh scripts/local-check.sh       # 语法 / YAML / 按钮口径 / 双格式 / 数据链路 / 各轮复核
sh scripts/build-packages.sh    # 自检 + 出包引导
sh scripts/cleanup-logs.sh      # 清理历轮日志（默认 dry-run，--apply 才删）
sha256sum -c SHA256SUMS.txt     # 逐文件校验
```

---

## 文档导航

| 想看什么 | 看哪份 |
|---|---|
| **本仓是干嘛的 / 能干什么 / 配置 / 效果图** | 本页 `README.md` |
| **清空重建包怎么用 / 一键刷仓** | `清空重建说明.md` |
| **怎么编译 / 编译链路接线复核** | 本页「编译与发布」+ `scripts/verify-build-chain.sh` |
| **版本号怎么自动更新 / 下载页更新了啥** | 本页「版本号与更新说明」+ `scripts/gen-release-notes.sh` |
| **只装一个包 / 中文 / 签名 / 固件仓接线** | 本页「重要的事」+ `ztjm-suite/Makefile` + `scripts/sign-release.sh` |
| **哪些版本更新了什么（历轮记录）** | **`界面更新记录.md`** ← 更新日志已单独放这里 |
| 唯一总日志（逐轮交付全记录，只追加） | `修改日志.md` |
| 每次核验结论 | `核验报告.md` |
| 默认值 / uci 路径 / 按钮互进 / 编译与显示约束 | `配置清单.md` |
| 交付与自检标准 | `交付标准说明.md`、`修改原则.md` |
| 上游主题版本适配核验 | `上游主题版本适配核验-R311.md` |
| 逐文件清单与校验 | `全包内容清单.txt`、`SHA256SUMS.txt` |

## 目录

```
.github/workflows/release.yml    # 双 SDK 矩阵编译发布 + 固定名清单资产
docs/screenshots/               # 效果图（本页直接引用）
清空重建说明.md                 # 清空重建包用法与一键刷仓脚本说明
package/luci-theme-ap-wds-ztjm/  # 主题与三界面源码
package/ztjm-rpcd/               # 只读取数 CGI
package/ztjm-role/               # 切换引擎、配置、更新器、运行期适配、keep.d
resources-5.4/ resources-6.18/  # 按内核隔离的资源与两固件仓配置快照
scripts/                        # 自检 / 出包 / 复核 / 拉取 / 清理 / 版本号 / 发布说明
配置清单.md 界面更新记录.md 修改日志.md 核验报告.md 修改原则.md 交付标准说明.md 清空重建说明.md
```

---

## 口径与边界

- 界面数值全部实测，取不到 `--`；距离只按两端坐标算，禁用 RSSI 估距；速率只取协商速率
- 5.4 与 6.18 口径隔离：5.4 QSDK 11axa/HE80，6.18 主线 HE160；本包不写死无线速率口径
- **无线/有线满速、WDS 桥接稳定、内核内存与长期不死机由两个固件仓的驱动 / NSS / QSDK / 内核决定**；
  本仓大包 noarch 不带内核模块，只优化自身前端渲染与 CGI 开销，不对硬件吞吐做保证
- `wifi reload` 断链 1~2 分钟属 WDS 4addr 固有；二进制 ipk/apk 由 CI 出
- 仅做 UBNT 界面**风格参考**，不使用其商标 / 图标 / 配色；UBNT / UniFi 是 Ubiquiti Inc. 商标，
  本仓库与其无任何关联或授权。仅供研究与个人学习、自己编译固件使用，**不得用于商业活动**
