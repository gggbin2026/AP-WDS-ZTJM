# 累计补丁包 · R412（唯一补丁交付物）

## 核验结果
已核验台账：R381 共 1 个补丁包未提交（R381 累计补丁（待上传））。本次累计补丁已把这些轮次与 R412 的改动一并叠加，只传本次这一个补丁包即可，不需要再单独传前几次。 基线 R357 保守未推进时，基线到当前轮的未覆盖项也一并在本包内。

> 已核验：R381 累计包尚未单独提交；R382~R404 由本次 R405 累计补丁一并覆盖。基线保守保持 R357，本次唯一累计补丁已把 R381~R405（含 R405 架构重构：每内核三模式主题包 / 配置全归固件仓 / 界面与后台互进无切换 / 六包发布链 / 全仓修复日志与 README 去歧义 / 三包分模式架构总纲与两仓对接意见、6.18 无无线根修、采纳 5.4 建议补 package-manager 候选、两后台合一、#59 missing separator 根修与第 110 项前窗合仓验收、#58 自伤断言根修、#57 编译失败收口、逐行核验优化、WDS 点测速即出真值、主件补写前置、装后契约自检、文件传输入口、双零归一、boot 分段容错、wifi config 无线兜底、装包零 clash、CN、上海时区、浏览器时间不回弹、AP+MAC）与基线到现行未覆盖项一并叠加，只传本次这一个补丁包到主题仓即可；需推 v* 重跑。R405 起现行发布物为 3 ipk + 3 apk 共六个模式主题包，历史 ztjm-suite 合包与切换引擎仅作归档源码不产出。本轮未动接线主件，6.18 主件沿用 R396 的 sha 95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1 与 ci-gate 锚点；5.4 仓零脚本覆盖；两仓文件零改动。 【R410 编号口径消歧】累计包标签「累计至R410」= 唯一日志最新补记轮次，R406~R410 为 R405 架构后就地补记、随同一累计包叠加，不单独登记轮次；台账轮次 R405 = 基线工作目录名（仅用于 diff 基线），不是补丁版本。包版本 = Makefile 的 PKG_VERSION（编译时由自动版本号改写为 Release tag v1.0.x）；6.18 仓「R406 六段式」是固件镜像命名轮次，与本包标签互不套用。 【R411】卡顿归因：主题仓探测让首屏（finish 后触发、超时 1200），慢 CGI 桩首屏 1716→396ms；固件仓意见单 R411 核 LuCI CGI/ztjm-data 命令/uhttpd/整机资源。 【R412】精简/有线无线/桥接/满速全归固件仓；主题包 11 文件轻量、零逻辑改动，仅清 R397 测速过期口径并写明能力归固件仓；意见单 R412 含别裁/可减清单、判据与验收串。

## 口径
- 基线：`R357`（最后一次已上传全包对应轮次）→ 当前轮：`R412`
- 累计 = diff(基线, 当前轮) 的 **89 个改动 + 107 个新增**，另叠加线上不符项强制补齐（见下），按 zip 内相对路径覆盖到系统/仓库即可，**等价于把前几次未上传补丁逐轮打完**。
- **编号口径**：标签里的 `R412` = 唯一日志的最新补记轮次（R406~R410 为 R405 架构后的就地补记，已随本包一并叠加）；台账轮次 `R405` = 基线工作目录名，仅用于 diff 基线，不是补丁版本。包版本是 Makefile 的 `PKG_VERSION`（编译时由自动版本号改写 / Release tag `v1.0.x`）；6.18 仓「R406 六段式」是**固件镜像命名轮次**，与本包标签互不套用。
- 包内只有仓库真实文件 + 本索引；无每轮单独小补丁、无嵌套 zip。
- 上传状态以台账 `scripts/patch-ledger.json` 为准：用户确认上传后用 `--mark-uploaded <轮次>` 推进；本环境无法查询线上真实上传，未确认即按"未提交"保守叠加。

