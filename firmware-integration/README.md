# R349 · 两固件仓接入补丁（路径已按线上仓库实读校准，覆盖后现行口径）

本目录是**给两个固件仓覆盖用的接线补丁**，主题仓 `resources-*/firmware-config/` 快照一行未改。覆盖后编译期拉主题仓 **单包 `ztjm-suite`** 解包进 `openwrt/files/`，刷机后就是 UBNT 灰主题（R324）、12 页界面、**2 个去重后仪表盘**（R327）、双路径取数、登录门禁、R326 出厂配置、**R328 可改可存配置编辑器**与 **R331 开机收敛链**（`S96ztjm-role`，按已存角色回灌、不切角色、不回滚用户值）。

## 覆盖映射

| 接线补丁内文件 | 覆盖到固件仓（去掉顶层仓标识前缀即目标仓相对路径） |
|---|---|
| **5.4 侧：零脚本覆盖** | 5.4 仓已推倒重建，现行接入是 `.github/workflows/build.yml` 第 125 行 `sh "$GITHUB_WORKSPACE/tools/fetch-ztjm-clean.sh"`，该脚本由 5.4 仓自维护并与仓内 `CHECKSUMS.sha256` 一致；**主题仓不再给 5.4 覆盖任何接线脚本** |
| `6.18/nwrt/scripts/ci/ztjm-install-suite.sh` | **覆盖** `nwrt/scripts/ci/ztjm-install-suite.sh`（主题仓 R348 A/B/C 现行主件，单包 apk 接入） |
| `6.18/nwrt/scripts/ci/ztjm-fetch-apk.sh` | **覆盖** `nwrt/scripts/ci/ztjm-fetch-apk.sh`（现行转发版，保持 `ZTJM_PKG_TAG`/`ZTJM_PKG_STRICT`） |

> 🔴 **R349 路径校准**：5.4 仓现行树是 `.github/workflows/build.yml` + `tools/` + `config/` + `assets/`，**没有 `nwrt/` 目录**；旧补丁的 `5.4/nwrt/scripts/ci/*` 覆盖过去只会成为不存在的目录下的死文件。主题仓 `firmware-integration/5.4/nwrt/scripts/ci/` 两份脚本仅作**仓内装配树实桩/历史归档**保留，不进接线补丁、不覆盖任何固件仓。6.18 仓 `nwrt/scripts/ci/` 路径未变（线上 `CHECKSUMS.sha256` 376 行与 `build.yml` 143/259 行实证），6.18 侧路径是对的。

## 覆盖后必须同时做的两件减法（R331 交叉核验新发现）

> 【历史段 · R349 注】以下两步早已完成，R339 起"不再有两件减法待办"；保留原文供追溯。
> 用户已按要求把 4 份接线脚本与全包覆盖到各自仓库。交叉核验发现：**只加新步骤、不删旧步骤，仍会旧皮后写覆盖 / 双写**。以下两步是确定答案的一部分，不是可选项。

1. **5.4 仓**：`.github/workflows/build.yml` 里**删掉/停用调用 `install-ztjm-pkgs.sh`（R196）的那一步**（它还会拉三旧 ipk → 404 静默回退 `vendor/ztjm-full` 写进 `openwrt/files/`，并调用 `harden-ztjm-ui.sh`）；`harden-ztjm-ui.sh` 的调用一并停用。前端负载加固已内置于主题仓 R324 双路径 + 链式排程 JS，锚点不会命中，它是死代码；它原本补的 `S96ztjm-role` 开机链**已由本接线主件 R331 接管**，停用不会断开机收敛。仓根 `vs010-build.yml` 是 R198 停用说明，别改它。
2. **6.18 仓**：**停用 build.yml 里写出 `theme-ztjm.fragment` 的 Theme feed step**（`CONFIG_PACKAGE_luci-theme-ztjm=y` feed 包路与单包解包进 `files/` 同路径双写，后写者覆盖、版本不可追溯）。`theme-ztjm.fragment` 文件留在仓里作历史，不写出即可。

