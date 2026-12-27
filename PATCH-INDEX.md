# 累计补丁包 · R402（唯一补丁交付物）

## 核验结果
已核验台账：R381 共 1 个补丁包未提交（R381 累计补丁（待上传））。本次累计补丁已把这些轮次与 R402 的改动一并叠加，只传本次这一个补丁包即可，不需要再单独传前几次。 基线 R357 保守未推进时，基线到当前轮的未覆盖项也一并在本包内。

> 已核验：R381 累计包尚未单独提交；R382~R401 由本次 R402 累计补丁一并覆盖。基线保守保持 R357，本次唯一累计补丁已把 R381~R402（含两后台合一：单一入口 / 切换模式页签 / 高级设置页签 / 12 页同步 / 第 111 项护栏、#59 missing separator 根修与第 110 项前窗合仓验收、#58 自伤断言根修、#57 编译失败收口、逐行核验优化、WDS 点测速即出真值、主件补写前置、装后契约自检、文件传输入口、双零归一、boot 分段容错、wifi config 无线兜底、装包零 clash、CN、上海时区、浏览器时间不回弹、AP+MAC）与基线到现行未覆盖项一并叠加，只传本次这一个补丁包到主题仓即可；需推 v* 重跑。本轮未动接线主件，6.18 主件沿用 R396 的 sha 95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1 与 ci-gate 锚点；5.4 仓零脚本覆盖；两仓文件零改动。

## 口径
- 基线：`R357`（最后一次已上传全包对应轮次）→ 当前轮：`R402`
- 累计 = diff(基线, 当前轮) 的 **86 个改动 + 60 个新增**，另叠加线上不符项强制补齐（见下），按 zip 内相对路径覆盖到系统/仓库即可，**等价于把前几次未上传补丁逐轮打完**。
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
scripts/verify-single-log.sh
scripts/verify-single-package.sh
scripts/verify-standalone-install.sh
scripts/verify-triple-repo-crosscheck.sh
scripts/verify-ui-entry-routing.sh
scripts/verify-ui-entry.sh
scripts/verify-version-adapt.sh
scripts/verify-version-band.sh
交付包命名约定.md
修改日志.md
全包内容清单.txt
清空重建说明.md
```

## 新增文件
```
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
`python3 scripts/gen-cumulative-patch.py --mark-uploaded R402` 把台账推进到本轮，
下次累计补丁从本轮重新开始算。
