# R182 NWR T 主题 — 编译 / 安装 / 他人拉取

## 内核无关说明
主题是用户态(Lua/JS/CSS)，不含内核代码，5.4 与 6.18 内核都能用。
分叉的是包管理器：24.10 及更早=opkg(.ipk)；25.12+=apk(.apk，opkg 已移除)。

## 路A：files/ 叠加（任何仓库通用，最稳）
cp -a R182/files/. 你的openwrt源码根/
然后照常 make。刷机自带样式与默认主题。

## 路B：标准主题包（可勾选、可出包）
cp -a R182/theme/luci-theme-nwrt feeds/luci/themes/   # 或 package/
./scripts/feeds update -a; ./scripts/feeds install -a
make menuconfig  # LuCI→Themes→<*> luci-theme-nwrt (*=编进固件 M=只出包)
make package/luci-theme-nwrt/compile V=s

## 路C：双线 CI
R182/.github/workflows/build-theme.yml 已配 24.10.4 + 25.12.5 矩阵，
push 即出 .ipk 与 .apk 两个产物；打 tag 自动发 Release 包。

## 路由器自安装/升级
sh R182/install-nwrt-theme.sh [包路径]   # 自动认 opkg/apk，装或升级
卸载: opkg remove luci-theme-nwrt / apk del luci-theme-nwrt

## 他人拉取编固件
git clone <本仓库> package/luci-theme-nwrt 即可，同上 menuconfig 勾选。

## 本版新增
- 左侧 6 枚纯 SVG 彩色渐变图标（icons.svg），不依赖字体
- 顶栏 .nw-clock 实时时钟
- 信号 .sig 五级色标；网口 .rate.g1(≥1G绿)/.sub1(<1G红) / .st 已连接恒绿
- .nw-scroll 可滚动表（AP 用户表 max 330px、Ping 230px，表头吸顶）
- Ping 控制条：默认 主→242 客→241，IP 可改，开始/停止
- html[data-nw-mode] / [data-nw-role] 控制 AP 无 WDS、WDS 不显 2.4G