自检命令（两仓各跑一次，应无输出）：
```sh
grep -n 'install-ztjm-pkgs\|harden-ztjm-ui' .github/workflows/build.yml   # 5.4 应为空
grep -n 'theme-ztjm.fragment' .github/workflows/build.yml                   # 6.18 应为空
```

## build.yml 现状（R349 实读，两仓都不用再加步骤）

- **5.4**：`.github/workflows/build.yml` 第 125 行已有 `sh "$GITHUB_WORKSPACE/tools/fetch-ztjm-clean.sh"`；该脚本按主题仓 R318 单包契约 + R346「24.10 opkg ipk 双容器」自洽拉包解包进 `openwrt/files/`，并写 `openwrt/files/etc/ztjm-pkgs-release`。仓根 `vs010-build.yml` 是停用说明，别改它。
- **6.18**：`.github/workflows/build.yml` 已有 `ztjm-prefetch-api.py` 离线桩 → `nwrt/scripts/ci/ztjm-fetch-apk.sh` → `nwrt/scripts/ci/ztjm-install-suite.sh` 链路，并在 143 行断言三件（主件/转发版/`ztjm-apk-extract-shim.py`）。**只需覆盖主件**，转发版/shim v2/build.yml 的 `chmod +x`/显式双传/`ZTJM_STRICT=1` 全不用动。

### 6.18 覆盖主件（可照抄，在 6.18 仓根执行）
```sh
unzip -o ZTZM-两固件仓接线补丁-*.zip -d /tmp/ztjm-fi
cp /tmp/ztjm-fi/6.18/nwrt/scripts/ci/ztjm-install-suite.sh  nwrt/scripts/ci/ztjm-install-suite.sh
cp /tmp/ztjm-fi/6.18/nwrt/scripts/ci/ztjm-fetch-apk.sh     nwrt/scripts/ci/ztjm-fetch-apk.sh
chmod +x nwrt/scripts/ci/ztjm-install-suite.sh nwrt/scripts/ci/ztjm-fetch-apk.sh
# 同步 nwrt/scripts/ci-gate.sh 里 6 处主件 sha 锚点（旧 R346 → 主题仓 R348 现行版）
NEW=$(sha256sum nwrt/scripts/ci/ztjm-install-suite.sh | awk '{print $1}')
sed -i "s/6debb210c75889092f4514570e0084c2c28a4e98555174106312c30b52dd51ca/$NEW/g" nwrt/scripts/ci-gate.sh
# 重算 CHECKSUMS.sha256（逐条与工作树自洽）
find . -type f -not -path './.git/*' -not -name CHECKSUMS.sha256 -print0 \
  | sort -z | xargs -0 sha256sum | sed 's|  \./|  |' > CHECKSUMS.sha256
sh nwrt/scripts/ci-gate.sh
```
> 转发版锚点 `6e82a22c…` 若也需同步，同法按 `sha256sum nwrt/scripts/ci/ztjm-fetch-apk.sh` 替换；不同步会让门禁 ⑯/㉑ / ⑬ CHECKSUMS 自洽判红。

也可以直接用主件（不经过替换版）：
```sh
ZTJM_STRICT=1 ZTJM_FILES=openwrt/files sh nwrt/scripts/ci/ztjm-install-suite.sh
```

`ztjm-install-suite.sh` 会自行取主题仓 `scripts/ztjm-latest-fetch.sh`（本地仓内路径优先，否则 raw.githubusercontent 固定入口），走 `latest-release.json` 固定资产清单；离线自检/装配树实桩用 `ZTJM_LOCAL_PKG=<包路径>` 跳过联网。

## 为什么这样就能"刷机后是我们的主题/界面/配置"

