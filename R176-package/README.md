# luci-app-nwrtui（R176-UI-FULL）
## 编译
```
# 方式A：放入 OpenWrt 源码树
cp -r luci-app-nwrtui <openwrt>/feeds/luci/applications/
cd <openwrt> && ./scripts/feeds update -i && make menuconfig  # LuCI->Applications->luci-app-nwrtui
make package/luci-app-nwrtui/compile V=s
# 方式B：SDK
cp -r luci-app-nwrtui <SDK>/package/ && make package/luci-app-nwrtui/compile V=s
```
产物：bin/packages/*/luci/luci-app-nwrtui_1.0.0-r176-all.ipk
## 安装
opkg install luci-app-nwrtui_1.0.0-r176-all.ipk ; /usr/libexec/nwrtui-install.sh ; Ctrl+F5
## 回滚
opkg remove luci-app-nwrtui   # 原文件备份在 /etc/nwrtui-backup/
