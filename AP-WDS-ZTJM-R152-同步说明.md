# AP-WDS-ZTJM 主题仓 · R152 同步说明

把本目录 4 个文件覆盖到主题仓同名路径即可，**不动 Makefile / release.yml / sync.yml / autoupdate**。

- `主题包源码-6.18/resources/ubnt-dark.css`：同步 R152 登录输入框铺满皮段（含 R151 全部修复）
- `主题包源码-6.18/resources/index-ap.html` / `index-wds.html`：同步 R152 扫描大面板样式 +
  `nwSyncRoleIp()` 角色 IP 联动（装包后不会把固件 R152 修复覆盖回去）
- `package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/cascade.css`：追加
  `R152-UBNT-LOGIN-FIELD` —— 主题 feed 生效后 `mediaurlbase=/luci-static/ztjm`，
  固件仓 `ubnt-dark.css` 不再加载，故主题 CSS 自带同一套登录字段修复（纯 CSS、零 #fff、不改模板）

主题仓《满屏自适应不缩放-原则与清单》第二节已实读记录「6.18 登录页输入框太短 =
CSS 覆盖没带 !important 被原生两列压过」，本同步即该结论的落地。

以后改观感只推主题仓；固件仓编译期由 `src-git ztjm` 拉 apk 口径主题，
拉不到只 warning 不拦编译，设备端可用「检查主题更新」就地换皮。
