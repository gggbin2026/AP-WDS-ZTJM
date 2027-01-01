# AP-WDS-ZTJM · 仿 UBNT 风格 OpenWrt 主题界面（R405 分模式主题包）

> [!IMPORTANT]
> ## 🟢 现行架构（R405 起）：每内核三个模式主题包，配置全归固件仓
>
> - **主题仓只出「界面 + 系统后台界面」**：AP / WDS 主 / WDS 客各一套主题，每个内核各编一次 → **`ztjm-theme-ap`、`ztjm-theme-wds-master`、`ztjm-theme-wds-client` 共 3 个 `.ipk` + 3 个 `.apk`**。
> - **没有模式切换、没有角色转换、没有三合一合包**：每个模式界面只与「系统后台」互相进入，界面为只读展示；不做配置保存、不写 uci、不装切换引擎。
> - **中文词表随每个模式包**：界面文案本就中文硬编码，不依赖 `luci-i18n-base-zh-cn`，不需要另装中文包。
> - **「只出界面」≠ 零调用**：主题包仍带 `/cgi-bin/ztjm-data`（13 段只读取数）、`/cgi-bin/ztjm-entry`（包固化 302）、`ztjm.js` 取数引擎与能力探测；全部**跑在本机**读 `uci`/`iw`/`/proc`/`/sys`/`ip` 真值，不访问固件仓、不读固件镜像名。固件仓负责把驱动、`cgi_prefix`、`index_page`、插件、sysauth 固化在位，缺哪项对应字段显示 `--`。详见 `docs/R405-主题仓职责与取数调用边界.md`。
> - **后台是哪个（R410 拍板口径）**：**本页（ZTJM 系统后台）就是唯一的 OpenWrt 高级后台，整页仿 UBNT 界面**，六页签（含「高级设置」）即全部；**没有第二个后台、没有原生 LuCI 皮入口、不做模式切换**。`/cgi-bin/luci/` 在固件仓底座可达属事实陈述，但主题仓不再暴露该入口。5.4 WDS 主实机意见见 `firmware-integration/R409-5.4WDS主实机意见.md`（R410 覆盖声明在文首）。
> - **普通 OpenWrt 一次性安装（R408）**：装**一个**模式包 + `sh /tmp/ztjm-install-offline.sh /tmp/<模式包>` 一次成功（ipk 零参数零 clash、apk 自动预置信任锚+停源、装后自检 11 文件与 13 段取数），装完开 `http://<设备IP>/ztjm.html`；数值为本机真值、缺能力 `--`、不写 uci。现行口径见 `docs/R408-普通系统一次性安装口径.md`。
> - **刷机后接线（R407）**：包内 11 文件（2 个可执行 CGI）不含 `/etc/config`，配置文件与运行期命令依赖由固件仓补；8 项接线、命令依赖表、TTL 验收串与两仓补丁核验判据见 `firmware-integration/R407-刷机后接线与取数依赖核验表.md`。
> - **逐行核验（R413）**：三包 Makefile / 入口链 / 四界面 / 1643 行 JS / 807 行取数 CGI / 828 行 CSS 全链核完，修两个真问题——6.18 HttpOnly 已登录被误弹登录页（改由首拉 `system.authed` 判门禁）、网络页签接口/路由恒 `--`（CGI 补真值，低 fork）。报告 `docs/R413-刷机后主题与界面逐行核验报告.md`，第 122 项护栏每次自检真跑三模式×后台×登录态全链闭环。
> - **普通系统装即用（R413）**：参考猫主题（酷猫 / `luci-theme-kucat`）"装即用、少 fork"逻辑，逐行核验后三包**去掉 `DEPENDS:=+uci`、安装器不再因缺 uci 判死、CGI 收敛为一次采集一次命令快照**（桩测 uci 32→12、iwinfo 10→5、总 52→27，13 段真值一致）；零运行期包依赖、零挂服务、零 clash、`opkg install` 裸命令一次过。对照与逐行核验见 `docs/R413-猫主题工作逻辑对照与逐行核验.md`。
> - **参考仓库取经（R413）**：要的是看人家的**运行/显示/工作模式与安装逻辑、安装模式**，学接法，**不是改造厂里所有东西**；R412 问题保留挂起、不扩大。对照 CleanX / UniWRT Portal / UnTangled / netui / luci-app-network-modes / luci-app-wifimanager 的一手机理后确认：双安装模式、无 daemon、`PKGARCH:=all`、`--allow-untrusted`、一次请求且可见 tab 才刷、5s 且 3–60 可配、`SHA256SUMS` 与逐文件自检，我们现行同款甚至更轻；**不照搬主题注册/模式切换 API**。本轮唯一代码改动是 `window.focus` 即时重读（对标 netui「UCI never cached: re-read on window focus」），零新增定时器/周期。五条保证逐条验收见 `docs/R413-参考仓库机理对照与五条保证.md`。
> - **双内核交叉核验（R429）**：5.4 AP「SSID/40/160MHz 正常、信道/频点/功率/噪声/SNR 全 `--`」与 6.18 **同款真因** —— UCI radio 名（wifi0/wifi1、radio2/radio3）不是真实 VAP netdev（ath*/wlan*、phy0-ap0/phy1-ap0），旧取数直接喂 `iwinfo`/`iw dev` 故全空。两份 CGI 逐字同段新增 `radio_dev()` sysfs+iwinfo 真值映射（一次采集复用、缓存、取不到退回原名不编造），并同步 R428 ports 段与 `V24_if`。后台「设置一直没修好」定性：唯一后台 + 配置全归固件仓，`sysauth_http` 的 path 正好覆盖 LuCI admin 页，真因是能力探测全 404 时按钮隐藏且零说明 → 三份 admin.htm 加状态条如实分诊（命中写真实路径、未命中说明需 luci-app-opkg）。6.18 4 网口正常、5.4 单 conduit 走状态文件真值源，两形态互不拖累。第 138 项四形态桩 + 设置两形态真渲染。
> - **5.4 QSDK 网口只剩 1 个（R428）**：不是前端过滤、不是 R416 图标 bug —— `ztjm.js` 按 `network.ports` 全渲染无 up 过滤；根因是 5.4 QSDK（qca-ssdk/ess-switch）`br-lan/brif` 只有 `eth1` 一条 CPU conduit，四个用户口在交换芯片里不暴露 netdev，旧 CGI 只认 brif 成员 → 只报 1 口。主题仓新增**只读兼容真值源** `switch_ports_rows()`：仅单-conduit 形态时读固件仓按机型真值固化并刷新的 `/etc/ztjm/switch-ports.status`（name|operstate|speed_mbps|mac，最多 8 行），6.18 DSA 四口形态不受影响；**无该源时如实 1 口，绝不补假口/猜端口名/编造 link**。修好后配合 R416 两态 SVG 出 4 卡（1 绿插头 + 3 灰空座）。固件仓需按意见单固化并刷新状态文件（可用 `ssdk_sh`/`swconfig` 真值），附 TTL 定案串。第 137 项护栏四形态真桩 + 真渲染。
> - **包名与出包说明（R427）**：之前包名一直写「含381未提交」不是硬编码，是台账 `R381` 的 `uploaded` 没随实际上传推进 → 生成器按台账算出 `pending=[R381]`。用户已确认 R381 早已提交，现台账置已提交、**前轮未提交轮次为 0**，包名改「累计至R427前轮全已提交」；核验文案不再说"只含本轮改动"，明确**基线 R357 保守保留、包内仍是基线到现行全量累计（一次性覆盖）**。出包自动附一页 `先看我-上传说明.txt`（包含哪些 / 传哪些文件 / 传完推 v* / 两仓零改动），zip 内 `PATCH-INDEX.md` 仍是详细清单。第 136 项护栏。
> - **应急闭环（R426）**：按 R425 串改完，`radio2`/`radio3` 双双 `up=true`、`retry_setup_failed=false`，出了 `phy0-ap0`(AP_WIFI) / `phy1-ap0`(AP_5G) 两个真 AP —— **根因坐实，主题仓没有需要修的代码**（新段名假 uci 桩真跑 13 段仍正常、不写死段名）。三个易误读点：`ip a|grep wlan` 空不是没起（25.12 ifname 是 `phy*-ap0`）、UCI `txpower 28` 实测 24/25 dBm 是钳位真值、5G 密钥仍是 `WDS123456` 待固件仓按模式改。**好配置在 overlay，刷机即丢**，剩下全是固件仓编译期固化（只留两段带 path 的 wifi-device、分离 SSID/key/mode/wds、修 heal 第 17 行、收敛 nss-wifi 反复 reload netifd）。详见 `firmware-integration/R426-应急闭环与固件仓固化清单.md`。
> - **无线没启动 TTL 定案（R425）**：`logread` 反复 `netifd: radio0/radio1: wifi-scripts: Bug: PHY is undefined for device`、`wifi status` 里这两段 `up=false retry_setup_failed=true` —— 业务段 `radio0`(2g)/`radio1`(5g) **缺 `option path`**，而带 `path` 的 `radio2/3` 的 iface 全 `disabled=1`，所以谁都不出 VAP。dmesg 证明 ath11k/BDF/QMI/NSS 全起来了、无 caldata/QDSS 失败，**不是固件缺件、更不是主题包**。R424 说的「5G SSID 串 WDS-Z」仍是配置口径错但不是机制因，以本轮为准。意见单给 TTL 应急串（含回退）+ 固件仓五条根修；另揪出 `nss-wifi` 反复 reload netifd 与 `S97nwrt-wifi-heal` 中文裸命令两个固件侧卡顿/日志源。本轮主题仓只出意见/护栏/消歧，装机文件与编译链零改动。详见 `firmware-integration/R425-618AP-PHY未绑定定案与应急.md`。
> - **AP 无线没启动 / 编译链精简（R424）**：假 uci 桩真跑复现了截图——5G `radio1`/`WDS-Z`、2.4G `AP_WIFI`、频宽 160/40 全是真值，信道等 `--` 是 `iwinfo` 无真值。**2.4G「射频接口」显示 `wireless.@wifi-iface[1]` 只是 UCI 段名错配（已统一成 radio 名），不是无线不启动的原因**；主题包纯只读、不写 wireless。真线索是 **AP 固件的 5G SSID 串成了 WDS 主的 `WDS-Z`** → 固件仓按模式分离 `wifi-iface`、补 BDF/caldata、核 ath11k/wpad。编译链把「R417 探测→R419 覆盖」收敛成**缓存命中即跳过探测**的单链，删无效 HEAD 与误报，**硬断言一条没删**（954 行、YAML 与三组 SDK 实桩全过）。详见 `firmware-integration/R424-618AP无线未启动与编译链精简意见.md`。
> - **6.18 反复重登 / 无线没启动（R423）**：`sysauth_http` cookie 的 `path=/cgi-bin/luci/` 不覆盖取数 CGI `/cgi-bin/ztjm-data` → `system.authed=false` → 每轮 pull 弹登录页。主题仓已修门禁误判（登录成功写会话标记、不删不反复弹，不绕过 sysauth）；应急可 DevTools 把该 cookie 的 Path 改成 `/`，或手输 `/cgi-bin/luci/` 仅排障。固件仓可选把 cookie `path=` 放宽到 `/`。**无线没启动 100% 固件仓**：`wifi-iface` 段、BDF/caldata、ath11k/wpad、国家码，主题包不写 wireless。详见 `firmware-integration/R423-6.18会话回流与无线未启动意见.md`。
> - **真因锁定（R422）**：`$p$root` + `ubus_rpc_session` 全通后，问题落在主题仓 R379 的 `fetch(new FormData(f))` —— 默认 `multipart/form-data`，Lua LuCI dispatcher 的 `http.formvalue()` 读不到 `luci_username`/`luci_password` → 恒 403 → 前端恒显示「密码错误」。现改回与原生 submit 同款的 `application/x-www-form-urlencoded`，403 也正确归到密码错分支；提交目标、字段、成功跳转零改动。不刷机临时用：浏览器禁 JS 走原生表单登录。
> - **passwd 成功仍报密码错误（R421）**：`$1$` 是 busybox 默认支持的算法、`passwd` 明确 changed → `/etc/shadow` 链是好的，网页核的是另一份凭据。**第一嫌疑**：`/etc/config/rpcd` 的 `config login` 写成 `$1$<hash>` 而非 `$p$root`，改 shadow 无效；`cat /etc/config/rpcd` + `ubus call session login '{"username":"root","password":"admin"}'` 即可定案。其次是 `/cgi-bin/luci` 入口与设备时间/cookie。主题仓只把登录失败文案按 200 / ≥400 / 网络异常**分诊**（不再一律显示「密码错误」），提交目标与鉴权零改动，详见意见单六补。
> - **刷机后 admin 密码错误（R420）**：TTL 下**查不到明文密码**（`grep '^root:' /etc/shadow` 只显示 hash/状态）；临时用 `passwd` 重设（failsafe 则 `mount_root` + `passwd` + `reboot -f`），模式页免登录只读、系统后台仍走 sysauth。根修在固件仓：`files/etc/shadow` 固化被本仓 crypt() 支持的 admin hash、核 `rpcd`/`$p$root` 登录链。主题包零 shadow/passwd/鉴权写入、不提示改密，详见 `firmware-integration/R420-口令与sysauth登录链意见.md`。
> - **缓存优先选定 SDK（R419）**：#68 根修——prepare 的「退到 x86_64」是联合告警、实际 `sdk618` 仍被选中缓存里没有的 qualcommax SDK（HEAD 通过但 GET 下不动），导致 R418 缓存按 basename 找不到真值、官方回退全败。现以 `v1.0.33` 资产页已有 SDK 名为准直接选 x86/64（noarch 兼容），缓存页不可达才沿用 R417 探测；只改 prepare 与下载步文案，装机包源码零改动。
> - **自仓 SDK 缓存即传即用（R418）**：`v1.0.33` 已放两份 SDK，发布链改读 **Release 资产页自带 sha256 digest** 作校验真值——只传 tarball 即命中缓存、无需再补 `MANIFEST.sha256`，仍逐字节校验；官方回退超时收紧（900→240s、各 2 次），不再把 job 拖到 60min 上限取消。只改拉取器与下载步，装机包源码零改动。
> - **SDK 探测可达性（R417）**：发布链探测 SDK 时逐候选做 HEAD 可达性与体积校验，官方 25.12.6 新增但下不动的 qualcommax SDK 自动跳过、退 x86/64 兜底（noarch 主题包兼容）；只改 `.github/workflows/release.yml`，装机包源码零改动。
> - **网口两态图标（R416）**：网口卡按 `operstate` 真值显示内联 SVG——已插线为水晶头 + 网线引出（绿），未插线为空网口座（灰），参考经典 RJ45 线描造型；零外部图片、零新增文件/请求/定时器。现行三模式效果图见 `docs/screenshots/README.md`。
> - **UniWRT 直读核验（R415）**：按用户贴回的 UniWRT Portal 一手 README 逐条核过，薄壳/零外部请求/主题记忆/版本化资源同款；补齐 `--status`/`--dry-run` 只读诊断与装完一次硬刷新提示，版本化资源升为硬实桩护栏。**不照搬** standalone 安装、配置层、ubus/rpcd ACL 与 LuCI 主题注册。详见 `docs/R415-UniWRT直读核验与零越界补齐.md`；装机包 11 文件零改动。
> - **界面轻薄（R414）**：参考 UniFiOS 风 UniWRT/CleanX 与轻量 SPA 的「薄壳」机理，现行 CSS 换纯色底 + 细边 + 极淡阴影 + 紧凑间距，撤掉两层大径向渐变与 hover 位移、补 `contain` 隔离；三包后台顶栏说明条归位到主内容信息条（不再压 logo）。零新增请求/定时器/外部资源，文字对比度口径不破。现行效果图见 `docs/screenshots/README.md`（R416 三模式带网口图标 + R415 上一版 + R414 四界面），说明见 `docs/R414-UniFiOS轻薄优化与四界面效果图.md`。
> - **精简 / 有线无线 / 桥接 / 满速（R412）**：主题仓侧已修完卡顿源，主题包每模式 11 文件 ≈230KB、零配置层零引擎，没有可再精简项；**精简优化包、有线无线都能用、桥接稳定、无线满速全归固件仓**（编译期选包、`/etc/config/wireless`、BDF/caldata、WDS 4addr/STP、iperf3 与测速端点）。别裁清单 / 可减清单 / 验收串 / 判定分界见 `firmware-integration/R412-精简优化与有线无线桥接满速意见.md`。测速能力缺口也已写明：R405 起主题包不装 iperf3、不起服务端，缺能力时界面明确提示归固件仓。
> - **卡顿归因（R411）**：主题仓侧 R410 已修双 1s 定时器与双页签接线，R411 把文件传输能力探测改到首拉取数收尾后触发（不再抢 uhttpd 连接）、单条超时 2500→1200ms；慢 CGI 桩下首屏真值出场 1716ms → **396ms**。刷 R410/R411 之前的包请先拉新包重编；拉新包后仍卡，按 `firmware-integration/R411-卡顿归因与固件仓意见.md` 核固件仓的 LuCI CGI / `ztjm-data` 命令依赖 / uhttpd / 整机资源（F12 Network + Console 判定分界在文内）。
> - **编号口径（R410 消歧）**：包版本/Release 是流水线自动递增的 `v1.0.x`（比数字判新旧）；`R4xx` 是主题仓修复补记轮次（现行补记到 **R429**，累计补丁标签「累计至R429」随之走；R410 为该消歧首次落地时的时点陈述），**不是 406、也不是包版本**；6.18 仓「R406 六段式」是固件镜像文件名轮次。三套互不套用，拉包只认 `latest-release.json` 里的精确资产名。
> - **命名域互不套用（R406）**：固件镜像按 6.18 仓六段式 `<机型>-<内核>-<AP|W-Z|W-K>-<版本>-<时间>-<UBOOT|SYS>.<ubi|bin>` 命名；主题包**仍是 `ztjm-theme-*` 的 `.ipk`/`.apk` 包名**，不随机型、不随用途分叉。`AP`/`W-Z`/`W-K` 只作跨仓模式标签，拉包一律走 `latest-release.json` 的 `compat.MODE`。逐条处置见 `firmware-integration/R406-六段式命名建议-主题仓逐条处置.md`。
> - **主题包不打包配置**：不含 `/etc/config`、不含 uci-defaults / init.d / hotplug / 插件策略 / postinst 收敛，只保留静态页面、只读取数 CGI、包固化根入口与中文词表。**R413 起零运行期包依赖**（参考猫主题装即用，不挂依赖服务；`uci`/`iw`/`iwinfo` 全走能力探测，缺则读数 `--`）。
> - **一切配置由固件仓出厂固化**：IP、无线（国家码/频宽/信道）、时区、主机名、口令 `/etc/shadow`、插件、`uhttpd.main.index_page=ztjm.html` 全部归固件仓。固件仓**每机型出三份固件**（WDS 主 / 客 / AP），各自只拉对应模式主题包。
> - **历史归档**：`ztjm-suite` 合包、`ztjm-role` 切换引擎、旧三包与中文包仍留在仓库作追溯源码，**不再选中、不编译、不产出**。本文件下方 R1~R404 轮次说明与旧章节均为历史归档口径，不要照其等模式切换、配置保存或合一包。
> - 现行口径总纲见 `docs/三包分模式架构-现行口径.md`；两固件仓对接意见见 `firmware-integration/R405-分模式三包对接意见.md`。