## 改动文件
```
.github/workflows/release.yml
README.md
SHA256SUMS.txt
firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh
firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh
firmware-integration/README.md
firmware-integration/出厂配置口径-R326.md
firmware-integration/职责边界-R327.md
package/luci-theme-ap-wds-ztjm/Makefile
package/luci-theme-ap-wds-ztjm/files/etc/uci-defaults/30_luci-theme-ap-wds-ztjm
package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/admin.htm
package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/ap.htm
package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/wds.htm
package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/admin.htm
package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm
package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css
package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js
package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/wds.htm
package/ztjm-i18n-zh-cn/files/etc/uci-defaults/32_ztjm-i18n-zh-cn
package/ztjm-role/Makefile
package/ztjm-role/files/etc/config/ztjm
package/ztjm-role/files/etc/uci-defaults/30_ztjm-role
package/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt
package/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf
package/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf
package/ztjm-role/files/usr/lib/rpcd/acl.d/ztjm.json
package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js
package/ztjm-role/files/usr/sbin/ztjm-role
package/ztjm-role/files/usr/sbin/ztjm-update
package/ztjm-role/files/www/cgi-bin/ztjm-role
package/ztjm-rpcd/Makefile
package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
package/ztjm-suite/Makefile
package/ztjm-suite/files/etc/hotplug.d/iface/99-ztjm-lan-fallback
package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard
package/ztjm-suite/files/usr/lib/ztjm/ztjm-postinst.sh
package/ztjm-suite/files/www/cgi-bin/ztjm-entry
package/ztjm-suite/files/www/luci-static/ztjm/login.htm
resources-5.4/resources/luci-static/ztjm/admin.htm
resources-5.4/resources/luci-static/ztjm/ap.htm
resources-5.4/resources/luci-static/ztjm/css/cascade.css
resources-5.4/resources/luci-static/ztjm/js/ztjm.js
resources-5.4/resources/luci-static/ztjm/wds.htm
resources-6.18/resources/luci-static/ztjm/admin.ut
resources-6.18/resources/luci-static/ztjm/ap.ut
resources-6.18/resources/luci-static/ztjm/css/cascade.css
resources-6.18/resources/luci-static/ztjm/js/ztjm.js
resources-6.18/resources/luci-static/ztjm/wds.ut
scripts/fetch-build-asset.sh
scripts/gen-cumulative-patch.py
scripts/gen-release-notes.sh
scripts/local-check.sh
scripts/patch-ledger.json
scripts/sign-release.sh
scripts/verify-config-editor.sh
scripts/verify-cumulative-patch.sh
scripts/verify-default-passwd-guard.sh
scripts/verify-display-chain.sh
scripts/verify-docs-consistency.sh
scripts/verify-factory-defaults.sh
scripts/verify-firmware-integration.sh
scripts/verify-glass-ui.sh
scripts/verify-integration-paths.sh
scripts/verify-kernel-format-separation.sh
scripts/verify-legacy-ip-fallback.sh
scripts/verify-ownership-and-dedup.sh
scripts/verify-package-naming.sh
scripts/verify-public-usage.sh
scripts/verify-r317.sh
scripts/verify-r333-consolidation.sh
scripts/verify-r334-modes-and-htmode.sh
scripts/verify-r335-ntp-correction.sh
scripts/verify-r339-ownership-perf.sh
scripts/verify-readme-front.sh
scripts/verify-release-magic.sh
scripts/verify-release-notes.sh
scripts/verify-single-log.sh
scripts/verify-single-package.sh
scripts/verify-standalone-install.sh
scripts/verify-triple-repo-crosscheck.sh
scripts/verify-ui-entry-routing.sh
scripts/verify-ui-entry.sh
scripts/verify-version-adapt.sh
scripts/verify-version-band.sh
scripts/ztjm-latest-fetch.sh
交付包命名约定.md
修改日志.md
全包内容清单.txt
清空重建说明.md
```