1. 不再拼 `TAG=v$VER`、不再认旧三包名 → 主路径真正拉到 `ztjm-suite_<v1.0.<run>>-r1_all.ipk` / `ztjm-suite-…apk`；
2. 解包进 `files/` 后按 **34 项装机映射**逐项断言（含 R331 `S96ztjm-role` 开机链与 R333 `hotplug` 回退脚本）（12 页 / CSS / JS / 控制器 / uci-defaults / 两个 CGI / `/etc/config/ztjm` / 策略 / keep.d / 登录页 / 自愈脚本），缺一 `ZTJM_STRICT=1` 判红拒编，不再"静默回退 vendor 旧快照还显示编译绿"；
3. 硬断言 `--uf-bg:#20242b`（UBNT 灰）、`var API = '/cgi-bin/ztjm-data'`（双路径）、`data-icon=`（侧栏图标），把"装进去的确实是新版"钉死；
4. `etc/ztjm-release` 追加 `ZTJM_SINGLE_PACKAGE=ztjm-suite` / `ZTJM_FIRMWARE_PROFILE` / 内核，编译日志和刷机后都能追溯来源。

## 不同工作模式（WDS 主 / WDS 客 / AP）怎么保持

- **不删模式页**：`--profile` 只写版本戳 `ZTJM_DEFAULT_ENTRY`，`ap.htm`/`wds.htm`/`admin.htm` 全保留；模式差异由运行期 `applyMode` 与真值显隐，编译期删页只会让侧栏 404。
- **模式真值在固件仓**：`/etc/vs010/role`（AP→`ap`，WDS→`master`）由 Assemble 写入；`/etc/vs010/profile` → `vs010-apply-config` 写 wireless；`/etc/vs010/mode` + S18/S99 决定 `index_page`；`mediaurlbase=/luci-static/ztjm` 单写者仍在固件仓。本补丁一个都不碰。
- **主题仓只继承**：`30_ztjm-role` uci-defaults 把 legacy 标记落成 `/etc/ztjm/role`；`ztjm-role boot`（`S96ztjm-role`，R200 补）按已存角色回灌配置，不切角色、不启回滚看门狗；`/etc/config/ztjm` 只在缺失时写默认，不抢系统配置；`keep.d/ztjm` 让 `/etc/ztjm/` 与 `/etc/config/ztjm` 随 `sysupgrade -c` 保留。
- **结论**：固件本身是 WDS 主时，覆盖补丁后主题照常进固件、机器仍是 WDS 主；页面上三个模式切换钮是用户主动切换用的，不会开机自己改角色。

## R326 出厂配置口径（新增）

两主件新增 4 条硬断言：`ssid_5g='WDS_AP'`、`ntp='172.10.10.254'`、`htmode_5g='HE160'`、`ntp_mode='client'`——单包解包进 `files/` 后逐条校验，装成旧 vendor 包即 `ZTJM_STRICT=1` 判红。

本轮出厂口径（R326，仍现行）：WDS 组 `WDS_AP`/`WDS123456`（2.4 关 / 5G 开），AP 双频 `AP`/`12345678`，两频 `28 dBm`、自动信道、只 AX（`11axa`/`11axg`）、5G `HE160`、2.4G `HE40`（兼容 20M）；NTP 客户端模式指 `172.10.10.254`、24 小时制；开机 LED 绿灯。`ztjm-role boot` 为**双分支**（R328）：出厂首次 force 回灌落口径，用户通过配置页改过（`/etc/ztjm/user-config`）后不 force、绝不回滚；不切角色、不起看门狗。刷机后 uci 是出厂口径，之后用户改的值永远优先。

**固件仓侧边界见 `出厂配置口径-R326.md`**：LED GPIO 执行、LuCI 系统时间显示、5.4 QSDK 是否真支持 160MHz 由两仓确认；主题仓只下发 uci 值、不伪造真值。IP/DHCP/防火墙/STP/Snooping/13 段 JSON/CI 等其它口径一行未改。

## R327 职责边界（配置与脚本全在主题仓）

**主题仓 = 全部主题 / 界面 / 配置 / 脚本的唯一真源；固件仓 = 精简满速稳定不死机固件 + 少量硬件相关开机脚本。** 详见 `职责边界-R327.md`：