> [!NOTE]
> 🗄 **以下 R1~R404 轮次说明为历史归档口径**（单包 + 切换引擎架构），现行一律以上方 R405 现行架构为准。
>
> ## 🟢 R404（历史归档）：6.18 刷机后无无线 / 主机名全 0 的根修（主题仓），密码归 6.18 仓
> - **日志实证**：双 ath11k radio 与 NSS 都 probe 成功、`br-lan 172.10.10.241/22` 正常，但 `ip a` 无 `wlan*`、主机名 `AP-000000000000`；AP 界面已在，输 `admin` 提示密码错误。
> - **主题仓真因**：`wifi_ensure_config()` 只在 `boot`（uci-defaults/S96 早期）跑，那时 ath11k phy 尚未就绪（实机 32~36s 才 probe）→ `wifi config` 生成不了 radio 段；netifd 之后不自补，VAP 永不创建。而 `init.d` 的 `sleep 20; refresh` 与 hotplug 恰在驱动就绪之后，**却没有无线落地自检**。
> - **修法**：新增 `wireless_landing_check()` 挂在 `refresh` 链（复用既有触发点）：幂等 `wifi_ensure_config` 补 radio/device → 仅当「配置齐、iface 未禁用、无 `wlan*`/`phyN-apM`」时 `wifi up` 一次并落可验收日志；只挂 refresh 不挂 boot，不与 apply 的 network reload 叠加。`hostname_landing_fix()` 在就绪后把 `AP-000000000000` 按 `eth1`(6.18 DSA CPU conduit) 真值重算，用户自定义名与 WDS 角色不动；`mac_id()` 补 eth1/gmac0/lan* 来源。
> - **密码 admin 错误归 6.18 仓**：主题包不碰 `/etc/shadow`（`30_ztjm-role` 只 touch 提示标记），hash 是编译期决定的；修复意见见 `firmware-integration/R404-6.18固件仓修复意见.md`。
> - 第 112 项护栏：五形态无线落地 + 四形态主机名 + 归属边界 + 零新增定时器，18 项全过。
> - **动作**：只传 R404 唯一累计包 → 推 `v*` → 两仓拉新包重编；两仓文件零改动。

> [!NOTE]
> ## 🟢 R403 本轮：5.4 文件传输入口补候选（采纳 5.4 仓建议）
> - **采纳的建议属实**：`ZTJM_FILETRANSFER_PATHS` 原 3 条全是 `luci-app-filetransfer` 路径；仓内固化 5.4 快照 `.config.vs010` 实证 `CONFIG_PACKAGE_luci-app-opkg=y`、`luci-app-filetransfer` 与 `luci-app-filebrowser` 均 `is not set` → `bindFileTransfer()` 在 5.4 三条全 404，R395 加的「文件传输」入口永不显示。
> - **修法**：三份 JS 候选末尾补第 4 条 `/cgi-bin/luci/admin/system/package-manager`（`luci-app-opkg` 软件管理页自带上传软件包）。放末尾：6.18 命中第 1 条即停、零额外请求；5.4 前三条 404 后由第 4 条兜住，命中后 JS 把入口 href 改写成实际可用路径。
> - **不需要下载任何包到仓库**：5.4 仓本来就有 `luci-app-opkg=y`；缺的是主题仓探测清单，不是固件仓选包。主题仓 R413 起零运行期包依赖、不动固件仓 `.config`。
> - 4 份 admin 页 title 与「高级设置」页签说明同步成「文件传输页或软件包管理页」两种命中形态；第 103 项护栏候选清单由 3 条改 4 条，并新增 5.4 快照真值断言与「前三条 404、第 4 条 200」node 实桩。
> - **动作**：只传 R403 唯一累计包 → 推 `v*` → 两仓拉新包重编；两仓文件零改动。

> [!NOTE]
> ## 🟢 R402 本轮：系统后台与高级后台合一，少一个界面、好设置好维护
> - **按你拍板的原则**：把「系统后台」和「高级后台」合成**一个系统后台**，不再有第二个并列界面。AP 页、WDS 页顶栏只留**一个「系统后台」入口**（title 写明已合并），删掉并列的「高级后台」链接；前台不再散出 `/cgi-bin/luci`。
> - **系统后台内加「切换模式」页签**：原侧栏 AP/WDS 主/WDS 客三键与「确认连接正常」整组搬进 `data-pane="mode"`，配真实提示（WDS 客 IP 变 `.242`、AP 需局域网 DHCP、切完自动保存并重启一次生效）。
> - **系统后台内加「高级设置」页签**：OpenWrt 系统界面（LuCI，固件仓原生皮）入口「打开高级设置」+ R395 的文件传输入口都收进 `data-pane="adv"`。原生皮仍不归一、不重复造界面。
> - **改动面极小**：12 份页面副本同步；3 份 JS / 3 份 CSS **零改** —— `wireTabsAndConfig()` 本来就是 `[data-tab]`/`[data-pane]` 通用接线，新页签自动生效；零新增定时器、零新增请求、零新增常驻。两仓文件零改动（6.18 主件 sha 沿用 R396 现行值，5.4 零脚本覆盖）。
> - 第 111 项护栏：12 页单一入口 / 双页签收拢 / `data-tab` 与 `data-pane` 九页签一一配对 / node 真跑页签回调（点切换模式只亮 mode、点高级设置只亮 adv、不误触发配置加载），17 项全过。
> - **动作**：只传 R402 唯一累计包 → 推 `v*` → 两仓拉新包重编。

> [!NOTE]
> ## 🟢 R401 本轮修复（#59 日志实证：missing separator 真因，一次性收口）
> - **这次日志终于给出真实 make 报错**：`Makefile:153: *** missing separator.  Stop.`（556 行），三级编译全撞同一行。R400 让错误可见的机制生效了，所以能精确收口，不再"换着失败"。
> - **逐行机理**：153 行是 `$(eval $(call BuildPackage,ztjm-suite))`，报错行号归属 eval 展开产物；用真实 24.10 `include/package-pack.mk` 在本地复现证实，第 212 行 `	$(call Package/$(1)/install,$$(IDIR_$(1)))` 展开时 `Package/<包>/install` 的每一行都成为 recipe 的一部分，**必须 TAB 开头**。真凶是**合包 Makefile 第 108 行**（R396 新增 `ztjm-install-settle.sh` 装机项时漏了 TAB）顶格写成 `$(INSTALL_BIN) ./files/...`，展开成 `install -m0755 ...` 裸文本行 → `missing separator`。#57/#58 都没进编译步，所以这个错误一直藏着。
> - **唯一真修**：第 108 行补 TAB。本地用真实 `package-pack.mk` 桩验证：补 TAB 后不再报 separator（只报桩环境缺 include 文件）；补之前必报。全仓 5 份 Makefile 的 `/install` 块逐行扫过，**只有这一处**，postinst/prerm 脚本文本顶格是正常形态不误伤。
> - **防再犯**：新增 `scripts/check-makefile-tabs.py` 纯静态预检（零 make 调用、零副作用），`release.yml` 准备步真调用；缺 TAB 会在编译前点名文件:行号，不会再等到 `missing separator`。
> - 第 109 项护栏：预检脚本三形态 + 「模拟 `$(call)` 展开」双实桩真跑（修复前出现顶格裸文本行、修复后零裸文本行）。
> - **前窗合仓验收**：本轮**不再改任何流水线/源码逻辑**，只把最终态再合一遍并固化门禁。新增第 110 项护栏 `verify-r401-preflight-e2e.sh`：造「合仓后」模拟 SDK 树 → 跑准备步三段静态预检（缩进 / 40 条装机源 / R400 静态三查）→ 跑编译步「机理等价桩」正反双验（合仓后 Makefile 正常展开 75 行装机命令零 separator；人为还原漏 TAB 形态精确复现 `Makefile:153`）。以后每轮上传前自动跑，同类问题出不了门 —— 越学越好，不是越修越坏。
> - **动作**：只传 R401 唯一累计包 → 推 `v*` 重跑；两仓文件零改动。这次编译链的确定性阻塞已清完。

