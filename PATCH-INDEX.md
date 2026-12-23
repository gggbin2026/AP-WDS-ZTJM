# 累计补丁包 · R364（唯一补丁交付物）

## 核验结果
已核验台账：此前补丁包均已提交，本次累计补丁只含 R364 改动。 基线 R357 保守未推进时，基线到当前轮的未覆盖项也一并在本包内。

> 已核验：上轮 R363 累计包已上传；基线保守保持 R357，本次唯一累计补丁已把 R361、R362、R363、R364 与线上未覆盖项一并叠加，只传本次这一个补丁包即可。推 v* 重编并确保固件仓重新拉最新 Release 后，修复才进镜像（TTL 用 grep -c ui-entry-pending 确证）。

## 口径
- 基线：`R357`（最后一次已上传全包对应轮次）→ 当前轮：`R364`
- 累计 = diff(基线, 当前轮) 的 **53 个改动 + 8 个新增**，按 zip 内相对路径覆盖到系统/仓库即可，**等价于把前几次未上传补丁逐轮打完**。
- 包内只有仓库真实文件 + 本索引；无每轮单独小补丁、无嵌套 zip。
- 上传状态以台账 `scripts/patch-ledger.json` 为准：用户确认上传后用 `--mark-uploaded <轮次>` 推进；本环境无法查询线上真实上传，未确认即按"未提交"保守叠加。

## 改动文件
```
.github/workflows/release.yml
README.md
SHA256SUMS.txt
firmware-integration/出厂配置口径-R326.md
firmware-integration/职责边界-R327.md
package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/admin.htm
package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/ap.htm
package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/wds.htm
package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/admin.htm
package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/ap.htm
package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css
package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js
package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/wds.htm
package/ztjm-role/files/usr/lib/ztjm/ztjm-role.js
package/ztjm-role/files/usr/sbin/ztjm-role
package/ztjm-role/files/usr/sbin/ztjm-update
package/ztjm-role/files/www/cgi-bin/ztjm-role
package/ztjm-rpcd/files/usr/bin/ztjm-data.sh
package/ztjm-suite/Makefile
package/ztjm-suite/files/etc/hotplug.d/iface/99-ztjm-lan-fallback
package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard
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
scripts/gen-cumulative-patch.py
scripts/gen-release-notes.sh
scripts/local-check.sh
scripts/patch-ledger.json
scripts/verify-cumulative-patch.sh
scripts/verify-default-passwd-guard.sh
scripts/verify-display-chain.sh
scripts/verify-factory-defaults.sh
scripts/verify-public-usage.sh
scripts/verify-r317.sh
scripts/verify-r333-consolidation.sh
scripts/verify-r334-modes-and-htmode.sh
scripts/verify-triple-repo-crosscheck.sh
scripts/verify-ui-entry-routing.sh
scripts/verify-ui-entry.sh
scripts/verify-version-band.sh
交付包命名约定.md
修改日志.md
全包内容清单.txt
清空重建说明.md
```

## 新增文件
```
scripts/verify-firstboot-chain.sh
scripts/verify-firstboot-login-flow.sh
scripts/verify-full-repo-wording.sh
scripts/verify-offline-boot-ip.sh
scripts/verify-offline-install.sh
scripts/verify-page-by-page.sh
scripts/verify-ui-wording.sh
scripts/ztjm-install-offline.sh
```

## 删除项（累计补丁不删文件，供核对）
```
（无）
```

## 用法
**只把本 zip 内文件按相对路径覆盖上传一次即可**；全包仍可单独用于清空重建。完成后可调
`python3 scripts/gen-cumulative-patch.py --mark-uploaded R364` 把台账推进到本轮，
下次累计补丁从本轮重新开始算。
