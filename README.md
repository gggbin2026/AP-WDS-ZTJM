# AP-WDS-ZTJM · 仿 UBNT 风格 OpenWrt LuCI 主题 + 主客切换引擎

> 一套仿 UBNT 风格的 OpenWrt LuCI 界面，含 **AP 接入点 / WDS 网桥 / 系统后台** 三套界面，
> 装包即带三个切换按钮、IP 固化与实时取数。界面上所有数值取设备实测值，
> **取不到就显示 `--`，不写死、不拿信号强度估距离**。

**权威口径看这三份**：`配置清单.md`（默认值 / uci 路径 / 按钮互进 / 编译与显示约束）、
`修改日志.md`（唯一日志，只追加）、`核验报告.md`（唯一核验报告，每次覆盖）。
交付与自检标准见 `交付标准说明.md`、`修改原则.md`。

## 三个包（都 noarch，一份源码出两种格式）

| 包 | 职责 |
|---|---|
| `luci-theme-ap-wds-ztjm` | 主题 + 后台/AP/WDS 三界面（CSS/JS/htm/Lua 视图） |
| `ztjm-rpcd` | 只读取数 CGI `/www/cgi-bin/ztjm-data`（速率/RSSI/终端，输出 JSON） |
| `ztjm-role` | 切换引擎：IP 固化、主客/AP 切换、NTP、回滚、菜单/ACL/CGI、覆盖更新 |

| 内核口径 | SDK 系列 | 产物 | 安装 |
|---|---|---|---|
| 5.4.164 QSDK（Lua LuCI） | 24.10.x | `.ipk` | `opkg install` |
| 6.18.64 NSS 主线（ucode LuCI） | 25.12.x | `.apk` | `apk add --allow-untrusted` |

CI 双矩阵并行：一次出 6 个文件（3 包 × ipk/apk），Release 只留最近 5 条，每包带 `.sha256`/`.md5`。
包不带内核模块、无常驻服务；**主题装完不白屏**（CGI 服务端直出三按钮页 + 清 LuCI 缓存 + 防御式 JS）。

## 装包与界面

```sh
# 5.4 / opkg
opkg install luci-theme-ap-wds-ztjm_*.ipk ztjm-rpcd_*.ipk ztjm-role_*.ipk
# 6.18 / apk
apk add --allow-untrusted luci-theme-ap-wds-ztjm-*.apk ztjm-rpcd-*.apk ztjm-role-*.apk

ztjm-role show                  # 看当前角色
curl -s http://IP/www/cgi-bin/ztjm-data | jsonfilter -e '@.wireless.rate_mbps'  # 速率真值
```

- **系统后台**：WDS 主 / WDS 客户端 / AP 三个切换按钮 + 进 WDS / 进 AP
- **WDS 界面**：只有主 / 客两个按钮 + 进后台；**AP 界面**：无切换、只进后台
- AP 与 WDS 互不出现对方入口；两者都能进系统后台
- 主 `172.10.10.241` / 客 `172.10.10.242` / 掩码 `/22`，切客户端前弹网段提示 + 30 秒确认回滚
- 所有默认值（SSID、无线密码、IP、附加 IP、NTP）都在 `/etc/config/ztjm`，`uci set` 可改、改后不被回滚；
- **R311 跨版本适配**（参考 cleanx/uniwrt/untangled/netui/mt7996 上游，逐字见 `上游主题版本适配核验-R311.md`）：32 脚本按内核/发行版/包格式/LuCI 引擎运行期探测并清旧缓存（不写 mediaurlbase、不碰固件仓业务服务），16 页资产带 `?v=1.0.1` 版本戳，`/lib/upgrade/keep.d/ztjm` 保 `sysupgrade -c` 主题不丢；`scripts/verify-version-adapt.sh` 把高清/丝滑/长稳/真值逐条变成可复验断言；跨版本健康扫描 4/4 通过。
- **R310 快照与优先级**：两固件仓 2026-12-19 核验过的配置已**原样固化**在 `resources-<内核>/firmware-config/`（带 `MANIFEST.sha256` 与 `来源与优先级.md`），固件仓删文件也不影响本仓；快照只进仓库层、不进设备包。权威清单在 `/usr/lib/ztjm/policy/plugin-policy-<内核>.conf`（**主题包优先**），`/etc/ztjm/` 同名文件为辅助层只记录不决策；复核脚本 `scripts/verify-config-snapshot.sh` 从快照重算逐条比对。
- **R309 唯一设置源**：两个固件仓只负责出固件包 + 拉本仓 Release 三包；"要哪些插件 / 其它一律关闭"的清单按内核随 `ztjm-role` 包装入 `/etc/ztjm/plugin-policy-<内核>.conf`，由 `31_ztjm-plugin-policy` 按 `uname -r` 统一 `stop`+`disable`（不卸载包、不碰 `vs010-*`/`nwrt-*` 业务服务、尊重 uci 覆盖）；清单逐条核验自两仓真实配置，出处写在文件头；运行报告见 `/etc/ztjm/plugin-policy-applied`。
  登录密码走系统 `passwd`，首次登录提示改默认 `root/admin`