> [!NOTE]
> ## 🟢 R400 本轮修复（#58 日志实证：R399 自伤断言根修）
> - **认账**：#58 不是编译失败，是**「准备包源码」步**被 R399 自己新加的 `make -n` 断言判红（日志 298 `Error: R399 编译目标仍不存在`），编译步根本没进。日志 325~331 实证：OpenWrt 顶层 toplevel.mk 的 `cmd()` 含递归 make，**GNU `make -n` 对这类行会真执行编译**，且 `cmd` 内 `>/dev/null 2>&1` 把日志吞掉，只剩 `ERROR: ... failed to build.`；于是"目标未生成"是误判。日志 258~263 证明 `tmp/.packagedeps` 本来完好（含 5 条 ztjm 路径），R399 误判后 `rm -f` 删掉它、`make defconfig` 又不重建 → 日志 336「(未生成)」→ 二次判红。
> - **根修**：删掉 `make -n` 断言与删 metadata 动作，换成**纯静态三查**（`.config` 选中合包 / `.packagedeps` 含 `ztjm/ztjm-suite` / 合包 Makefile 在）——三者齐 subdir.mk 必生成目标，零 make 调用零副作用；唯一兜底是真跑 `make prereq` 重建 metadata、不删文件。
> - **顺带对齐单包口径**：#58 日志 253~257 显示 defconfig 把 5 个 ztjm 包全设成 `=m`（还平添 4 个 `uci does not exist` 依赖警告），现 defconfig 后显式关掉其余 4 个，只留合包。
> - **让 #57 真实报错必露**：编译函数原顺序前两级都走 `cmd()` 吞日志，单线程重试等于白跑。改为 ① 路径目标并行（#56 成功过的产出主路径）② **直接进包目录** `V=s -j1`（日志全留）③ 单线程路径目标兜底；失败时首个真实错误行 `::error::` 直出 + 该级末尾 80 行原样回显。
> - 第 108 项护栏：静态三查四形态、prereq 兜底、编译顺序与错误可见性共三个实桩真跑。
> - **动作**：只传 R400 唯一累计包 → 推 `v*` 重跑；两仓文件零改动。若再失败，Annotations 必然给出 make 首错行，贴来即可一次收口。

> [!NOTE]
> ## 🟢 R399 本轮修复（Actions #57 编译失败收口）
> - **查证**：#57 页面只给 2 个 `exit 1` 与 9 条 warning，日志需仓库管理员权限；通过 API 拿到 step 结论：两个 job 的「下载并解压 SDK」「准备包源码」均成功，**失败都在「编译」步**，且三条 warning 正是 `首次失败 → 单线程重试 → 直接进包目录兜底` 的三级全败形态。9a3d466 是 R397+R398 纯文本改动（编译期只拷贝、不加删文件），release.yml 自 #56 成功以来只改过发布侧断言，故根因落在 **SDK 运行状态 / metadata / 编译目标生成**，不是界面内容本身。
> - **逐段根修**：SDK 下载步加完整性预检；准备步加合包装机映射源逐项预检、修 `A&&B||C&&D||true` 左结合 bug、defconfig 后强制回写 `CONFIG_PACKAGE_ztjm-suite=m` 与 `CONFIG_USE_APK`、加 `make -n` 编译目标 dry-run 断言与 `tmp/.packagedeps` 重建兜底；编译步把**首个错误行写成 `::error::`** 并回显末尾 80 行，下次 Annotations 直接看原因，不用登录管理员。
> - **SDK 来源**：自仓缓存认可 v1.0.33 已有的 `SHA256SUMS.txt` 校验真值（旧逻辑只认 `MANIFEST.sha256`/同名 `.sha256`，导致每次都回退 403 的官方源）。
> - 第 107 项护栏：三实桩真跑（defconfig 洗掉选中项→回写 / SHA256SUMS.txt 命中与坏清单负例 / 源预检齐与缺一负例）+ 全链静态断言。
> - **动作**：只传 R399 唯一累计包 → 推 `v*` 重跑；两仓文件零改动。

> [!NOTE]
> ## 🟢 R398 本轮介绍（逐行逐句核验后的界面 / 显示 / 配置 / 代码优化）
> - **逐行核验**：12 份界面副本 + 现行登录页 + 828 行 CSS + 3 份 1600 行 JS + 引擎 / 取数 / Makefile / 发版链全过一遍。CSS 的深浅变量、玻璃态、`prefers-reduced-motion` 三处、对比度口径都已成熟，**不动结构**；缓存戳 `?v=1.0.1` 是基线形态，由 `release.yml` R316 编译时跟随自动版本号改写，也**不是缺口**。真正该修的四组见下。
> - **逐句文案（显示效果）**：12 页「高级后台」title 还写着 R392 的「· ZTJM 皮肤」，与 R395 双零归一（两仓保留固件仓原生皮）冲突 → 统一改「固件仓原生皮」；4 份 admin 分工说明去掉 `R392 ` 前缀与「套同一套 ZTJM 皮肤」过期说法；文件传输、同步浏览器时间两个 `title` 里的 R395/R393 内部编号清掉，悬停不再露开发轮次。
> - **显示效果**：13 份页面补 `meta theme-color` + 内联 SVG favicon（data URI，零新增文件零请求），`wireTheme` 深浅切换同步地址栏配色（只改属性、零重绘）；深浅变量、reduced-motion、焦点样式沿用。
> - **配置可改可存**：R393 落的 `country CN` / `timezone Asia/Shanghai` 此前**不在 CFG_KEYS、也不在配置页**，后台看得见生效却改不了。本轮纳入白名单并在 4 份后台配置页加两行（14→16 项），`cfg_validate` 加格式校验（国家码 2 位大写、时区 Area/City）；默认值与 `gv` 用户值优先口径不变。
> - **代码兼容 / 低占用**：R397 的 `pgrep -x iperf3` 在部分 busybox 无 `-x` → 改 `pidof` 通用真值、无 pidof 才回落 pgrep；幂等短路前移（标记存活即零 fork 返回，再判监听），hotplug 每次 refresh 近零开销。
> - 第 106 项护栏：`cfg_validate` 实桩真跑国家码/时区正负数例 + 上述四组全覆盖 + 全仓不变量（唯一 1s 心跳 / sigCache / +uci / 主件 sha / 缓存戳基线）。

> [!NOTE]
> ## 🟢 R397 本轮修复介绍（WDS 点测速即出真值 · 三仓互核）
> - **测速不用再设置**：前端「测速」按钮 / ubus `ztjm.speed` / CGI `speed` / 引擎 `speed_once` / ACL / 目标 IP 自动取对端全在位，唯一缺的是**对端 `iperf3 -s` 没起**（两固件只装了二进制）。本轮引擎新增 `ensure_iperf3_server()`：仅 WDS 主/客角色开机与切角色时幂等起一次 `iperf3 -s -D`，AP 角色不占用且只收自己起的（带 pid 标记，不误杀用户进程）；空闲近零 CPU、单进程小内存，零定时器零轮询。**WDS 主或客点一下测速就出实际无线桥接 Mbps**。
> - **三仓互核**：只改主题仓；5.4 / 6.18 仓本轮**无需改任何文件**，给修复意见（核 `iperf3=y`、别裁 uhttpd/rpcd/luci-base、6.18 主件 sha 与 ci-gate 锚点自洽、保留原生皮等），推 `v*` 重编拉新包即可。
> - 第 105 项护栏：假 iperf3/netstat/pgrep 桩真跑服务端四形态（WDS 起 / 已监听零动作 / AP 回收 / 缺二进制静默）+ 测速全链路 + 三仓不变量。

> [!NOTE]
> ## 🟢 R396 本轮修复介绍（普通系统一装就成 · 编入固件不误判）
> - **揪出 R393 遗留的真编译缺口**：去掉包体 `/www/index.html`（解决普通系统 opkg/apk clash）后，两仓接线主件把「从模板补写 files/www/index.html」放在了 **34 项映射检查之后** → 真实 CI 拉新包解包进 `files/` 时清单先判「缺 www/index.html」拒编。本轮把补写**前移到检查之前**，并让装配树实桩 MAP 对齐真实包体（不再自带该页），两路径同真值。
> - **普通已开机系统直接安装**：opkg 的 postinst 会收敛；个别 apk 环境未挂 `.post-install`、又不走一键安装器时，包体不再带入口页就会「装上了却看不到主题」。新增随包 `ztjm-install-settle.sh` 装后契约自检，复用**既有零常驻触发点**（根入口 CGI、hotplug 接口事件）：只在契约不齐时补跑一次收敛，成功后落标记，之后只读一个文件即返回。零定时器、零常驻、零新增请求。
> - **简便口径不变**：LuCI 软件包管理器点一下上传即装（零参数零预置）；一键安装器仍是唯一照抄命令；装完不用重启、不用敲一串命令。R413 起三模式包零运行期包依赖（合包时代 `+uci` 为归档口径）。
> - **两条路径统一**：① 固件仓拉 `/releases/latest` 解包进 `openwrt/files/`；② 普通系统直接上传 `.ipk`/`.apk`。落到同一组装机文件，配置、设置、中文、三套界面、取数、角色切换一致生效。
> - 第 104 项护栏：假 uci + 假 postinst 桩真跑自检四形态（不齐→补一次 / 幂等零动作 / 契约齐只补标记 / 入口缺失静默让位）+ 主件补写前置 + MAP 一致。

> [!NOTE]
> ## 🟢 R395 本轮修复介绍（文件传输显示出来 / 两内核丝滑）
> - **两仓装了文件传输插件却看不到**：三处都在主题仓 —— ① ZTJM 系统后台从没有这个入口；② 5.4 把 `mediaurlbase` 强归一到 `ztjm` 皮，而随包 `header.htm` 是 R374「纯 HTML 最小模板」，不渲染 LuCI 菜单树也不引 dispatcher JS，把高级后台里固件仓装的插件菜单连带藏了；③ `boot()` 是裸串行，前面任一段抛错后面所有按钮接线全不挂，表现为「按钮很多但点不开 / 像卡死」。R394 已让 6.18 零归一，本轮补齐 5.4。
> - **修法**：4 份 admin 页加「文件传输」入口（默认隐藏），3 份 JS 用 `bindFileTransfer()` 在 `DOMContentLoaded` 串行探测 3 条候选路径一次、命中才显示，不硬编造插件、零轮询零定时器；`mediaurlbase` 归一加第二道「完整模板标记」判定，当前最小模板不带标记 → **两内核一律保留固件仓原生皮**，LuCI 菜单与插件正常显示可点；`boot()` 十段 `safeStep` 分段容错，任一段异常后续按钮照常挂上。
> - **丝滑低占用口径不变**：全页唯一 1s 主心跳、链式 `setTimeout` 拉取 3~60s 可配、`inflight` 闸、隐藏页停表、4s 超时、签名不变不重建 DOM；本轮零新增定时器、零新增常驻、零新增请求周期。
> - 第 103 项护栏：node 实桩真跑能力探测命中/全失败两形态 + boot 分段 + 双零归一 + 全部性能不变量。

> [!NOTE]
> ## 🟢 R394 本轮修复介绍（6.18 实机：菜单点不开 / 无线 VAP 不创建）
> - **高级后台「总览/网络」按钮点不开**：R392 把 `mediaurlbase` 归一到 `/luci-static/ztjm` 只对 5.4 Lua LuCI 成立（随包有 `header.htm`）；6.18 是 25.12+ ucode LuCI，主题契约是 `themes/<名>/header.ut`，强归一会让 dispatcher 找不到模板、LuCI 原生菜单渲染出来却点不开。现按 `/usr/lib/lua/luci/dispatcher.lua` 真值判定：**6.18 保留固件仓原生皮、零归一**，高级后台按既定定义就是 OpenWrt 系统界面，ZTJM 界面走独立入口。
> - **刷完 `ip a` 无 `wlan*`**：无 radio 段时 `detect_wifi()` 兜底造出「无 `device` 的 wifi-iface」残段，`radio_enable_of()` 读不到 device、`wifi up` 建不出 VAP。现三模式共用 `wifi_ensure_config()`：无 radio 段真跑系统自带 `wifi config`，wifi-iface 缺 device 按 radio 真值补齐，幂等、不编驱动不供 BDF。
> - **归 6.18 固件仓**：默认密码 admin 提示错误（shadow 编译期）、文件传输插件（编译期选包）、ath11k BDF/caldata 与 ucode LuCI 资源；主题包分别只 touch 提示标记、唯一 `DEPENDS:=+uci`、零驱动文件。
> - 第 102 项护栏真跑 `wifi config` 三形态与 6.18 零归一形态；AP 界面唯一 1s 心跳 / inflight 闸 / 隐藏页停表口径不变。

> [!NOTE]
> ## 🟢 R393 本轮修复介绍（一装就成 · CN · 上海时区 · 时间不回弹）
> - **系统后台里装包不再报错**：合包不再把 `/www/index.html` 打进 ipk/apk（它归 `luci-base`），LuCI 软件包管理器点一下上传、零参数零预置直接装成；页面由随包模板 + 33/34/postinst/引擎「只补缺」自愈铺，编译进固件的形态由接线主件解包后从模板补写，34 项映射不破。原 `ztjm-force-overwrite.conf` 建议作废。
> - **无线国家代码 = 中国（CN）**：按 iface 找物理 radio 归一，AP / WDS 主客三模式共用，不写死 radio0/radio1。
> - **时区 = 上海**：`zonename=Asia/Shanghai` + `timezone=CST-8`，LuCI 系统属性同款真值，仅当值不是目标才写。
> - **同步浏览器时间不再变回路由器时间**：系统后台新增「同步浏览器时间」，CGI 真正 `date -s` 写入设备 + 落标记 + 停 sysntpd，引擎本开机周期不再重下发 NTP，前端 5s 轮询也不再用设备 epoch 覆盖显示。`.254` 只作 NTP 服务端口径不变。
> - **AP 模式主机名 = AP+MAC**（多台不重名），WDS 主/客仍按 5.4.213 备份真值 `WDS-Z`/`WDS-K`。
> - 第 101 项护栏：假 opkg 桩真跑零参数安装、国家码/时区/时间/主机名逐项可复验，5.4 与 6.18 资源树同款。

