# R437 · 系统更新通道与 UBNT 皮菜单图标：两仓分工意见

> 主题仓只出主题/界面/菜单/覆盖层与接线主件；固件仓负责编译产物与刷机入口，本轮两仓约定文件零改动，只按既有接线补丁生效。

## 一、固件仓持续编译 → 系统更新
- 主题仓在真后台 menu.d 挂「⬆ 系统更新（刷写固件）」→ 纯重定向视图 → LuCI 原生 `admin/system/flash`，**固件仓不需要加页面/接口**。
- `sysupgrade.bin`（SYS 包）由用户在 LuCI 备份/升级页选入刷写；`factory.ubi`（UBOOT 包）走 U-Boot 救援页「固件更新」，救援页只写 UBI 系统镜像、不认厂商升级包（厂商包先离线拆包取 UBI）。
- 主题是编译期解包进 `files/` 的形态，不是 opkg/apk 注册包 → Attended Sysupgrade 不会 "Impossible package selection"；请继续**不要**在固件仓用 `opkg install` / `apk add` 装主题，也不要 `apk upgrade` 升主题。
- 保留配置升级由主题仓 `lib/upgrade/keep.d/ztjm` 带全套主题资源；固件仓不用另写 keep 清单、不改 sysupgrade 配置。

## 二、UBNT 皮左侧菜单彩色图标
- 主题包随包 `www/luci-static/ztjm/ztjm-menu-icons.css`（9 色 9 枚线性 SVG，纯 `::before` 覆盖层）。
- 两仓接线主件 `nwrt/scripts/ci/ztjm-install-suite.sh` 的 R437 段：解包后**幂等追加**到 `files/www/luci-static/ubnt/cascade.css` 末尾，标记 `ZTJM_R437_MENU_ICONS` 判重。
- 约束：不注入 `*.ut`（R109 模板损坏教训）、不改 `mediaurlbase`、不改固件仓 ubnt 皮原文件内容以外的任何配置；覆盖层只追加一段 CSS。
- 装配树实桩（第 43 项）真跑两主件并断言追加成功；第 146 项护栏验 9 色 9 图标与浏览器 `::before` 真渲染。

## 三、上行依赖
- 升级页 `admin/system/flash` 由 LuCI 原生提供，两仓保持 `luci-base` 相关组件编入即可；若某内核改用 `attendedsysupgrade`，覆盖层已含该 href 的琥珀上箭头映射，菜单无需改。
- 刷机前留另一系统槽；首次 factory 不勾保留配置；别 `apk upgrade`。