## 覆盖更新（装完长期可用）

```sh
ztjm-update check     # 查最新 Release tag
ztjm-update apply     # 下载三包对应格式资产，校验 sha256 后覆盖安装，清 LuCI 缓存
ztjm-update auto      # 有新版本才 apply；想自动自己加 crontab，默认不开
```
也可以直接下载最新 ipk/apk 手动覆盖装。**更新不碰 uci 配置、网络、wireless、IP、登录密码**；
`/etc/config/ztjm` 是 conffile，用户改过的值不会被默认值覆盖。

## 本地自检（不用 SDK）

```sh
sh scripts/local-check.sh     # 10 项：语法/YAML/按钮口径/双格式/数据链路/R190/稳定性/更新/日志合并
sh scripts/build-packages.sh  # 自检 + 出包引导
sha256sum -c SHA256SUMS.txt   # 逐文件校验
```

## 固件仓编译期接入：直接拉最新安装包/文件（R312）

主题仓每次发布都会生成一个**固定名字**的清单资产，永远指向最新 Release：

```
https://github.com/gggbin2026/AP-WDS-ZTJM/releases/latest/download/latest-release.json
```

里面有 `tag`、三包在 `ipk`/`apk` 两组下的精确资产名、`sha256`、`size` 与可直接下载的
`latest_url`。别人编译固件不必拼 tag、不必猜带哈希的资产名，跑一条脚本即可：

```sh
curl -fsSL https://raw.githubusercontent.com/gggbin2026/AP-WDS-ZTJM/main/scripts/ztjm-latest-fetch.sh \
  -o /tmp/ztjm-latest-fetch.sh
ZTJM_FMT=ipk ZTJM_DEST=openwrt/ztjm-latest sh /tmp/ztjm-latest-fetch.sh
# 6.18/25.12 用 ZTJM_FMT=apk；只列 URL 不下载用 ZTJM_LIST=1
# 之后按你们已有的解包逻辑铺进 openwrt/files/（脚本只拉+校验，不安装不解压）
```

三路免疫：① 固定清单 → ② GitHub API `/releases/latest` → ③ `main/VERSION` 拼旧命名规则；
逐包 sha256 校验不过即失败（`ZTJM_STRICT=1` 可停编）。已有 5.4 侧 `install-ztjm-pkgs.sh`
的 `ZTJM_TAG`、6.18 侧 `ztjm-fetch-apk.sh` 的 API 取最新口径继续兼容，不需要改。

## 主题自动更新（R312）

`ztjm-update` 增加 `boot` 入口，`init.d/ztjm-role` **开机后台触发一次** `auto`：
查最新 Release → 清单校验 → 下载+校验 → 覆盖安装三包 → 清 LuCI 缓存。
失败冷却 1 分钟、成功缓存 5 分钟，**不常驻、不建 cron（R310 已按内核清单停用该服务）、
不写任何 uci 配置**。想彻底关闭：`touch /etc/ztjm/no-auto-update`。

## 仓库日志清理（R312）

```sh
sh scripts/cleanup-logs.sh                 # 默认 dry-run，只列不删
sh scripts/cleanup-logs.sh --apply         # 真正删除历轮冗余
sh scripts/cleanup-logs.sh --keep 3        # 按 R<轮次> 保留最近 3 轮（默认 2）
sh scripts/cleanup-logs.sh --report /tmp/cleanup.txt --apply
```

类别：历轮差异(diff/changes)、历轮打包/效果图/仓副本/诊断脚本、历轮单轮文档、日志临时文件。
白名单（现行九份文档、三包源码、两内核资源快照、CI、scripts 在用脚本）永不删；
删除前做引用保护；`--keep` 保留最近轮次；apply 后清理由此变空的目录；重复执行幂等。

## 目录

```
.github/workflows/release.yml   # 双 SDK 矩阵编译发布
package/luci-theme-ap-wds-ztjm/ package/ztjm-rpcd/ package/ztjm-role/   # 三包源码
resources-5.4/ resources-6.18/ # 固件仓按内核拉取（R190 隔离：5.4 只有 .htm、6.18 只有 .ut）
package/ztjm-role/files/etc/ztjm/ # R309 两内核插件管控清单（进 ztjm-role 包）
resources-5.4/firmware-config/ resources-6.18/firmware-config/ # R310 两仓配置快照（仅仓库层，不进包）
package/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt # R311 跨版本运行期探测（进 ztjm-role 包）
scripts/                       # local-check.sh / build-packages.sh
配置清单.md 修改日志.md 核验报告.md 修改原则.md 交付标准说明.md
全包内容清单.txt SHA256SUMS.txt Makefile VERSION
```