> [!NOTE]
> ## 🟢 R392 本轮修复介绍（高级后台皮 + 两个后台讲清）
> - **这轮 5.4 实机其实全落地了**：`br-lan 172.10.10.241/22`、双频 `wlan0+wlan1` 进桥、IP/无线/收敛链全通，之前"没界面"翻篇。
> - **高级后台是 OpenWrt 原始皮**：根因是 `luci.main.mediaurlbase` 留在 `bootstrap`/`argon`，R374 随包的 ZTJM 模板没被选中。现由 34 脚本**唯一写者**幂等归一到 `/luci-static/ztjm` 并清 LuCI 缓存，引擎有同口径兜底；高级后台仍是 OpenWrt 系统界面（LuCI），但**皮换成 ZTJM**，固件仓零动作。
> - **两个后台不重复**：「系统后台」= ZTJM 的 admin 页（模式切换/配置修改与保存）；「高级后台」= OpenWrt 系统界面（原生高级设置，同一套皮）。6 份页面副本的按钮说明与两份 admin 页分工说明都写清了，不是两套重复界面。
> - 第 100 项护栏真跑三形态（bootstrap / argon → 归一、已是 ztjm → 零动作），唯一写者与不重复口径可复验。

> [!NOTE]
> ## 🟢 R391 本轮修复介绍（刷完没界面 → 一次定死）
> - **不再叠第五层自愈**：包内已有 33/34/postinst/引擎四层同口径兜底。刷完"没主题界面"剩下的断点在**编译接线层**（包没解进 `files/` / 被旧接线覆盖）与**裁包层**（uhttpd/luci-base 被一起卸了），主题仓再出多少包都补不回。
> - 新增随包 `/usr/sbin/ztjm-fix-ui`：TTL 跑一次，**逐层打印 6 个断点真值**，主题包职责内的当场幂等修好（入口页被普通 LuCI 页覆盖、CGI 执行位、index_page/cgi_prefix、S96 收敛链），归固件仓的明确标 `[固件仓]` 并给出该查哪条编译日志。一次输出就能定死，不用再来回贴。
> - 顺带把最常见的假故障写进结论：本机不发 DHCP，电脑要手动设 `172.10.10.100 / 255.255.252.0` 才能打开 `http://172.10.10.241`。
> - 第 99 项护栏真跑四形态（全齐 / 入口页被覆盖 / 包没进 files/ / uhttpd 被裁），定性准确、不越界。

> [!NOTE]
> ## 🟢 R390 本轮勘误：5.4 仓没有 `nwrt/` 目录，别往那儿放文件
> - **R349 早就钉死**：5.4 仓已推倒重建，现行树是 .github/workflows 下的 build.yml + tools/ + config/ + assets/，**没有 `nwrt/` 目录**，接入靠 build.yml 第 125 行调用 `fetch-ztjm-clean.sh`（5.4 仓自维护，位于 tools/ 下）；主题仓对 5.4 **零脚本覆盖**。
> - **R384~R389 我把仓内归档副本当成交付件了**：`firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh` 按 R349 口径**仅作仓内装配树实桩/历史归档**，不进接线补丁、不覆盖任何固件仓。第 97 项护栏拿它做同构实桩是合规的，但"5.4 仓需同步这个主件"是错的，已全部勘误。
> - **唯一需要同步主件的是 6.18 仓**：nwrt/scripts/ci 目录下的 `ztjm-install-suite.sh`（+ `ztjm-fetch-apk.sh`），并同步 `ci-gate.sh` 6 处 sha 锚点、重算 `CHECKSUMS.sha256`；5.4 侧**不用动任何脚本**，拉 `/releases/latest` 重编即可。
> - R389 端到端实证结论仍成立：包体 → 两仓同构实桩 → 装后使用链全过；只是"两仓主件"应读作"6.18 真实主件 + 5.4 归档实桩"。第 98 项护栏防此类口径回潮。

> [!NOTE]
> ## 🟢 R389 本轮修复介绍（两仓编译链端到端实证 · 口径已按 R390 勘误）
> - 真跑：合包 Makefile install 段 → 真实 ipk/apk（162 KiB）→ 两份主件副本的包体断言/解包/34 项硬断言 MISS=0 → 装后使用链全过。
> - 5.4 归档副本对齐 R348 A/B/C（实桩不再打印假 ❌）；**该副本不交付给任何固件仓**。
> - 第 97 项护栏可复跑；真实接线路径与动作见 `firmware-integration/README.md`「唯一真值」段。

> [!NOTE]
> ## 🟢 R388 本轮修复介绍（包体完整性门禁）
> - **16 KB 不是安装包本体**：正常单包 130~150 KB / 41 个纯文本装机文件；包内 0 图片 0 字体，中文是 UTF-8 文本、图标走 CSS，所以"小"是正常的，但 16 KB 是**空壳/半包或别的小文件**。
> - 发布链补下限：低于 48 KiB 拒发版、缺包由 warning 升 error、强制 sha256 齐全；第 96 项护栏实测装机树体积与中文资源。**装机文件一字未动**，只补门禁，界面/配置照旧。

> [!NOTE]
> ## 🟢 R387 本轮修复介绍（`.254` 只作 NTP 服务端）
> - **你说得对：`.254` 就是 NTP 服务器 IP**（备份 `timeserver.ntp` 真值，R335 已拍板）。之前"又冒出一个 254"，是主题仓把它复用了 `extra_ip` 附加管理别名，引擎会把 `.254` 挂到本机 lan 上 —— 本机占 `.254` 又同时把 NTP 客户端指向 `.254`，要么撞局域网真正的 NTP 服务器、要么自己给自己授时（本机 `enable_server=0`），两头都不成立。
> - **修法**：`extra_ip` 三处默认值留空，`.254` 只保留 NTP 用途；键仍在可改白名单，需要别名可自行填（别填 `.254`）。NTP 真值、R386 切换链路、两仓接线全不动。
> - 最新清单：`firmware-integration/最新配置与设置清单-R386.md`（含 R387 勘误行）。

> [!NOTE]
> ## 🟢 R386 本轮修复介绍（切换即自动保存并重启生效 / 高级后台术语）
> - **高级后台 = OpenWrt 系统界面**（LuCI，`/cgi-bin/luci/`），简称高级后台；「系统后台」仍是 ZTJM 的 `admin.htm` 配置后台，两者不混称。
> - **切换模式即自动保存该模式，并自动重启一次使其生效**：全部提示前置到切换确认框（不是切完才说）。理由：切 WDS 客时 IP 立刻变 `.242`，当前页会失联，只提示不重启反而看不到提示；自动重启 + 前置提示最稳、也少一次找按钮。重启前先过未保存标红防丢闸、先解除 30 秒回滚看门狗。
> - **切 WDS 客户端提示真实 IP**：`172.10.10.242/22`；电脑设 `172.10.10.10~250` / `255.255.252.0` / 网关 `.241`，用 `http://172.10.10.242` 访问（重启前再报一次）。
> - **切 AP 提示局域网需有 DHCP 服务**：AP 本机不发 DHCP，需上游路由提供；本机固定 `172.10.10.241/22`，管理电脑设同段或由局域网 DHCP 分配。AP 页面也有常驻提示。
> - 最新清单：`firmware-integration/最新配置与设置清单-R386.md`。

> [!NOTE]
> ## 🟢 R385 本轮修复介绍（界面口径定稿 / 未保存设置标红防丢）
> - **首刷输 IP 默认 AP 界面**；在「系统后台」改模式并重启后，再输 IP 就是对应模式界面（按 `/etc/ztjm/role` 真值分流，角色由升级保留、开机不回滚）。
> - **按钮分层**：AP 页无 WDS 按钮、WDS 页无 AP 按钮，**两页都有「高级后台」按钮**（`/cgi-bin/luci/`，OpenWrt 高级后台）与「系统后台」入口；后台仍是唯一枢纽。
> - **修改设置都能保存**：补齐 6.18 ucode LuCI 的 `sysauth_http`/HttpOnly 登录闸真值，配置保存、改密、模式切换、加入 WDS 在两内核都能存住。
> - **重启前未保存设置一定标红**：右上角红徽「未保存 N 条」+ 输入框红框 + 红字提示；点重启或关页/刷新会先拦下并提示「请先点保存」，防止配置丢失。
> - 最新清单：`firmware-integration/最新配置与设置清单-R385.md`；逐键差异：`firmware-integration/备份配置差异对照-R384.md`。两仓仍只需同步 R384 那 1 个主件文件后重编拉最新 Release。

> [!NOTE]
> ## 🟢 R384 本轮修复介绍（按 5.4.213 实机备份文件对齐）
> - **输 IP 默认就是 AP 界面**：不用登录、不用先选模式、不用重启前置；点「系统后台」才输 `admin` 登录，在后台自行切 AP / WDS 主 / WDS 客。**登录只发生在后台路径**，裸根 IP 永不 302 到 `/cgi-bin/luci`，「登录→回 AP 界面」的循环从根上断开。
> - **按能正常用的备份对齐了出厂配置**：AP `AP_WIFI`/`12345678`（2.4G+5G 双频）、WDS 主发 `WDS-Z`/`WDS123456`、WDS 客连同名；`psk2+ccmp` 强制 AES；主机名 `AP`/`WDS-Z`/`WDS-K`；`network.lan` 三态全 `static` /22；NTP `172.10.10.254`；28 dBm、160M（5.4 `HT160`/6.18 `HE160` 按驱动族归一）。
> - **主客切换，IP 也随切换**：AP `.241` / WDS 主 `.241` / WDS 客 **`.242`**，掩码 `/22` 恒定；`apply()` 按角色取 IP 并下发无线、主机名、关闭项。
> - **6.18 同样适用**：没找到固件刷机设置也不用改，备份里与驱动无关的语义真值由同一套引擎 + 适配矩阵下发；不照抄 QSDK 专属键。
> - **完整清单**：`firmware-integration/最新配置与设置清单-R384.md`；逐键差异：`firmware-integration/备份配置差异对照-R384.md`。
> - **能编译、别人能装**：单包 `ztjm-suite`（`.ipk`/`.apk`）、只依赖 `uci`、LuCI 上传安装零命令、信任锚免 `UNTRUSTED signature`；**仅 6.18 仓**同步 1 个主件脚本（含 ci-gate 锚点与 CHECKSUMS 重算）；**5.4 仓零脚本覆盖**，两仓各自拉最新 Release 重编。

> **📄 日志唯一（R341）**：修改日志、配置清单、变更摘要、核验报告、现行口径已全部合并成根目录唯一一份 **`修改日志.md`**；以后每轮只在该文件上修改增加，不再新建 `Rxxx` 清单/摘要/报告。首页只放标红重要清单，完整逐条看那份日志。


> [!WARNING]
> ## 🔴 给别人使用必读（R405 现行）：主题包只装界面，配置全在固件仓
> **本主题包不是皮肤包，也不是配置包**：每个 `ztjm-theme-*` 包只装**模式界面 + 系统后台界面 + 只读取数 CGI + 中文词表**，
> 装完**不改网络配置、不写 uci、不重启服务、不装常驻进程**。IP、无线、口令、插件与 `uhttpd.main.index_page=ztjm.html` 全部由**固件仓出厂固化**。
>
> - 🔴 **一个模式一个包**：`ztjm-theme-ap` / `ztjm-theme-wds-master` / `ztjm-theme-wds-client`；每内核各三个，共 **3 个 `.ipk` + 3 个 `.apk`**。固件仓每机型出 **AP / WDS 主 / WDS 客三份固件**，按模式拉对应包。
> - 🔴 **没有模式切换**：模式界面只与「系统后台」互相进入，没有 AP↔WDS、主↔客切换按钮，也没有配置保存表单；系统后台六个只读页签（总览/网络/无线/系统/日志/高级设置）。
> - 🔴 **配置改哪里**：`172.10.10.241`（AP / WDS 主）/ `172.10.10.242`（WDS 客）、`/22`、无线国家码 `CN`、时区、主机名、默认口令、`/etc/shadow`、插件与 BDF/caldata 全部在**固件仓编译期**改，主题仓不碰。
> - 🔴 **固件仓必做三件事**：固化 `uhttpd.main.index_page=ztjm.html` 与 `cgi_prefix=/cgi-bin`；编译期产出 `/etc/config/wireless` 的 radio 段；按模式从 `latest-release.json` 的 `mode_packages` 拉对应包。意见单见 `firmware-integration/R405-分模式三包对接意见.md`。
> - 🔴 **不要交叉**：5.4 / 24.10 只装 `.ipk`（`opkg install`），6.18 / 25.12 只装 `.apk`（`apk add`）；不要交叉内核格式，也不要交叉模式包；装完 `Ctrl+F5` 强刷浏览器。
> - 🔴 **历史 `ztjm-suite` 合包与切换引擎已不再产出**：仓库里保留源码只作归档，CI 不选中、不编译、不发布。不要再找合包、也不要再等模式切换。
> - 🔴 **界面数值**：走 `/www/cgi-bin/ztjm-data` 只读取数，取不到显示 `--`，不写死、不编造；`noarch` 纯文本包、零内核模块、零常驻进程。

### 🔴 重要配置清单（标红速览，装前逐条确认）

| 🔴 重要项 | 现行归属与行为 |
|---|---|
| 🔴 **管理 IP / 模式** | 由**固件仓**按模式固化：AP / WDS 主 `172.10.10.241`、WDS 客 `172.10.10.242`，`/22`；主题包不改网络配置 |
| 🔴 **根入口** | 固件仓设 `uhttpd.main.index_page=ztjm.html`、`cgi_prefix=/cgi-bin`；主题包不装 `/www/index.html`（归 `luci-base`） |
| 🔴 **登录口令** | 固件仓编译期 `/etc/shadow` 固化 `admin`；主题包不碰口令、不提示改密 |
| 🔴 **无线与射频** | 固件仓编译期产出 radio 段（国家码 `CN`、AP 双频 / WDS 主客 5G 桥接、SSID、密钥、频宽、功率）；主题包不编驱动、不写 wireless |
| 🔴 **DHCP / 防火墙 / IPv6 / NTP** | 全部由固件仓出厂固化；主题包不下发关闭项、不改服务状态 |
| 🔴 **主机名 / 时区** | 固件仓固化 `AP-<MAC>` / `WDS-Z` / `WDS-K`、`Asia/Shanghai` + `CST-8` |
| 🔴 **插件与维护入口** | 固件仓 `.config` 选 `luci-app-opkg` / `luci-app-filetransfer` / `iperf3`；高级设置页签进 LuCI 原生皮，文件传输入口做能力探测 |
| 🔴 **界面与互进** | 模式界面 ↔ 系统后台互相进入；系统后台六个只读页签；**无模式切换、无配置表单** |
| 🔴 **取数与显示** | `ztjm-data` 只读取数、缺值 `--`；唯一 1s 心跳、隐藏页停表、签名不变不重建 DOM |
| 🔴 **交付物** | 每内核 3 个模式主题包（共 6 个）；`latest-release.json` 的 `mode_packages` / `compat.MODE` 给精确资产名 |

