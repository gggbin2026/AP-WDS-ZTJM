# R190 主题仓 ↔ 固件仓 对接约定

## 你定的四件事, 这边已落地
1. 分支: 建 6.18 / 5.4 两分支(或 tag), 固件按内核取; 默认分支只作兜底, 内含 resources-6.18/ 与 resources-5.4/ 两个目录, 不混装. 映射见 BRANCH-MAP.json
2. 仓根可识别: 仓根有 package/luci-theme-ap-wds-ztjm/Makefile, 并给了仓根 Makefile 软链. 固件侧仍建议走"浅克隆直取 resources"(见 patches-for-firmware-repo/), 不依赖 feeds 布局
3. 两条路分离: 编译进固件 = 只放静态资源+脚本, 不装设 mediaurlbase 的 uci-defaults; 单独装 ipk/apk 才带 30-luci-theme-ztjm. 固件侧 luci-fix 独占 mediaurlbase 写权
4. apk 钉住: 装完跑 usr/lib/nwrt/ztjm-apk-unpin.sh 解除 world 钉住, 幂等

## 覆盖顺序(固件仓侧)
inject-rootfs.sh 最后跑, ztjm 资源落在 ubnt 之后; 断言按"有 ztjm 就查 ztjm", 并额外查 6.18 目录无 .htm(Lua)残留.
编译期不带 ztjm-autoupdate(零新增常驻/定时器); 单独装包才有, 且为纯手动.

## 分支内容
- 6.18: ucode 模板 + 静态资源, 不得有 .htm
- 5.4:  Lua 模板(.htm) + 静态资源