- 本目录 4 份接线补丁由主题仓提供并维护；固件仓 `build.yml` 只加一行调用，不再维护 `install-ztjm-pkgs.sh` / `ztjm-fetch-apk.sh` / `sync-ztjm-theme.sh` / `harden-ztjm-ui.sh` 等第二套 ztjm 脚本；
- 出厂配置（`/etc/config/ztjm`、uci-defaults、keep.d、策略矩阵）、取数/切换引擎 CGI、中文资源、12 页界面、工具（扫描/Ping/测速）实现全部随单包进 `files/`，主题仓解决；
- 固件仓只管 SDK/.config/驱动/BDF/ART/NSS 编译链 + 少量开机脚本（LED 绿灯 GPIO、无线 bringup、S18/S99 index_page、legacy 角色标记、mediaurlbase 单写者）；
- 5.4 HE160 驱动支持、LED GPIO、LuCI 系统页时间格式仍属硬件/系统层，值与口径由主题仓给出，固件仓只做最小执行与实测确认。

## R328 配置编辑口径（两主件硬断言已覆盖）

两主件新增 4 条断言：`cfgget`/`cfgsave` 入口、`USERCFG` boot 双分支、页面 `data-cfg-dirty` 红徽。装进固件的如果不是 R328 新包，`ZTJM_STRICT=1` 直接判红拒编，避免"编译绿、刷机后配置改了保存不了/开机被回滚"。改 IP 到不同段给同段示例提示、未保存右上角红徽显示条数、点保存后再重启——全部由主题包前端 + 引擎实现，固件仓不参与。

## R329 三仓交叉核验（确定答案）

完整结论见 `../修改日志.md`：三仓各自要改/不许改/谁负责、满速精简不卡顿不死机的证据链、注入链路、模式保持、出厂写死但可改可存、防下次改错的护栏清单。**给两仓的确定答案**：

1. 5.4 仓：覆盖 2 份接线脚本，`build.yml`（唯一入口 `.github/workflows/build.yml`，仓根旧副本 R198 已停用）在 Assemble files 之后加**一步**调用，`ZTJM_STRICT=1`；不再维护 `install-ztjm-pkgs.sh` 等第二套 ztjm 脚本。
2. 6.18 仓：覆盖 2 份接线脚本，同样加**一步**；`theme-ztjm.fragment` 的 feed 主题包路（`CONFIG_PACKAGE_luci-theme-ztjm=y`）**不要与单包解包同时写出**，否则同路径双写、后写者覆盖，版本不可追溯。
3. 两仓：`.config`/seed/fragment/variant 裁剪、驱动/BDF/ART/NSS、少量开机脚本（LED 状态机、无线 bringup、S18/S99 index_page、legacy 角色标记、mediaurlbase 单写者）之外，**不再写任何主题/界面/配置/脚本**。

## R331 覆盖后交叉核验（确定答案）

完整结论见 `../修改日志.md`。**给两仓的确定答案：覆盖已完成，只补两件减法，其余不许改、全由主题仓处理。**

- 两仓已覆盖的 4 份接线脚本与 `build.yml` 一步**保持原样**，不再动；
- 只做上面「两件减法」（删 5.4 旧 `install-ztjm-pkgs.sh` / `harden` 步骤、停 6.18 Theme feed 写出）；
- **R339 现行口径**：固件仓已无主题配置/脚本，只是精简稳定固件；`uhttpd.main.index_page` 由主题包 `34_ztjm-entry-guard` 单写，切换/界面/配置/脚本全部由主题包实现。接线只做"拉包 → sha256 → 解包进 files/ → 34 项映射断言 → 版本戳"，不再有两件减法待办、不再依赖固件仓 S18/S99 或 legacy 角色标记。
- 两替换版 R331 起**默认严格**（忘传 `ZTJM_STRICT=1` 也不会静默回退旧皮）；两主件**自己补 `S96ztjm-role`** 并加进 34 项映射断言，停用固件仓 harden 不再断开机收敛；
- 两仓裁剪基线 / 长稳停服 / 驱动 NSS / 少量开机脚本 / legacy 标记 / `mediaurlbase` 单写者**一律不许改**；不再写任何第二套 ztjm 配置或脚本；
- 出厂配置**第一次写死、后续能改能存**（R326 + R328 双分支 + 用户标记），接线主件 R328 四条硬断言保证装进固件的不是旧包。


