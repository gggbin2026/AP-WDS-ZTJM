# ztjm 主题仓 对接说明（固件仓侧）
- 编译进固件: 用 patches-for-firmware-repo/ztjm-fetch-by-kernel.sh.example 浅克隆, 按内核取分支 6.18 / 5.4
- 6.18 目录只放 ucode(.ut), 5.4 目录只放 Lua(.htm/.htm); 拉取脚本对 6.18 目录做 .htm 残留断言
- mediaurlbase 由固件侧 luci-fix 设置; 主题 uci-defaults 仅单独装包时生效, 可被 /tmp/ztjm-skip-mediaurl 让位
- apk 装完跑 ztjm-apk-unpin.sh 解除 world 钉住
- 无新增常驻/定时(ztjm-autoupdate 已改为手动)