现行口径总纲见 `docs/三包分模式架构-现行口径.md`，唯一日志 `修改日志.md` 的 R405 段，历轮修复过程为**历史归档**。


---

> 一套仿 UBNT 风格的 OpenWrt 界面，按 **AP / WDS 主 / WDS 客** 三模式各出一套主题包，
> 每套含模式界面与系统后台界面，二者互相进入、**无切换无配置写入**。实时取数、深浅主题全带。
> 界面上**所有数值取设备实测值，取不到显示 `--`** —— 不写死、不拿信号强度估距离。

| 关键信息 | 口径 |
|---|---|
| 🔴 **支持系统版本带** | **OpenWrt 21.02 / 22.03 / 23.05 / 24.10 → `.ipk`；25.12+ / snapshot → `.apk`**。主题包 noarch 不绑内核，靠运行期能力探测（包管理器 / LuCI 引擎 / 驱动表述）自动适配，未知版本保守降级不白屏；**配置 35 键同一份随包走**，160MHz/`hwmode` 按驱动族自动归一（QSDK `HT160`/`11axa`、mainline `HE160`/`11a`、11ac `VHT160`），radio 真值优先；**主芯片无关**：IPQ5000（QSDK / ath11k）、MT7981/MT7986 等都能装，160M 表述与 chip 能力上限按驱动栈自动匹配 |
| 对应固件 | 21.02~24.10.x → `.ipk`/`opkg`；25.12.x+ → `.apk`/一行安装器（不再需要 `--allow-untrusted`） |
| 产物 | **每次发布只有 2 个安装包**：5.4/24.10 一个 `.ipk`、6.18/25.12 一个 `.apk`，都是 `ztjm-suite` 大包（界面/配置/中文全集成），每包带 `.sha256`/`.md5`/`.sig` |
| 资源开销 | 纯 CSS + 原生 JS + shell CGI，无内核模块、无常驻服务、无外部库/CDN |
| 数值来源 | ubus / `iw` / `ip` / `/proc` 真值，13 段 JSON 一次批量取数，隐藏页停表 |

---

## 🔴 安装前须知：需要什么、不需要什么（R367）

**结论先说：🟢 零命令安装。LuCI 里「系统 → 软件包 / Software → 上传软件包 → 选包 → 安装 → `Ctrl+F5`」点一下就好，不用 TTL、不用 SSH、不用敲任何命令**；5.4/21.02~24.10 选 `.ipk`，6.18/25.12 选 `.apk`，不要交叉。装完 `postinst` 自动收敛，主题/中文/四张界面/取数/角色切换/关闭项/防护立刻生效。

**两仓各只需编译期预置 1 个文件（0 行脚本、0 行配置改动）**，上传安装就不会报错：5.4 加 `files/etc/opkg.conf.d/ztjm-force-overwrite.conf`（`option force_overwrite 1`）解 `/www/index.html` 同名冲突；6.18 加 `files/etc/apk/keys/ztjm-release.rsa.pub`（下载页同名公钥）解 `UNTRUSTED signature`。**没加也能装**：用 `sh /tmp/ztjm-install-offline.sh` 一行，它自己预置公钥、带 `--force-overwrite`/停源、补跑收敛链。详见 `firmware-integration/零命令安装-两仓各一文件建议-R383.md`。

**装这个包只要 `uci` 一项硬依赖**，其余都是"缺了也能装、只是某项功能降级"。固件仓**不用为了装包改任何文件**；下面把门槛、可选插件、测速前置一次写清，照着准备就不会报错。

### ① 必须满足（不满足会直接安装失败）

| 项 | 要求 | 不满足时 |
|---|---|---|
| 包格式与包管理器 | **21.02 / 22.03 / 23.05 / 24.10 → `.ipk` 用 `opkg install`；25.12+ / snapshot → `.apk` 用 `apk add`** | 交叉下包必失败；21.02 没有 `apk` 命令 |
| `uci` | OpenWrt 基础配置工具（**能力探测、非包依赖**；R413 零 `DEPENDS`） | 缺了不判红、安装照常，只配置类读数显示 `--`；标准 OpenWrt 都有 |
| `opkg` 架构允许 | `opkg print-architecture` 里要有 `all`（noarch `Architecture: all`） | opkg 拒装；可用 `opkg install --force-architecture` 自行评估 |
| 信任锚（R382/R383） | 下载页 `ztjm-release.rsa.pub` 由**安装器首步自动预置**进 `/etc/apk/keys/`；6.18 仓编译期预置同一个文件后，LuCI 上传 `apk add` 零参数即过 | 未预置时裸敲 `apk add /tmp/upload.apk` 必报 `UNTRUSTED signature`；安装器内零参数即过，仅 detached 形态显式降级并打印 |
| **全链路核验（R381）** | 第 89 项端到端实桩模拟「普通 OpenWrt 已开机 → 装包 → postinst → 配置/主题/界面真值」，33 项全过；发版说明附**如实分层**（已实证 / 需实机复验 / 归固件仓 / 设计口径）与刷完一次定死的命令串。不嘴硬说「一切没问题」：ucode LuCI 跳转、开机后期根入口回写、真 netifd 与无线下发仍需实机复验 |
| **5.4 界面不出但 IP 正确（R380）** | `172.10.10.241` 能进说明引擎跑到了；界面是普通 OpenWrt 界面说明根入口 `/www/index.html` 或 `uhttpd.main.index_page` 在开机后期被覆盖。主题包在 `ztjm-role refresh` 分支补一次 `entry_ready_check` 运行期自愈（幂等、只补缺/覆盖非本仓页、不新增定时器）；不等重编可手跑 `cp -f /usr/lib/ztjm/ztjm-entry-index.html /www/index.html; uci set uhttpd.main.index_page=index.html; uci commit uhttpd; /etc/init.d/uhttpd reload`，或直接开 `/cgi-bin/ztjm-entry` |
| **登录循环（R379）** | 6.18 ucode LuCI 忽略 `redir` 并停在 `/cgi-bin/luci`（被渲染成 `ztjm/ap` 模板）→ 「点系统后台→登录→又回 AP 界面」。登录成功后由 `login.htm` 前端自己接管跳 `/cgi-bin/ztjm-entry?admin=1`，`ztjm.js` 加一次性路径纠偏；**不依赖 `redir`/`Referer`/`document.cookie`**。已登录可直接开 `/cgi-bin/ztjm-entry?admin=1` 或 `/luci-static/ztjm/admin.htm` |
| **无线双频口径（R378）** | AP = 2.4G + 5G **双频全开**；WDS 主/客 = **只开 5G**、2.4G 整段关。引擎按 `wifi-iface.device` 真值动态下发物理 radio 的 `disabled`，不写死 `radio0`/`radio1`；`wifi status` 与 `uci show wireless \| grep disabled` 可核 |
| **LED 灯颜色（R378 用户拍板）** | **归固件仓**：编译期 DTS `default-state` + aliases 归一。主题包不写 `brightness`、不设 `trigger`、不改 DTS，`option led_boot 'green'` 只是只读口径声明 |
| **装到已带 `luci-base` 的系统（R377/R383）** | 包内 `/www/index.html` 与 `luci-base` 同名 → `opkg` 报 `check_data_file_clashes` | 5.4 仓编译期加 `option force_overwrite 1` 后 LuCI 上传即无感；或用一键安装器（已带 `--force-reinstall --force-overwrite`）；**不要**手删 `luci-base` 文件、不要卸包 |
| 无外网设备装 `.apk` | 安装期停用 feed 索引（一键安装器自动备份+恢复） | 刷 `packages.adb unexpected end of file` / `wget Operation not permitted` warning |
| 剩余空间 | 包体约 130~140 KB，解包后数百 KB | opkg/apk 报空间不足 |
| 🔴 **包体大小（R388）** | 正常 `ztjm-suite` 单包 **130~150 KB**（41 个纯文本文件：配置/主题/界面/引擎/中文词表，gzip -9 实测 151.8 KiB）。**0 张图片、0 个字体**，图标是 CSS `data-icon`，中文是 UTF-8 文本，所以本来就不大 | 看到 **16 KB** 那个不是安装包本体：多半是 `latest-release.json` / 脚本 / 说明文件，或是**空壳半包**。定性命令：`cat latest-release.json \| grep '"size"'` 与 `ls -l ztjm-suite*`，小于 48 KiB 的 ipk/apk 一律别装；R388 起发布链也会直接拒发这种包 |

### ② 建议具备（不是安装依赖，决定"装完能不能看到界面"）

- **`uhttpd` / LuCI**：静态界面与 CGI 由 Web 服务器托管。没有它时**包仍能装、CLI 引擎仍可切角色**，但界面需先有 LuCI；装后能力体检会如实打印。
- CGI 可执行位、`uhttpd.main.cgi_prefix=/cgi-bin`、根入口 `index_page` **都由包内 30/33/34 脚本只在缺时补齐**，不用手改。
- **怎么查「主题有没有编进固件」（R377）**：固件仓接线是**把 ipk 解包进 `openwrt/files/`**，不走 `opkg install`，所以 `opkg list-installed | grep ztjm` 为空是**正常的，不能当判据**。看文件真值：`ls -l /www/cgi-bin/ztjm-entry /www/cgi-bin/ztjm-data /usr/sbin/ztjm-role /usr/lib/ztjm/ztjm-entry-index.html`，`grep -q ztjm-entry /www/index.html && echo 入口页OK`，`uci get uhttpd.main.index_page`，`ls /usr/lib/lua/luci/view/themes/ztjm/`，`head -30 /var/log/ztjm-role.log`。前者缺 → 接线没落地，回固件仓重编，不用在实机装包。

### ③ 可选插件（缺了不阻断安装，只降级对应功能）

| 插件 | 缺了会怎样 | 想全功能就在固件仓编 |
|---|---|---|
| `rpcd` | 取数/切换自动走 CGI 双路径 | `CONFIG_PACKAGE_rpcd=y` |
| `jsonfilter` | 型号/IP/MAC 走 sed/awk 文本回退 | `CONFIG_PACKAGE_jsonfilter=y` |
| `iwinfo` | 无线协商速率/频点/噪声显示 `--`，不编造 | `CONFIG_PACKAGE_iwinfo=y` |
| `ebtables` 或 `nft` | AP 的 DHCP Snooping 降级为"仅本机不开 DHCP"并记日志 | 按固件分支编其一 |
| **`iperf3`**（测速专用） | **界面「⇅ 测速」用不了**（见下），装包本身不受影响 | **`CONFIG_PACKAGE_iperf3=y`** |

### ④ 测速要能出数，固件仓得装 `iperf3`

主题包是 noarch 纯文本，**不带任何测速二进制**。`⇅ 测速` 测的是**本端 ↔ 对端 WDS 无线桥接链路吞吐**（3 秒单流），不是外网宽带速度。四个前置缺一不可：

1. **本端固件编 `iperf3`**：在固件仓 `.config` / seed 里加 `CONFIG_PACKAGE_iperf3=y`（老分支可用 `iperf` 包，引擎会依次探测 `iperf3` → `iperf`）；两个 WDS 端**都要编**。
2. **对端临时起服务端**：`iperf3 -s`（或 `timeout 60 iperf3 -s -1` 一次即退）。**不建议写进开机自启**——与"零常驻、不死机"口径冲突，测的时候起一次即可。
3. **两端 IP 互通**：留空目标自动取对端（WDS 主 → `.242`、客户端 → `.241`），与 Ping 窗口同口径。
4. **防火墙不拦端口**：本仓出厂已关防火墙；对端若是别的固件需自行放行 `5201`。

缺 `iperf3`、对端没起 `-s`、两端不通、测完取不到数值，界面**逐种给明确原因，绝不编造 Mbps**。固件仓把 `iperf3` 编进去后，这台设备刷新页面即可用，主题包不用重编。

### ⑤ 装得上 ≠ 无线模式能跑

切 AP/WDS 与 160MHz 表述还需要**固件自身有无线驱动**（`qca-wifi` / `mac80211` / `ath11k` / `mt76`）且驱动支持 4addr WDS。主题包只负责**写对 uci 表述、尊重 radio 真值上限**，不替任何平台编驱动、不改 DTS/BDF、不保证 160M 真协商。驱动不支持时界面不会白屏，但无线功能仍由固件决定。

---

## 最新修复日志（R351 · 21.02~25.12+ 全版本带支持）

> **R367 补充（安装须知）**：上面新增「安装前须知」，把安装硬门槛、建议具备的 `uhttpd`、可选插件降级表、测速所需的 `iperf3` 与固件仓照抄配置行一次写清；下载页同步同口径。详见唯一日志 `## R367`。

> **R366 补充（最终目标口径）**：**固件仓什么都不用改**，一个安装包在任意 OpenWrt 上装完就能用、也能切 AP/WDS 模式；不非得用我们编的固件。合包 `DEPENDS` 只剩 `uci`，`rpcd`/`uhttpd`/`jsonfilter`/`iwinfo`/`iperf3` 缺了都有明确降级通道并在装后能力体检里打印；`opkg install`（21.02~24.10）、`apk add --allow-untrusted`（25.12+）、一键 `ztjm-install-offline.sh` 三种入口同一套包。详见唯一日志 `## R366`。