## R349 两仓路径实核验（线上 CHECKSUMS / build.yml / ci-gate 实读）

| 仓 | 现行分支 | 结构 | 主题接入真值 | 补丁该怎么给 |
|---|---|---|---|---|
| 5.4 | `main` | `.github/workflows/build.yml`、`tools/`、`config/`（`.config.vs010`）、`assets/`，**无 `nwrt/`** | `tools/fetch-ztjm-clean.sh`（R349 时点 `CHECKSUMS.sha256` = `bbdb0b10…`，仅作历史锚点登记；**现行以固件仓自身 `CHECKSUMS.sha256` 为准，不据此判当前一致性**，build.yml 第 125 行调用），拉 `ztjm-suite*.ipk` 解包进 files/ | **零脚本覆盖**；旧 `5.4/nwrt/scripts/ci/*` 全部撤回 |
| 6.18 | `h3c-magic`（`214d05a`） | `nwrt/scripts/ci/`、`nwrt/scripts/ci-gate.sh`、`CHECKSUMS.sha256`（376 行） | `nwrt/scripts/ci/ztjm-install-suite.sh` + `ztjm-fetch-apk.sh` + `ztjm-apk-extract-shim.py`（build.yml 143 行三件断言） | 两脚本覆盖到 `nwrt/scripts/ci/`；主件升 R348 A/B/C 版并同步 ci-gate 6 处 sha 锚点 + 重算 CHECKSUMS |

线上 6.18 仓当前主件 = 主题仓 R347 版（`8da5e495…`），主题仓现行 = R348 A/B/C 版（`9f937a9f…`）；`ci-gate.sh` 6 处主件锚点仍钉 `6debb210…`（R346 版），`CHECKSUMS.sha256` 也记 `6debb210…`。**覆盖后必须同步锚点并重算 CHECKSUMS**，否则门禁当场判红——这正是"路径对了但内容不同步"的坑。

接线补丁包内每个 `.sh` 去掉顶层仓标识前缀后，必须出现在对应仓线上 `CHECKSUMS.sha256` 的路径集合里；由自检第 61 项 `verify-integration-paths.sh` 钉死，防止下次又按旧位置出补丁。

## 接线补丁文件清单（唯一真值 · R349）

`ZTZM-两固件仓接线补丁-*.zip` 的**全部条目**就是下面 5 行；出包脚本与自检第 61 项都从本段解析，禁止临时往包里塞 `5.4/nwrt/scripts/ci/*`：

```text
README.md
出厂配置口径-R326.md
职责边界-R327.md
6.18/nwrt/scripts/ci/ztjm-install-suite.sh
6.18/nwrt/scripts/ci/ztjm-fetch-apk.sh
```

前 3 行是仓内说明（在主题仓 `firmware-integration/` 下，不覆盖固件仓任何文件）；后 2 行去掉 `6.18/` 前缀后覆盖到 6.18 仓 `nwrt/scripts/ci/`。**5.4 仓零覆盖**。

## 铁律与边界

只下载 + sha256 校验 + 解包进 `files/`；不 `apk add`、不 `opkg install`、不写 uci、不改 `.config`、不写 mediaurlbase、不碰 wireless/mode/index_page、不删界面页、不启服务。真编译/真刷机仍需你在两仓推 CI 后实测；本仓实证为装配树逐项落地 + 模式继承桩 + 本地浏览器实渲，详见 `修改日志.md` 与 `双固件仓接入实桩报告.json`。