## 新增文件
```
docs/R405-三模式与取数总览表.md
docs/R405-主题仓职责与取数调用边界.md
docs/R408-普通系统一次性安装口径.md
docs/screenshots/R405-AP界面-深色.png
docs/screenshots/R405-WDS主界面-深色.png
docs/screenshots/R405-WDS客界面-深色.png
docs/screenshots/R405-总览表.png
docs/screenshots/R405-系统后台-深色.png
docs/screenshots/README.md
docs/三包分模式架构-现行口径.md
firmware-integration/R404-6.18固件仓修复意见.md
firmware-integration/R405-分模式三包对接意见.md
firmware-integration/R406-六段式命名建议-主题仓逐条处置.md
firmware-integration/R407-刷机后接线与取数依赖核验表.md
firmware-integration/R409-5.4WDS主实机意见.md
firmware-integration/R411-卡顿归因与固件仓意见.md
firmware-integration/R412-精简优化与有线无线桥接满速意见.md
firmware-integration/备份配置差异对照-R384.md
firmware-integration/最新配置与设置清单-R384.md
firmware-integration/最新配置与设置清单-R385.md
firmware-integration/最新配置与设置清单-R386.md
firmware-integration/零命令安装-两仓各一文件建议-R383.md
package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/themes/ztjm/footer.htm
package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/themes/ztjm/header.htm
package/ztjm-suite/files/usr/lib/lua/luci/view/themes/ztjm/footer.htm
package/ztjm-suite/files/usr/lib/lua/luci/view/themes/ztjm/header.htm
package/ztjm-suite/files/usr/lib/ztjm/ztjm-install-settle.sh
package/ztjm-suite/files/usr/sbin/ztjm-fix-ui
package/ztjm-theme-ap/Makefile
package/ztjm-theme-ap/files/www/cgi-bin/ztjm-entry
package/ztjm-theme-ap/files/www/luci-static/ztjm/admin.htm
package/ztjm-theme-ap/files/www/luci-static/ztjm/ap.htm
package/ztjm-theme-common/files/etc/ztjm/i18n/zh-cn.json
package/ztjm-theme-common/files/usr/lib/ztjm/ztjm-entry-index.html
package/ztjm-theme-common/files/usr/share/luci/menu.d/ztjm-zh-cn.json
package/ztjm-theme-common/files/www/cgi-bin/ztjm-data
package/ztjm-theme-common/files/www/luci-static/ztjm/css/cascade.css
package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js
package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm
package/ztjm-theme-common/files/www/ztjm.html
package/ztjm-theme-wds-client/Makefile
package/ztjm-theme-wds-client/files/www/cgi-bin/ztjm-entry
package/ztjm-theme-wds-client/files/www/luci-static/ztjm/admin.htm
package/ztjm-theme-wds-client/files/www/luci-static/ztjm/wds.htm
package/ztjm-theme-wds-master/Makefile
package/ztjm-theme-wds-master/files/www/cgi-bin/ztjm-entry
package/ztjm-theme-wds-master/files/www/luci-static/ztjm/admin.htm
package/ztjm-theme-wds-master/files/www/luci-static/ztjm/wds.htm
scripts/__pycache__/sign-release.cpython-312.pyc
scripts/check-makefile-tabs.py
scripts/verify-any-openwrt-e2e.py
scripts/verify-any-openwrt-install.sh
scripts/verify-firstboot-chain.sh
scripts/verify-firstboot-login-flow.sh
scripts/verify-full-repo-wording.sh
scripts/verify-install-requirements.sh
scripts/verify-offline-boot-ip.sh
scripts/verify-offline-install.sh
scripts/verify-page-by-page.sh
scripts/verify-r368-boot-entry.sh
scripts/verify-r369-boot-selfcheck.sh
scripts/verify-r370-field-fixes.sh
scripts/verify-r371-two-repo-advice.sh
scripts/verify-r372-ports-and-login.sh
scripts/verify-r373-cookie-and-band.sh
scripts/verify-r374-luci-theme-template.sh
scripts/verify-r375-luci-boundary.sh
scripts/verify-r376-lan-landing-selfheal.sh
scripts/verify-r377-force-overwrite.sh
scripts/verify-r378-dualband-radio.sh
scripts/verify-r379-login-handoff.sh
scripts/verify-r380-entry-runtime-guard.sh
scripts/verify-r381-e2e-install.sh
scripts/verify-r382-apk-trust.sh
scripts/verify-r383-zero-command-install.sh
scripts/verify-r384-baseline-align.sh
scripts/verify-r385-ui-and-unsaved-guard.sh
scripts/verify-r386-mode-switch-reboot-prompt.sh
scripts/verify-r387-extra-ip-dedup.sh
scripts/verify-r388-package-size.sh
scripts/verify-r389-two-repo-e2e.py
scripts/verify-r390-54-path-scope.sh
scripts/verify-r391-fix-ui.sh
scripts/verify-r392-luci-skin.sh
scripts/verify-r393-five-fixes.sh
scripts/verify-r394-618-runtime.sh
scripts/verify-r395-ui-smooth.sh
scripts/verify-r396-any-system-install.sh
scripts/verify-r397-speed-ready.sh
scripts/verify-r398-ui-config-polish.sh
scripts/verify-r399-ci-build-gates.sh
scripts/verify-r400-ci-rootfix.sh
scripts/verify-r401-makefile-tabs.sh
scripts/verify-r401-preflight-e2e.sh
scripts/verify-r402-unified-backend.sh
scripts/verify-r404-wireless-landing.sh
scripts/verify-r405-mode-packages.sh
scripts/verify-r406-naming-boundary.sh
scripts/verify-r407-wiring-materials.sh
scripts/verify-r408-any-openwrt-once-install.sh
scripts/verify-r409-admin-tab-clarity.sh
scripts/verify-r410-cumulative-label.sh
scripts/verify-r410-one-backend-runtime.sh
scripts/verify-r411-perf-attribution.sh
scripts/verify-r412-slim-perf-boundary.sh
scripts/verify-ui-wording.sh
scripts/ztjm-install-offline.sh
```