## R305 界面要点（接入类型图标与分色）
- **主机名前图标按接入类型**：无线用户=无线标识（蓝），有线用户=电脑标识（琥珀），两类不同色
- 有线/无线由桥 FDB 端口真值 + station dump 判定，查不到端口只算离线不编造
- 有线行「所属射频」显示「有线」，无源字段 `--` 且退出禁用
- 底部统计加「有线 x 台」；在线数含无线+有线，离线徽标不含已判有线的租约
- 10 列客户端卡、滑动查看、信号彩条、频段统计、迷你真实波形全保留

## R304 界面要点（参考布局细化）
- **网口卡**：只显示实际网口速率与已连接，低于 1G 标红、已连接恒绿，不再显示 MAC
- **AP 射频**：「射频状态」大卡，2.4G 在左 / 5G 在右，各 9 行真值
- **客户端**：上下滑动查看未显示行，底部频段统计，信号按 RSSI 真值分档彩条
- **设备信息四宫格**按参考图口径；实时上下行改由「实时流量」卡头两个大数字 + 双色折线承载
- **WDS 参考移植**：本端/对端设备信息双卡、桥接状态 7 格、方位角、顶栏胶囊、侧栏固件、底部版权、Ping 对话框
- 原功能不删，只增加与改细节；去重不破（data-k 零重复、工具与模式切换各一套）

## R303 界面要点（合并需求）
- **三页统一组件**：设备型号大标题 + 本机 IP/主机名/MAC + 绿状态条 + 6 格指标 + 下载橙/上传青实时流量折线；工具一套；连接用户卡 10 列
- **实时上下行**取网桥/WAN 网口累计字节按 5 秒采样增量换算，零额外请求、不编造历史
- **去重**：相同数据项与按钮各只一处，模式切换只在后台侧栏，data-k 零重复
- **AP 双射频**：5G / 2.4G 双卡同序 9 行（含带宽、SNR），原「本机信息」整体换成 2.4G 无线信息
- **参考细节**：网口卡片网格、Ping 5 列、顶栏主题切换、按本机实际显示标注、侧栏版权；原功能全保留
- **登录页**：居中卡片、环形图标、密码显示/隐藏、浏览器建议，原字段与提交逻辑不删

## R302 界面要点
- **AP 连接用户卡**借鉴参考截图的客户端布局：在线/离线胶囊徽标、设备图标 + 名称/IP 双行、接入方式小图标、下载橙 / 上传青双色迷你趋势线、"展开全部在线客户端"按钮
- **显示的不能少**：原 8 列全保留，另增「信号」（RSSI）与「累计流量」（rx+tx 字节）两列真值，共 10 列；「退出」踢除与频段配色不变
- 波形由历次真实轮询的字节增量绘制（零额外请求、不编造历史）；在线/离线按租约与关联站点真值比对；纯 CSS 图标 + 内联 SVG，无图片无库

## R301 界面要点
- **深色彻底返修**：底层抗锯齿/字距改系统默认、分隔线提亮到 2.36:1 并改实线、高 DPI 保持 1px、全局不再有 <12px 文本、SVG 拓扑字放大；另附深色局部高清裁切图便于手机查看
- **CCQ / 链路容量取设备真实值**：由 `iw station dump` 的 tx packets/retries/failed 与 expected throughput 真实计数换算，不是空值也不是编造；垂直/水平为 UBNT 专有仍显示 `--`
- **搜索加入即锁定主端**：扫描结果带真实频点，选中后自动填入 SSID 并记住 BSSID/信道/频点；加入时固化，客户端 `option bssid` + `radio.channel` 锁定主端频率后 `wifi reload` 建链通信

## R300 界面要点
- **桥接后能测速**：工具行「测速」走能力检测，固件有 iperf3 且对端跑 `iperf3 -s` 时，单次 3 秒单流测本端↔对端无线链路吞吐（Mbps 真值）；缺条件会明确提示，不编造数值，本包不含测速二进制
- 双卡文字提亮加大、高对比配色；信号三色条改不透明红/黄/绿实色 + 未达到部分压暗 + 清晰游标，数值按信号档位着色
- 深浅色都做过 WCAG 对比度审计，正文类文本全部 ≥4.5:1

## R299 界面要点
- WDS「本端信息」与「对端信息」双卡严格同序同结构 7 行，逐行同基线；状态项（噪声底、垂直/水平、CCQ、链路质量/容量彩条）在「网桥链路拓扑」卡内，不撑歪双卡、不单独出窗