> **R364 补充（首刷流程）**：刷机后第一次输 IP **先显示登录界面**，登录正确才进系统后台；在后台选 AP/WDS 模式**保存并重启**后，再输 IP 才默认进对应模式界面。AP 页删掉 WDS 主/客胶囊、WDS 页删掉 AP 胶囊，两界面零跨模式按钮；切换后不再自动刷新页面。**包体已变，推 `v*` 重编并让固件仓重新拉最新 Release**；TTL 里 `grep -c ui-entry-pending /usr/sbin/ztjm-role` 为 0 即镜像里还是旧包。详见唯一日志 `## R364`。

> **R363 补充（首次开机三症状）**：34 脚本只在 `uhttpd.main.cgi_prefix` 缺失时补 `/cgi-bin`（否则 13 段 CGI 全 404、型号读不到）；`requireLogin` 用标记**只跳一次**，杜绝未登录→LuCI→回入口的重定向循环（看着像每秒刷新）；`boot` 无条件建 `/etc/ztjm`，`apply_lan_pending` 单次 `ifup lan`，uci 最终 `172.10.10.241/22`。**包体已变，推 `v*` 重编并让固件仓重新拉最新 Release**；TTL 里 `grep -c apply_lan_pending /usr/sbin/ztjm-role` 为 0 即说明镜像里还是旧包。详见唯一日志 `## R363`。

> **R362 补充（离线装得上、开机 IP 写对）**：`iwinfo` 移出合包硬依赖（改为可选运行期能力，精简固件缺它也能离线装，缺时无线协商速率/频点/噪声显示 `--`、绝不编造）；包内自带 `etc/rc.d/S96ztjm-role` 开机收敛链；`boot` 缺角色补 `ap`、`set_ip` 切 dhcp 时记旧静态残留并触发 `ifup lan`、`lan_fallback_check` 不再把固件默认 `192.168.1.1` 误判成上游 DHCP 地址，无 DHCP 时正确回退 `172.10.10.241/22`。**包体已变，需推一次 `v*` 重编**。详见唯一日志 `## R362`。

> **R361 补充（自行安装一行搞定）**：下载页新增 `ztjm-install-offline.sh` 资产与一行照抄命令。无外网出口的纯二层设备不再需要手敲「备份并清空 `/etc/apk/repositories` → 加 `--no-cache --allow-untrusted` → 补跑 `ztjm-postinst.sh` → 查地址设同段」四步；安装器一条命令全包，且 `/etc/apk/repositories` 只临时停用、装完自动恢复。`ztjm-update` 覆盖更新同步离线安全。详见唯一日志 `## R361`。

> **R357 补充（默认密码）**：**登录窗口已有提示，进系统后仍会一直显示提示框**，要求修改**系统登录密码 / WiFi 密码 / 网桥·WDS 密码**三项；在后台「配置 → 默认密码修改」可真改，改完哪项哪项才不再提示，三项全改完提示才消失。出厂默认口令有风险，装完请第一时间修改。

> **R356 补充（补丁包交付）**：补丁包改为**累计模式**——出包前核验之前未上传的轮次，叠加进最后一次**唯一**累计补丁包，只传这一个即可，不再每轮单独出小补丁。台账与规则见 `修改日志.md` 的「六之二、交付模式」。

> **R354 补充（显示值与 TTL 边界）**：界面只显示 13 段真值，取不到显示 `--`、绝不补演示值；取数双路径 + 33 自愈补三张业务页 + 分流目标可达性兜底，**防白屏、装完就能正常看到主题界面**。**TTL 线串口登录属固件仓/系统层，主题仓不修改、也不需要提供**。详见唯一日志 `## R354`。

> **R353 补充（不同主芯片也支持）**：包是 `noarch` 纯文本、`PKGARCH=all`、五个通用依赖、零内核模块，**不绑高通/MTK 主芯片**。按无线驱动栈归一：IPQ5000 + QSDK `qca-wifi`→`HT160`/`11axa`；IPQ5018 + mainline `ath11k`、MT7981/MT7986 + `mt76`→`HE160`/`11a`。**radio 真值作芯片能力上限**：MT7981 只 80M 时沿用 `HE80`，绝不硬灌 160M、不冒充 ax；`chip_family` 只写报告不参与判断。详见唯一日志 `## R353`。

> **R352 补充（配置也支持）**：`/etc/config/ztjm` 同一份在 21.02~25.12 全生效（uci 语法 21.02 起通用、firewall3/4 靠 init.d 存在性、DSA 桥靠 `uci show` 探测）；160MHz 不按"24 以下一刀切"——**QSDK `qca-wifi` 写 `HT160`+`11axa`，mainline `mac80211` 写 `HE160`+`11a`，11ac 老驱动 `VHT160`+`11a`**，引擎按 `wireless.<radio>.type` / `/lib/wifi` 驱动脚本 / `ieee80211` sysfs 真值自动匹配，判不准沿用基线并记日志。详见唯一日志 `## R352`。

本轮把"双内核硬编码"升级成"版本带 + 运行期能力探测"：**发布仍是 2 个包**，`.ipk` 覆盖 21.02/22.03/23.05/24.10 全 opkg 带，`.apk` 覆盖 25.12+/snapshot 全 apk 带；矩阵新增 8 条 `band|` 真值行，内核归类覆盖 4.14~7.x，包管理器与发行版真值交叉仲裁，老线带允许 Lua/ucode 两种引擎，未知版本一律保守降级。主题包不按版本各编一个、不改内核、不猜能力。详见唯一日志 `修改日志.md` 的 `## R351`。

### 历史 · R333 一次讲清"装完去哪找设备"

本轮把**全部配置收口到主题仓安装包**，两固件仓只出精简固件，不再三仓各改一遍：

- 🔴 **NTP 客户端服务端 `172.10.10.254`**（R335 勘误回正；R387 勘误：`.254` 只作 NTP 服务端，不再同时是本机附加管理别名）。
- 🔴 **LAN 地址获取改成"有 DHCP 就自动获得、无 DHCP 回退 `.241`"**：新增 `lan_proto=dhcp_fallback`（可改 `static` 回旧行为），`set_ip` 对 AP 写 `proto=dhcp` 并保存回退值；`ztjm-role refresh` 内的 `lan_fallback_check()` 与 `/etc/hotplug.d/iface/99-ztjm-lan-fallback` 在**上游无 DHCP 服务器时**切回静态 `172.10.10.241`，**绝不抢 DHCP 已拿到的地址**。WDS 主/客保持 `.241`/`.242` 固化，桥接互 Ping 口径不变。
- 🔴 **AP 主机名改成 `AP` + 完整 MAC**（如 `AP-AABBCCDDEEFF`），同一内网多台 AP 不重名。
- 🔴 **两固件仓职责收口**：只保证精简固件、关 IPv6、无线有线满速、无线满格、开机绿灯（DTS/BDF 已在各自仓改好）；**IP / 掩码 / NTP / 防护 / 主题 / 界面全由主题包安装文件解决**。
- 🔴 **首页与下载页同步标红提示**：装完地址变化、本机 DHCP 服务端关闭、找不到设备时的同段设置方法，避免"配置变了、DHCP 关了找不到"。
- 出厂值仍**第一次写死、后续可改可存**（R328 双分支不回滚）；`lan_proto` 已进配置白名单与校验；两接线主件 27→**28 项映射**并各加 5 条 R333 硬断言。

完整修复日志与三仓现行口径见 `修改日志.md`。

---

## 界面与内核适配日志（角色区分 / 按钮分层 / 160MHz 自动匹配 · R334）

- 🔴 **主机名三角色**：WDS 主 **`WDS_Z`+完整 MAC**、WDS 客户端 **`WDS_C`+完整 MAC**、AP **`AP`+完整 MAC**（如 `WDS_Z-AABBCCDDEEFF`），同内网多台不重名。
- 🔴 **按钮分层**：**系统后台才有全部 3 个切换按钮**（主/客/AP，仅本页）；**WDS 界面只允许主↔客 2 个按钮，不能切 AP**；**AP 界面零切换，不能切 WDS**；12 页带 `data-ztjm-scope`，JS 白名单越权按钮 fail-closed。
- 🔴 **切换按角色代入**：切后 IP / 无线 / SSID / 主机名 / NTP / 防护 / 射频全部按目标角色代入并刷新界面，用户改过的值不回滚。
- 🔴 **160MHz 自动匹配**：出厂基线仍 `HE160`/`HE40`；`htmode_alias()` 按内核矩阵与本机 radio 真值归一 —— **5.4 QSDK → `HT160`/`HT40`，6.18 mainline → `HE160`/`HE40`**；判不准只降级记日志，不编造能力。

详细配置清单与完整修复日志见唯一日志 `修改日志.md`。

---

## 🔴 发布侧包体真值修复（R340）

- 主题仓发布侧**不再只信扩展名与 buildinfo 文本**：`scripts/verify-package-magic.py` 读实际字节（5.4 `.ipk` 允许 `!<arch>` ar 或 24.10 `ipkg-build` 的 gzip-tar 三件套 + `Architecture: all`；6.18 `.apk` 允许 apk-tools v3 ADB 容器 `ADBd` 或 v2 gzip-tar 段），收集步与发布汇总双层断言，`latest-release.json` 的 `magic_actual` 由包体读出、与 `expected_magic` 不符即判红。
- `prepare` 加 SDK 系列硬断言（5.4→24.10、6.18→25.12），收集步 `find` 结尾锚定；拉包侧与清单真值对接，两主件解包失败打印前 16 字节 hex + `file`。
- 修的是 5.4 run #12「不是 opkg ipk(ar) 包」：**坏包由主题仓发布，固件仓无需改代码**；主题仓推一次 `v*` 重编，畸形包在主题仓 CI 当场被拦并给出 hex/SDK 诊断。逐条见 `修改日志.md`。

---

## 🔴 主题包全责 · 固件只是精简稳定底座（R339）

- **固件仓零主题配置、零主题脚本、零界面文件、零角色标记**：切换、界面、配置、脚本全部由 `ztjm-suite` 主题包实现；接线只做「拉包 → sha256 → 解包进 files/ → 34 项映射断言 → 版本戳」，**不再有两件减法待办**。
- 根入口 `uhttpd.main.index_page` 由包内 `34_ztjm-entry-guard` **单写**（只在值不对时写一次 uci + 一次 reload），判定分流只在 `cgi-bin/ztjm-entry`；不再依赖固件仓 S18/S99 或 `/etc/vs010/role`（仅作可选兼容探测）。
- **性能与去重**：单一 1s 主心跳（两个定时器合并）、链式拉取 + 隐藏页停表不变；uhttpd reload 去重；WDS 顶栏重复徽章、工具区按钮名重复罗列、采样口径两种说法全部收口；零新增常驻/定时器/请求。装完丝滑、不卡机不死机、占用低、响应快。
- 现行唯一真源与逐条清单：**`修改日志.md`**（R341 起日志、配置清单、变更摘要、核验报告全部合并成这一份）。

---

## 🔴 首刷进后台、切换后自动进 AP 或 WDS（R338）

| 状态 | 输 IP 后落到 |
|---|---|
| **第一次刷机**（没在后台点过模式切换） | **系统后台 `admin.htm`** |
| 在后台切过 **AP 接入点** | 自动进 **AP 界面 `ap.htm`** |
| 在后台切过 **WDS 主 / WDS 客户端** | 自动进 **WDS 界面 `wds.htm`** |

- **后台是唯一枢纽**：后台侧栏同时有「AP 接入点」「WDS 网桥」；AP 界面与 WDS 界面各只有「系统后台」。**AP 与 WDS 两个界面之间没有任何按钮**，要互换就先回后台再进另一个界面；三个模式切换钮只在后台。
- 判定真值：`/etc/ztjm/ui-entry-chosen`（仅用户主动切换时由 `ztjm-role` 写）＋ `/etc/ztjm/role`；`cgi-bin/ztjm-entry` 是唯一分流入口，未知/缺值一律保守回后台。
- 主题包自洽：`34_ztjm-entry-guard` 是 `uhttpd.main.index_page` 唯一写者，CGI 是唯一判定入口；不碰 mode/wireless、不改 `.config`；固件仓保持精简、无减法待办。
- 逐条分流表、9 份页面副本互访矩阵、防改错规则见 `修改日志.md`。

---

## 🔴 普通下载安装也能正常用（R337）

直接从 Release 下载 `ztjm-suite` 大包，用 `opkg install`（5.4/24.10）或**一行 `sh ztjm-install-offline.sh`**（6.18/25.12，自动预置信任锚）装到**已经开机的系统**，包内 `postinst` 会当场收敛：按编号跑 6 个 `uci-defaults` → `/etc/init.d/ztjm-role enable` → `ztjm-role boot` → `ztjm-role refresh` → 清 LuCI 缓存 → `rpcd`/`uhttpd` reload。装完主题、中文、三套界面、取数、切换引擎、关闭项与防护**立刻生效**，开机也有 `S96ztjm-role` 收敛链；脚本恒 `exit 0`，任一步失败都不阻断安装。

- **装完必读**：管理地址会变（AP 有 DHCP 自动获得、无 DHCP 回退 `172.10.10.241`；WDS 主 `.241` / 客 `.242`），当前连接会断；电脑设同段（如 `172.10.10.100` / `255.255.252.0`）后 `Ctrl+F5` 强刷。
- **不回滚**：`/etc/config/ztjm` 只在缺失时写，用户改过的值开机不 force；不写 `mediaurlbase`、不碰登录口令、不启常驻。
- **LuCI 后台边界（R375）**：`/cgi-bin/luci/` 高级后台由固件侧主题承载（5.4 仓 R253 起 `luci-theme-bootstrap=y`，默认 `/luci-static/bootstrap`）；本包只管 ZTJM 独立界面（`/www/index.html` → `/cgi-bin/ztjm-entry` → `/luci-static/ztjm/*.htm`）。R374 起随包带 `themes/ztjm/{header,footer}.htm` 纯 HTML 兜底模板，供固件侧把 `mediaurlbase` 归一到 `/luci-static/ztjm` 时用；**不写 `mediaurlbase`**，固件侧单写者契约不破。
- **apk 侧兜底**：个别打包环境未挂 `.post-install` 时，手动 `sh /usr/lib/ztjm/ztjm-postinst.sh` 一次（幂等、不覆盖用户值）；该脚本随包落盘，也是两固件仓解包路径的补跑入口。
- 逐条链路与两条安装路径对照见 `修改日志.md`。

