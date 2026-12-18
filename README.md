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

## 目录

```
.github/workflows/release.yml   # 双 SDK 矩阵编译发布
package/luci-theme-ap-wds-ztjm/ package/ztjm-rpcd/ package/ztjm-role/   # 三包源码
resources-5.4/ resources-6.18/ # 固件仓按内核拉取（R190 隔离：5.4 只有 .htm、6.18 只有 .ut）
scripts/                       # local-check.sh / build-packages.sh
配置清单.md 修改日志.md 核验报告.md 修改原则.md 交付标准说明.md
全包内容清单.txt SHA256SUMS.txt Makefile VERSION
```

## 口径与边界

- 界面数值全部实测，取不到 `--`；距离只按两端坐标算，禁用 RSSI 估距；速率只取协商速率
- 5.4 与 6.18 口径隔离：5.4 QSDK 11axa/HE80，6.18 主线 HE160；本包不写死无线速率口径
- **无线/有线满速、WDS 桥接稳定、内核内存与长期不死机由两个固件仓的驱动/NSS/QSDK/内核决定**；
  本仓三包 noarch 不带内核模块，只优化自身前端渲染与 CGI 开销，不对硬件吞吐做保证
- `wifi reload` 断链 1~2 分钟属 WDS 4addr 固有；CI 未在真实 runner 跑过，二进制 ipk/apk 由 CI 出
- 仅做 UBNT 界面**风格参考**，不使用其商标 / 图标 / 配色；UBNT / UniFi 是 Ubiquiti Inc. 商标，
  本仓库与其无任何关联或授权。仅供研究与个人学习、自己编译固件使用，**不得用于商业活动**