## R298 界面要点
- **不单独出状态窗**：SNR、TX/RX 速率在桥接状态条；噪声底、CCQ、链路质量/容量彩条在「本端信息」卡；7 项工具在「网桥链路拓扑」卡
- **连接用户 8 列**：无线用户名 / MAC / 连接频率 / 速率 / 连接时长 / 上传 / 下载 / 操作；上传下载为内核累计字节（用户视角），5G 蓝、2.4G 琥珀、6G 紫
- **约 10 行可视**：连接用户表与 Ping 结果都可上下滑动查看更多，表头固定；Ping 贴底才自动跟随
- **WDS 搜索四要素**：SSID / MAC 地址 / 设备型号 / 信号值；扫描完成自动填入最像 WDS 组的 SSID，中文能识别也能加入
- 设备型号只在上游广播了明文信息时才显示真值，否则 `--`；SSID 按 802.11 的 32 字节上限

## R297 界面要点
- **系统后台**：菜单、模式选择三按钮、工具全在左侧；只有后台可以切 WDS 主 / WDS 客户端 / AP
- **AP / WDS 两页**都有运行时长与 Ping 窗口（IP 输入、开始/停止、平均/抖动/丢包）；WDS 页自动取对端 IP
- **连接用户**：无线用户名 / MAC / 连接频率 / 速率 / 连接时长 / 退出按钮，数据来自 station dump + 租约反查
- **扫描加入保存前要输入系统登录密码**（`data-ztjm-syspass`），密码只走 ubus stdin 或 CGI POST body
- **WDS 无线链路状态**：中文 airOS 风格（信号强度、噪声底、SNR、CCQ、TX/RX 速率、链路质量彩条、7 项工具）
- AP 与 WDS 界面互不出现对方入口，也不显示对方状态

## 搜索上游 WDS 组（R295）
- WDS 界面点「搜索无线 / WDS 组」→ 列出附近 SSID（标「疑似 WDS 组」）→ 点结果选中 → 填上游新密码（只改过 SSID 就留空）→ 点「填入密码并切换为 WDS 客户端」
- 新 SSID/密码写入 `/etc/config/ztjm`，强制重灌 WDS 客户端模板并 wifi reload，30 秒未确认自动回滚
- 只在点击时扫描一次、零轮询、不新增依赖；ubus 不通自动走 CGI 兜底

## 运行原则（R294 合并口径）
- **透明网桥 = WDS 无线桥接**：mac80211 4-address WDS 纯二层桥，不跑 relayd/NAT
- **点开 AP / WDS 主 / WDS 客即收敛**：关本机 DHCP 服务端（含 DHCPv6/RA/NDP）、关防火墙、关 IPv6、开 br-lan STP、停没用的常驻服务；只停服务不卸载包
- **WDS 关 2.4G 只 5G 桥接；AP 双频合一**（同 SSID 同密）
- **无线 DHCP Snooping**：AP 拦无线侧私开 DHCP，WDS 自动放行 5G trusted 上行，客户端下用户正常拿上游 IP；`ebtables`/`nft` 能力检测，工具缺失则降级不下规则
- 可用 `uci set ztjm.global.dhcp_snooping=0` 关闭；`snooping_engine`、`trusted_ports` 可覆盖

## 上游对齐（R292）

- 更新器按上游清单契约：tag/published_at/三包 sha256+size 齐才动，成功缓存 5 分钟、失败冷却 1 分钟、装后核对、资产 `?v` 缓存标识
- 版本适配按能力检测（`matchMedia`/`localStorage`），不嗅探 UA/版本/内核；亮暗在 CSS 之前定色
- 稳定 SDK、不引入 `+ucode` 依赖（避开上游 #715 装不上陷阱）；不写 `mediaurlbase`（R190 约定）
- 纯 CSS 矢量界面，零二进制壁纸图，天然高清、不占闪存

## 口径与边界

- 界面数值全部实测，取不到 `--`；距离只按两端坐标算，禁用 RSSI 估距；速率只取协商速率
- 5.4 与 6.18 口径隔离：5.4 QSDK 11axa/HE80，6.18 主线 HE160；本包不写死无线速率口径
- **无线/有线满速、WDS 桥接稳定、内核内存与长期不死机由两个固件仓的驱动/NSS/QSDK/内核决定**；
  本仓三包 noarch 不带内核模块，只优化自身前端渲染与 CGI 开销，不对硬件吞吐做保证
- `wifi reload` 断链 1~2 分钟属 WDS 4addr 固有；CI 未在真实 runner 跑过，二进制 ipk/apk 由 CI 出
- 仅做 UBNT 界面**风格参考**，不使用其商标 / 图标 / 配色；UBNT / UniFi 是 Ubiquiti Inc. 商标，
  本仓库与其无任何关联或授权。仅供研究与个人学习、自己编译固件使用，**不得用于商业活动**