---

## 🔴 两个安装包分别由哪个内核编（R336 确定答案）

| 口径 | SDK | 包管理器 / 格式 | 产物 |
|---|---|---|---|
| **5.4 / 24.10 / QSDK / Lua LuCI** | `sdk54`：24.10.8/7/6（`qualcommax/ipq50xx` 优先，`x86/64` 兜底） | `opkg` → **`.ipk`**（`Architecture: all`） | `ztjm-suite_<版本>-r1_all.ipk` |
| **6.18 / 25.12 / NSS / ucode LuCI** | `sdk618`：25.12.6/5/4 | `apk` → **`.apk`** | `ztjm-suite-<版本>-r1.apk` |

同一份 noarch `ztjm-suite/Makefile`，由**不同 SDK** 决定格式（**内核↔格式**四层硬隔离）；收集步、发布汇总、固定清单 `formats`、拉包 magic 四层硬隔离，5.4 拉到 apk 或 SDK 串了会当场判红并明确报"格式与内核不符"。**5.4 固件仓若报"格式不符合它这个内核"**：根因在拉取侧（旧 `install-ztjm-pkgs.sh` 拼 `v1.0` 三个旧 ipk 名 404 回退 vendor 旧皮，或把 6.18 的 apk 当 ipk 拉），按 R331 两件减法停旧步骤即可；该减法已于 R331 完成，**固件仓当前零动作**。详见 `修改日志.md`。

---

## NTP 勘误回正日志（R335）

- 🔴 **NTP 服务端是 `172.10.10.254`**：R333 曾误改为 `172.10.10.241`，本轮按确认口径把引擎默认值、配置模板、uci-defaults、两主件硬断言、首页标红与下载页提示**全量回正**。
- 🔴 **三个地址各管各的**：`.254` 只作 NTP 服务端（R387 起 `extra_ip` 留空，避免本机占 .254 又指 .254 自授时 / 撞真 NTP 服务器）；`.241` 是主/AP 管理地址 + 网关 + 无 DHCP 回退值；`.242` 是 WDS 客户端。
- R326 原出厂口径本就是 `.254`，历史记录不改、只加勘误附记；R334 的角色分层 / 切换代入 / HE160↔HT160 内核归一与管理 IP 口径全部保留。

现行清单与完整修复日志见 `修改日志.md`。

---

## 🔴 关闭项详细清单（装前逐条确认）

> 用户口径："防护墙、ipv6 等等之类的都要关"。本包按**纯二层 AP / 网桥**出厂，以下是逐条真值；出厂第一次写死，之后后台「配置」页可改可存、改过的值开机不回滚。

| 关闭/防护项 | 出厂口径 | 落地真值 |
|---|---|---|
| **防火墙** | `firewall=0` 全关 | `firewall.@zone[0].input/forward/output=ACCEPT`；`firewall`(/`firewall4`) `stop`+`disable`；编译期 `off luci-app-firewall`、6.18 还 `off firewall/firewall4` |
| **本机 DHCP 服务端** | `dhcpd=0` 全关（含 v6） | `dhcp.lan.ignore=1`、DHCPv6/RA/NDP 全 `disabled`；停 `dnsmasq`/`odhcpd`；**上游须有 DHCP 服务器** |
| **IPv6** | `ipv6=0` 全关 | `network.lan.ipv6=0`、`delegate=0`、删 `ip6assign`/`ip6hint`/`ula_prefix`、`wan6.disabled=1`；**R335 补 DSA `@device` 段 `ipv6=0`**（25.12 桥在 @device） |
| **STP** | 角色自适应（R370） | AP 单上行 `stp=0`（避免端口 flap 时收敛反复重置导致有线不通）；WDS 主/客双路径 `stp=1` 防环，含 DSA `name='br-lan'` 段 |
| **无线 DHCP Snooping** | AP `dhcp_snooping=1` **开** | AP 拦无线口 `udp sport 67`；有线口与 WDS 主/客不拦；`ebtables`/`nft` 能力检测，两者缺则降级记日志 |
| **运行期停用服务** | 31 脚本按内核清单 | 5.4 **14** 项 / 6.18 **17** 项 `svc_off`（firewall、dnsmasq、odhcpd、cron、umdns、mdnsd、collectd、miniupnpd、ddns、sqm、adblock、autoreboot、blockd 等），`stop`+`disable`、幂等、不卸载包 |
| **编译期裁掉** | 两仓 `is not set` | 5.4 **19** 项 / 6.18 **49** 项 `off`（ppp 系、IPv6 装饰、argon/bootstrap、firewall 页、dnsmasq、block-mount 等）；**注**：该表对齐主题仓内历史红线快照，5.4 仓 R253 起现行 `.config` 已把 `luci-theme-bootstrap` 改 `=y` 作后台兜底，属固件仓侧分叉，`keep/off` 只读声明、不参与运行期决策 |
| **白名单绝不碰** | `never` 12 条 | `rpcd / uhttpd / sysntpd / dropbear / network / logd / procd / urngd / ubus / ztjm- / vs010- / nwrt-` |
| **NTP 服务端** | 客户端指 **`172.10.10.254`**（R335 勘误回正） | `system.ntp.enable_server=0` + `server=172.10.10.254`；不查公网；24 小时制 |
| **可核验报告** | 只读、非配置 | 开机/refresh 落 `/etc/ztjm/shutdown-audit`，逐项列出开关真值、UCI 落地值、服务存在性与 31 脚本报告 |

**边界**：不卸载包、不删文件、不改 sysctl、不覆盖用户 uci 值、不碰固件仓业务服务；`ztjm.global.firewall`/`dhcpd` 显式开时跳过对应停服；IPv6 由主题仓 UCI 层 + 固件仓 DTS/BDF 双关，主题仓不碰内核/驱动。关闭类逐条见 `修改日志.md`；完整逐条、生效链、防改错规则见 **`修改日志.md`**（现行）。

---

## 仓库内容详细清单（这个仓库到底有什么）

| 类别 | 明细 |
|---|---|
| 主题与界面 | 仿 UBNT 风格深浅双色、UBNT 灰背景、侧栏图标；**12 页 × 4 套形态**（系统后台 / AP 接入点 / WDS 网桥，各含 Lua view、静态 `.htm`、5.4 资源、6.18 `.ut`）；中文界面/菜单/登录页内置 |
| 出厂配置 | `/etc/config/ztjm`（约 21 项关键配置）+ `30_ztjm-role` uci-defaults + 引擎 13 个 `D_*` 默认值，三处同值 |
| 角色引擎 | `ztjm-role`：AP / WDS 主 / WDS 客三角色切换、锁频建链、30 秒失联回滚、配置 `cfgget`/`cfgsave`、开机 `boot` 双分支、`refresh` 重下发、`shutdown_audit` 只读报告 |
| 取数后端 | `ztjm-data` CGI：13 段 JSON 一次批量取数、3s 缓存/并发锁、ubus 优先 1.2s CGI 兜底；速率/流量/信号/CCQ/距离/系统状态/仪表盘**全真值**，缺值 `--` |
| 关闭与防护 | `apply_system_policy`（防火墙/DHCP/IPv6/STP）、`apply_snooping`（ebtables/nft）、31 脚本两内核策略清单（5.4 14 / 6.18 17 `svc_off`、12 `never`） |
| 跨版本适配 | `32_ztjm-version-adapt` 能力探测、双行内核矩阵 + `htmode|` 归一（QSDK `HT160` / mainline `HE160`）、`keep.d/ztjm`、版本戳与缓存 busting |
| 工具 | 站点扫描 / Ping / 测速（真实 ubus/CGI）、13 段真值波形与折线、未保存红徽与同段提示 |
| 交付与接线 | `ztjm-suite` 单包（ipk/apk）、`firmware-integration/` 接线补丁（34 项映射 + R334/R335 硬断言）、`ztjm-latest-fetch.sh`、`ztjm-update`、`cleanup-logs.sh`、`rebuild-from-package.sh` |
| 文档与护栏 | `README.md` 门面、`修改日志.md` 唯一日志与现行口径真源、根目录 4 份文档、`docs/screenshots/` 23 张图（R416 现行三模式 3 图 + R415 上一版 3 图 + R414 四界面 4 图 + R405 再上一版 5 图 + 历史归档 8）、`scripts/verify-*.sh` 45 个复核脚本、`local-check.sh` 73 项自检 |
| 两固件仓快照 | `resources-5.4/firmware-config/` 21 文件、`resources-6.18/firmware-config/` 15 文件（含 `MANIFEST.sha256` 与《来源与优先级.md》），固件仓删文件也能复核 |

**R405 现行：一次发布 6 个安装包**（5.4/24.10 三个 `.ipk`、6.18/25.12 三个 `.apk`），分别是 AP / WDS 主 / WDS 客模式主题包；固件仓按模式拉对应包，主题包不含配置与切换引擎。（下方为 R405 前历史口径归档）

---

## 这仓库是干嘛的

给 **H3C RAX3000Q / VS010 系列（IPQ50xx）** 的两个固件仓做统一的 Web 界面（R405 现行）：