## 线上不符项强制补齐（R365）
以下文件与线上清单 sha 不符或线上缺失，本包一并带上，覆盖后 `sha256sum -c` 全过：
```
docs/screenshots/AP界面-浅色.png
docs/screenshots/AP界面-深色.png
docs/screenshots/WDS界面-浅色.png
docs/screenshots/WDS界面-深色.png
docs/screenshots/上联拓扑卡-局部高清.png
docs/screenshots/信号三色条-局部高清.png
docs/screenshots/登录页.png
docs/screenshots/系统后台-深色.png
package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/ap.htm
package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm
package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
package/ztjm-suite/files/etc/hotplug.d/iface/99-ztjm-lan-fallback
package/ztjm-suite/files/www/cgi-bin/ztjm-entry
resources-5.4/resources/luci-static/ztjm/ap.htm
resources-5.4/resources/luci-static/ztjm/css/cascade.css
resources-6.18/resources/luci-static/ztjm/ap.ut
resources-6.18/resources/luci-static/ztjm/css/cascade.css
scripts/verify-build-cache.sh
scripts/verify-display-chain.sh
scripts/verify-kernel-format-separation.sh
scripts/verify-package-naming.sh
scripts/verify-post-cover.sh
scripts/verify-public-usage.sh
scripts/verify-r335-ntp-correction.sh
scripts/verify-r339-ownership-perf.sh
scripts/verify-single-log.sh
scripts/verify-standalone-install.sh
scripts/verify-ui-entry-routing.sh
```

## 删除项（累计补丁不删文件，供核对）
```
（无）
```

## 用法
**只把本 zip 内文件按相对路径覆盖上传一次即可**；全包仍可单独用于清空重建。完成后可调
`python3 scripts/gen-cumulative-patch.py --mark-uploaded R405` 把台账推进到本轮，
下次累计补丁从本轮重新开始算。
