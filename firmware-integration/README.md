# R329 · 两固件仓接入补丁（编译进固件用，现行口径）

本目录是**给两个固件仓覆盖用的接线补丁**，主题仓 `resources-*/firmware-config/` 快照一行未改。覆盖后编译期拉主题仓 **单包 `ztjm-suite`** 解包进 `openwrt/files/`，刷机后就是 UBNT 灰主题（R324）、12 页界面、**2 个去重后仪表盘**（R327）、双路径取数、登录门禁、R326 出厂配置与 **R328 可改可存配置编辑器**。

## 覆盖映射

| 本目录文件 | 覆盖到固件仓 |
|---|---|
| `5.4/nwrt/scripts/ci/ztjm-install-suite.sh` | **新增** `nwrt/scripts/ci/ztjm-install-suite.sh`（单包 ipk 接入主件） |
| `5.4/nwrt/scripts/ci/sync-ztjm-theme.sh` | **替换** 同名 R183 脚本（保留 `--device/--profile/--strict` 签名；不再删 `ap.htm`/`wds.htm`） |
| `6.18/nwrt/scripts/ci/ztjm-install-suite.sh` | **新增** `nwrt/scripts/ci/ztjm-install-suite.sh`（单包 apk 接入主件） |
| `6.18/nwrt/scripts/ci/ztjm-fetch-apk.sh` | **替换** 同名 R170 脚本（保留 `ZTJM_PKG_TAG`/`ZTJM_PKG_STRICT` 环境变量） |

## build.yml 加一步（两仓各一，Assemble files 之后、镜像打包之前）

5.4 仓：
```yaml
- name: ZTJM 单包接入（现行 R329）
  run: |
    ZTJM_FIRMWARE_PROFILE="${{ matrix.profile || 'wds' }}" \
    ZTJM_STRICT=1 \
      sh nwrt/scripts/ci/sync-ztjm-theme.sh --profile "${{ matrix.profile || 'wds' }}" --strict
```

6.18 仓：
```yaml
- name: ZTJM 单包接入（现行 R329）
  run: |
    ZTJM_STRICT=1 MODE="${{ matrix.mode || 'wds' }}" \
      sh nwrt/scripts/ci/ztjm-fetch-apk.sh
```

也可以直接用主件（不经过替换版）：
```sh
ZTJM_STRICT=1 ZTJM_FILES=openwrt/files sh nwrt/scripts/ci/ztjm-install-suite.sh
```

`ztjm-install-suite.sh` 会自行取主题仓 `scripts/ztjm-latest-fetch.sh`（本地仓内路径优先，否则 raw.githubusercontent 固定入口），走 `latest-release.json` 固定资产清单；离线自检/装配树实桩用 `ZTJM_LOCAL_PKG=<包路径>` 跳过联网。

## 为什么这样就能"刷机后是我们的主题/界面/配置"

1. 不再拼 `TAG=v$VER`、不再认旧三包名 → 主路径真正拉到 `ztjm-suite_<v1.0.<run>>-r1_all.ipk` / `ztjm-suite-…apk`；
2. 解包进 `files/` 后按 **26 项装机映射**逐项断言（12 页 / CSS / JS / 控制器 / uci-defaults / 两个 CGI / `/etc/config/ztjm` / 策略 / keep.d / 登录页 / 自愈脚本），缺一 `ZTJM_STRICT=1` 判红拒编，不再"静默回退 vendor 旧快照还显示编译绿"；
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

完整结论见 `../三仓交叉核验与确定答案-R329.md`：三仓各自要改/不许改/谁负责、满速精简不卡顿不死机的证据链、注入链路、模式保持、出厂写死但可改可存、防下次改错的护栏清单。**给两仓的确定答案**：

1. 5.4 仓：覆盖 2 份接线脚本，`build.yml`（唯一入口 `.github/workflows/build.yml`，仓根旧副本 R198 已停用）在 Assemble files 之后加**一步**调用，`ZTJM_STRICT=1`；不再维护 `install-ztjm-pkgs.sh` 等第二套 ztjm 脚本。
2. 6.18 仓：覆盖 2 份接线脚本，同样加**一步**；`theme-ztjm.fragment` 的 feed 主题包路（`CONFIG_PACKAGE_luci-theme-ztjm=y`）**不要与单包解包同时写出**，否则同路径双写、后写者覆盖，版本不可追溯。
3. 两仓：`.config`/seed/fragment/variant 裁剪、驱动/BDF/ART/NSS、少量开机脚本（LED 状态机、无线 bringup、S18/S99 index_page、legacy 角色标记、mediaurlbase 单写者）之外，**不再写任何主题/界面/配置/脚本**。

## 铁律与边界

只下载 + sha256 校验 + 解包进 `files/`；不 `apk add`、不 `opkg install`、不写 uci、不改 `.config`、不写 mediaurlbase、不碰 wireless/mode/index_page、不删界面页、不启服务。真编译/真刷机仍需你在两仓推 CI 后实测；本仓实证为装配树逐项落地 + 模式继承桩 + 本地浏览器实渲，详见 `双固件仓接入核验与模式状态保持.md` 与 `双固件仓接入实桩报告.json`。