- [gggbin2026/OPNWRT5.4-WDS-AP-RAX3000Q-VS010](https://github.com/gggbin2026/OPNWRT5.4-WDS-AP-RAX3000Q-VS010)（5.4 QSDK）
- [gggbin2026/OPENWRT6.18NSS-RAX3000Q-VS010](https://github.com/gggbin2026/OPENWRT6.18NSS-RAX3000Q-VS010)（6.18 主线）

主题仓只出 **noarch 模式主题包**（界面 + 系统后台界面 + 只读取数 + 中文词表）与 **Release 安装包**；
配置、模式、驱动、NSS offload、无线速率与长期稳定性全部由两个固件仓决定。
别人编译固件时按**本次固件的模式**从 `latest-release.json` 拉对应 `ztjm-theme-*` 包解包进 `openwrt/files/`；配置由固件仓自己固化（见 `firmware-integration/R405-分模式三包对接意见.md`）。

---

## 重要的事（先看这里）

> 🗄 本表为 **R405 前历史归档口径**，现行一律看顶部 R405 现行架构与 `docs/三包分模式架构-现行口径.md`。

| 你要什么 | 怎么办 |
|---|---|
| **首刷/切换后入口**（R338） | 首刷→后台、切换后→AP/WDS 自动跳；后台唯一枢纽、AP↔WDS 零按钮；首页专章 + `修改日志.md` |
| **普通下载也能正常装**（R337） | `postinst` 当场收敛 6 个 uci-defaults + enable/boot/refresh + 清缓存/reload；apk 可手动补跑；首页专章 + `修改日志.md` |
| **两个包的内核与格式**（R336） | 5.4/24.10→ipk、6.18/25.12→apk，四层硬隔离；首页「🔴 两个安装包分别由哪个内核编」+ `修改日志.md` |
| **关闭项逐条 / 仓库有什么**（R335） | 防火墙、IPv6、本机 DHCP 服务端等逐条关；首页「🔴 关闭项详细清单」「仓库内容详细清单」两章 + `修改日志.md` |
| **NTP 勘误**（R335） | NTP 服务端 `172.10.10.254`（R333 误改 `.241` 已回正）；`.254`/`.241`/`.242` 三者边界见 `修改日志.md` 与上方日志段 |
| **角色 / 按钮 / 160MHz 适配**（R334） | WDS_Z/WDS_C 主机名、后台全切 / WDS 主客 / AP 零切换、`HE160↔HT160` 按内核自动归一；`修改日志.md` 与上方日志段 |
| **本轮修复 / 装完找不到设备**（R333） | 🔴 首页顶部标红 + 「最新修复日志」+ `修改日志.md`：NTP `.241`、有 DHCP 自动获得无 DHCP 回退 `.241`、AP 名 = `AP`+MAC、两仓只出精简固件 |
| **给别人用 / 装前必读** | 🔴 首页顶部「给别人使用必读」+「重要配置清单（标红速览）」：装完地址变 `.241`/`.242`、关 DHCP、AP 开 DHCP Snooping；见 `修改日志.md` |
| **现行：一个模式一个包** | `ztjm-theme-ap` / `ztjm-theme-wds-master` / `ztjm-theme-wds-client`，每内核各三个；**界面 + 系统后台 + 只读取数 + 中文词表**，无切换、无配置打包 |
| 固件仓接入、怕漏界面或配置 | 一行接入：`ZTJM_FMT=ipk sh scripts/ztjm-latest-fetch.sh`（6.18 用 `apk`），**默认只拉这一个大包**且 sha256 校验 |
| 覆盖后确定答案（R331） | 覆盖已完成，**两仓只补两件减法**（5.4 删旧接入/harden 步骤、6.18 停 Theme feed 写出），其余不许改、全由主题仓处理；`S96ztjm-role` 开机链已由接线主件接管。详见 `修改日志.md` |
| 交付物落点（R330） | **包只放主题仓**：单包 ipk/apk 由主题仓 CI 发到主题仓 Release；`ZTZM-*` 全包/补丁包与接线补丁都在主题仓；两固件仓只在编译期临时拉包解包进 `openwrt/files/`，不存包、不发 Release |
| 交付包命名（R330） | 以后全包/补丁/接线补丁/效果图/汇总包一律 `ZTZM-…+MB大小标识` 开头，命名与校验规则见 `交付包命名约定.md` |
| 三仓交叉核验（R329） | **两固件仓只三步**：覆盖接线补丁 → `build.yml` 加一步 → 不再写第二套 ztjm 配置/脚本；其余全由主题仓处理。确定答案见 `修改日志.md`，三仓现行口径见 `修改日志.md` |
| 配置编辑（R328） | 出厂值写死但**可改可存**：后台「配置」页 14 项，右上角红色「未保存 N 条」徽标，改 IP 到不同段给同段示例提示，点保存后重启生效；改过不被默认值回滚 |
| 职责边界（R327） | 主题仓 = 全部主题/界面/配置/脚本唯一真源；固件仓 = 精简满速稳定不死机固件 + 少量开机脚本 + `build.yml` 一行接入。详见 `firmware-integration/职责边界-R327.md` |
| 界面精简（R327） | 资源仪表盘 2 表（删存储 + 剩余内存去重为一行真值）；左侧只 3 个真实可点工具（站点扫描/Ping/测速）且上下铺开；同页 data-k 零重复 |
| 出厂配置（R326） | LED 绿灯 / NTP 客户端 24h 指 `172.10.10.254`（R335 勘误回正） / WDS `WDS_AP`+`WDS123456` / AP `AP`+`12345678` / 28 dBm / 自动信道 / 只 AX / 5G 160M / 2.4G 40M；详见 `修改日志.md` |
| 固件仓怎么把主题编进固件 | `firmware-integration/` 给 5.4/6.18 各一份接线补丁：走 `ztjm-latest-fetch.sh` 固定清单拉 `ztjm-suite` 单包解包进 `openwrt/files/`，34 项装机映射 + 硬断言；两仓 `build.yml` 各加一步。角色由主题包 `ztjm-role` 管理，不依赖固件仓 `/etc/vs010/role` |
| 界面配色 / 登录 / 菜单 | UBNT 式中性灰深浅两套；左侧菜单 15px 放大带图标；访问管理页若无 LuCI 会话会跳系统登录页（口令由 LuCI 校验，本仓不存口令）；`data-no-auth` 可关闭门禁 |
| AP / WDS 界面怎么看 CPU、内存、剩余内存 | 四宫格下方是 **2 个仿 UBNT 汽车仪表盘**（CPU / 内存使用率，R327 删存储表、剩余内存去重成下方一行真值），绿 0~60 / 黄 60~85 / 红 85~100；指针、数字色、当前段亮边全由同一个真实百分比算出。CPU 取 /proc/stat 相邻两次采样，**首次轮询显示 `--`、5 秒后出真值**；剩余内存显示 MemAvailable 真值 MB；取不到一律 `--`，不填示例值 |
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

## 效果图（R416 现行 · 三模式）

三套模式主题包，共 3 张；均由**现行页面源码 + 现行 CSS/JS 真实渲染**（1440 宽全页截图），
不是示意图也不是 AI 臆造。界面数值为渲染演示数据，实际走 `ztjm-data` 只读取数、取不到显示 `--`。
纯色底 + 细边 + 极淡阴影 + 蓝色 accent 细条；**有线网口卡新增两态内联 SVG 图标**：
已插线显示水晶头插进网口 + 网线引出（绿），未插线显示空网口座（灰），只按 `operstate` 真值切换，零外部图片。

| AP 接入点 | WDS 主模式 |
| --- | --- |
| ![R416 AP 界面](docs/screenshots/R416-AP界面-深色.png) | ![R416 WDS 主界面](docs/screenshots/R416-WDS主界面-深色.png) |

| WDS 客户端 | 三模式口径 |
| --- | --- |
| ![R416 WDS 客界面](docs/screenshots/R416-WDS客界面-深色.png) | 每个模式界面侧栏**只有「系统后台」**一个入口，与系统后台互相进入；顶栏单个只读模式胶囊，**没有模式切换按钮、没有配置表单、没有改密提示**；配置、IP、无线、口令全由固件仓出厂固化。 |

### 上一版三模式（R415 · 无网口图标）

同款薄壳层、网口卡尚只有文字；仅作视觉追溯，**现行一律看本节顶部 R416 三模式图**。

| AP 接入点 | WDS 主模式 |
| --- | --- |
| ![R415 AP 界面](docs/screenshots/R415-AP界面-深色.png) | ![R415 WDS 主界面](docs/screenshots/R415-WDS主界面-深色.png) |

![R415 WDS 客界面](docs/screenshots/R415-WDS客界面-深色.png)

### 四界面（R414 · UniFiOS 风轻薄层首发，含系统后台）

同款现行源码真渲染，多一张系统后台图（后台归属说明条已归位主内容区，不再压顶栏 logo）。

| AP 接入点 | WDS 主模式 |
| --- | --- |
| ![R414 AP 界面](docs/screenshots/R414-AP界面-深色.png) | ![R414 WDS 主界面](docs/screenshots/R414-WDS主界面-深色.png) |

| WDS 客户端 | 系统后台 |
| --- | --- |
| ![R414 WDS 客界面](docs/screenshots/R414-WDS客界面-深色.png) | ![R414 系统后台](docs/screenshots/R414-系统后台-深色.png) |

> 四图仍按 R405/R410 口径：模式界面侧栏只有「系统后台」，后台侧栏只有「返回本模式界面」+「系统后台」；
> **没有模式切换按钮、没有配置表单、没有改密提示**；六个只读页签即唯一 OpenWrt 高级后台。

### 🗄 上一版效果图（R405 架构 · 轻薄层之前，仅作视觉追溯）

三模式主题包 + 系统后台，共 4 张；当时同样由现行页面源码 + 共享 CSS/JS 真实渲染。

| AP 接入点 | WDS 主模式 |
| --- | --- |
| ![R405 AP 界面](docs/screenshots/R405-AP界面-深色.png) | ![R405 WDS 主界面](docs/screenshots/R405-WDS主界面-深色.png) |

| WDS 客户端 | 系统后台 |
| --- | --- |
| ![R405 WDS 客界面](docs/screenshots/R405-WDS客界面-深色.png) | ![R405 系统后台](docs/screenshots/R405-系统后台-深色.png) |

> 上一版四图可见同样的唯一后台口径；高级设置页签只在本页内切面板，不跳第二个后台。

#### 总览表（三模式 / 后台 / 取数契约）

![R405 总览表](docs/screenshots/R405-总览表.png)

> 四界面与包名、13 段数据契约、三模式真值差异、端到端实桩验收一张表看完；
> 文字版见 `docs/R405-三模式与取数总览表.md`（现行唯一口径）。

### 🗄 历史归档：R405 前单包架构效果图（含切换按钮/配置表单，不代表现行）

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

> 上方历史图为当时真实模板 + 取数桩渲染，仅作视觉追溯；**现行一律看本节顶部 R416 三模式图**（后台图见 R414 四界面段）。清单见 `docs/screenshots/README.md`。

---

## 🗄 历史归档：R405 前的三个独立源码包（不再产出）

| 包 | 职责 |
|---|---|
| `luci-theme-ap-wds-ztjm` | 主题 + 后台/AP/WDS 三界面（CSS / JS / htm / ut / Lua 视图） |
| `ztjm-rpcd` | 只读取数 CGI `/www/cgi-bin/ztjm-data`（速率/RSSI/终端，输出 JSON） |
| `ztjm-role` | 切换引擎：IP 固化、主客/AP 切换、NTP、回滚、菜单/ACL/CGI、覆盖更新 |

发布的大包 `PKGARCH:=all`，不带内核模块、不常驻进程；R405 起：历史包（合包 / 三包 / 中文包 / 切换引擎）全部仅作归档源码，CI 只编译三个 `ztjm-theme-*` 模式包。5.4 侧资源只有 `.htm`，6.18 侧只有 `.ut`，互不串模板。

## 安装

```sh
# 5.4 / 24.10 / opkg
opkg install luci-theme-ap-wds-ztjm_*.ipk ztjm-rpcd_*.ipk ztjm-role_*.ipk
# 6.18 / 25.12 / apk
sh ztjm-install-offline.sh ztjm-suite-*.apk   # 唯一照抄入口（R318 起单包）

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
| `extra_ip` | 留空 | R387：默认不挂附加管理别名；需要时用户可自行填（`.254` 已专属 NTP 服务端，勿复用） |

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
| `ntp` / `ntp_client` | `172.10.10.254` | NTP 服务端（R335 勘误回正，R326 原口径），不查公网 |
| `lan_proto` | `dhcp_fallback` | AP 有 DHCP 自动获得、无 DHCP 回退 `.241`；`static` 回旧固化行为（R333） |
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

WDS：2.4 关 / 5G 开；AP：双频开。`ztjm-role boot` 开机 force 回灌一次，不切角色、不起看门狗。完整清单见 `修改日志.md`，两仓边界见 `firmware-integration/出厂配置口径-R326.md`。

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
| **Release 下载页** | `RELEASE_NOTES.md` 由 `scripts/gen-release-notes.sh` 从唯一日志 `修改日志.md` 最新一条 R 记录生成：**这次更新了啥**（人话要点）、本次真实产出的 2 个安装包及各自作用、装法 / 覆盖更新 / 编译期拉最新、逐包 sha256、真值口径与边界 |
| `latest-release.json`（固定名清单，schema 5） | `tag` / `version` / `run_number` / 大包精确文件名 / sha256 / size / `single_package` / `recommended` / `release_url` / `release_notes_url` |
| `修改日志.md` | **唯一日志**：历轮记录、现行配置清单、变更摘要、核验报告、界面更新记录、现行口径全在此 |

大包 `PKG_VERSION`、页面资产 `?v=` 缓存戳、`buildinfo.txt`、Release 标题与资产名全部跟随自动版本号
（**只改 SDK 副本，不改仓库 `VERSION`**，仓库内 16 页版本戳仍与基线一致）。
更新器 `ztjm-update` 通过 `/releases/latest` 的 `tag` 与本地标记比较，版本不同即覆盖安装。

## 编译与发布

**仓库提供编译的源码与流水线，SDK 由 CI 运行时下载**——这是 OpenWrt SDK 单包编译的标准分工，仓库不需要（也不应该）塞一份 SDK 进去。

| 谁来 | 提供什么 |
|---|---|
| 本仓库 | `VERSION`（版本号）、`.github/workflows/release.yml`（双矩阵流水线）、5 份 `package/<包>/Makefile`（含 `Package/install` 段）、5 份 `files/` 源码树、`scripts/build-packages.sh`（本地自检 + 出包引导） |
| GitHub Actions | `ubuntu-24.04` runner、宿主编译依赖、`downloads.openwrt.org` 上的官方 SDK（`rules.mk`、`include/package.mk`、`.config`、工具链）、`make`、发布令牌 |

**R405 现行链路**：推 `v*` → 两个 SDK 各编三个模式包 → 每内核收集 3 个包 → Release 发 6 个包 + `latest-release.json`（`mode_packages` / `compat.MODE` 按模式给出精确资产名）。🗄 历史链路：推 `v*` 标签或在 Actions 手动「编译并发布」→ `prepare` 读 `VERSION` 并探测可用 SDK → `build` 双矩阵并行（`5.4-ipk` 用 24.10 SDK 出 `.ipk`，`6.18-apk` 用 25.12 SDK 出 `.apk`）→ 把大包与作为源码的三包目录拷进 `$D/package/ztjm/`、按 `VERSION` 改 `PKG_VERSION`、**只**写 `CONFIG_PACKAGE_ztjm-suite=m` 并 `make defconfig` → `make package/ztjm/ztjm-suite/compile`（三级兜底）→ 收集产物时硬护栏校验「每格式恰好 1 个安装包」→ 收集产物与逐包 sha256/md5 → `release` 汇总发 Release 并生成 `latest-release.json` 固定清单。

```sh
# 本地没有 SDK 时：只做自检与口径核验（不出真包）
sh scripts/build-packages.sh
sh scripts/verify-build-chain.sh   # 编译链路接线逐项复核
sh scripts/verify-release-notes.sh # 自动版本号与下载页说明复核

# 本地已有对应 SDK 时（与 CI 同口径，只编一个大包）
make package/ztjm/ztjm-suite/compile V=s
```

5 份 Makefile 只用 SDK 一定自带的 `$(TOPDIR)/rules.mk` 与 `$(INCLUDE_DIR)/package.mk`（R286 已弃用需 feeds 的 `luci.mk`），并显式定义空的 `Build/Configure` / `Build/Compile`；纯 shell/noarch 包不需要宿主机交叉编译器编译源码，SDK 只负责打包成 ipk/apk。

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
| **哪些版本更新了什么 / 唯一总日志（历轮记录，只增不改）** | **`修改日志.md`** ← 更新日志已单独放这里 |
| 每次核验结论 / 默认值 / uci 路径 / 按钮互进 / 编译与显示约束 / 交付与自检标准 | 全部在 `修改日志.md` |
| 上游主题版本适配核验 | `修改日志.md` |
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
修改日志.md 清空重建说明.md
```

---

## 口径与边界

- 界面数值全部实测，取不到 `--`；距离只按两端坐标算，禁用 RSSI 估距；速率只取协商速率
- 5.4 与 6.18 口径隔离：5.4 QSDK 走 `HT160`/`HT40` + `11axa`，6.18 / mainline 走 `HE160`/`HE40` + `11a`；160MHz 表述由引擎按驱动族自动归一，本包不写死无线速率口径
- **无线/有线满速、WDS 桥接稳定、内核内存与长期不死机由两个固件仓的驱动 / NSS / QSDK / 内核决定**；
  本仓大包 noarch 不带内核模块，只优化自身前端渲染与 CGI 开销，不对硬件吞吐做保证
- `wifi reload` 断链 1~2 分钟属 WDS 4addr 固有；二进制 ipk/apk 由 CI 出
- 仅做 UBNT 界面**风格参考**，不使用其商标 / 图标 / 配色；UBNT / UniFi 是 Ubiquiti Inc. 商标，
  本仓库与其无任何关联或授权。仅供研究与个人学习、自己编译固件使用，**不得用于商业活动**
