include $(TOPDIR)/rules.mk

PKG_NAME:=ztjm-role
PKG_VERSION:=1.0
PKG_RELEASE:=1
PKG_MAINTAINER:=ztjm
# noarch：纯 shell，无 .c，5.4(21.02) 与 6.18 通用，IPQ5000 与 x86_64 SDK 产物互通
PKG_LICENSE:=MIT

include $(INCLUDE_DIR)/package.mk

define Package/ztjm-role
	SECTION:=luci
	CATEGORY:=LuCI
	SUBMENU:=3. Applications
	TITLE:=ZTJM WDS/AP role switch engine
	PKGARCH:=all
	DEPENDS:=+uci  # R366：与合包同口径，零额外硬依赖
endef

define Package/ztjm-role/description
 WDS 主(172.10.10.241) / WDS 客户端(172.10.10.242) / AP 三角色一键切换引擎。
 移植自 5.4 仓 vs010-role+vs010-wds-pair 与 6.18 仓 nwrt-apply-mode。
 纯 shell、noarch、不带内核模块；含 30 秒失联自动回滚、ubus+CGI 双调用口、
 主机名带 MAC 防重名、NTP 内网授时。默认值全部可 uci 覆盖。
 R309 起附带两内核各自核验过的插件/服务管控清单，服务开关由本包统一操控。
 R310 起权威清单在 /usr/lib/ztjm/policy/，固件仓同路径配置只作辅助，不打架。
 R311 起按内核/发行版/包格式/LuCI 引擎运行期探测并清旧缓存，跨版本升级主题不丢、不白屏。
endef

# R291 按配置清单 17 节同构约束：与另两包一样显式定义空 Build/Configure，
# 不继承 package-defaults.mk 里可能在空 PKG_BUILD_DIR 跑 configure 的缺省规则。
define Build/Configure
endef
define Build/Compile
endef

# R291 覆盖更新：把 /etc/config/ztjm 标为 conffile，
# opkg 升级时用户改过的 SSID/密码/IP/NTP 不被默认值回滚。
define Package/ztjm-role/conffiles
/etc/config/ztjm
endef

define Package/ztjm-role/install
	$(INSTALL_DIR) $(1)/usr/sbin
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/sbin/ztjm-role $(1)/usr/sbin/ztjm-role
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/sbin/ztjm-update $(1)/usr/sbin/ztjm-update

	$(INSTALL_DIR) $(1)/usr/libexec/rpcd
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/libexec/rpcd/ztjm $(1)/usr/libexec/rpcd/ztjm

	$(INSTALL_DIR) $(1)/usr/lib/rpcd/acl.d
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/lib/rpcd/acl.d/ztjm.json $(1)/usr/lib/rpcd/acl.d/ztjm.json

	$(INSTALL_DIR) $(1)/usr/lib/ztjm
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/lib/ztjm/ztjm-role.js $(1)/usr/lib/ztjm/ztjm-role.js

	$(INSTALL_DIR) $(1)/usr/share/luci/menu.d
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/share/luci/menu.d/ztjm-role.json $(1)/usr/share/luci/menu.d/ztjm-role.json

	$(INSTALL_DIR) $(1)/www/cgi-bin
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/www/cgi-bin/ztjm-role $(1)/www/cgi-bin/ztjm-role

	$(INSTALL_DIR) $(1)/etc/config
	$(INSTALL_CONF) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/config/ztjm $(1)/etc/config/ztjm

	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/init.d/ztjm-role $(1)/etc/init.d/ztjm-role

	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/uci-defaults/30_ztjm-role $(1)/etc/uci-defaults/30_ztjm-role
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/uci-defaults/31_ztjm-plugin-policy $(1)/etc/uci-defaults/31_ztjm-plugin-policy

	# R309 唯一设置源：两内核各自的插件/服务管控清单（核验真值，逐条带出处）
	$(INSTALL_DIR) $(1)/etc/ztjm
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf $(1)/etc/ztjm/plugin-policy-5.4.conf
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf $(1)/etc/ztjm/plugin-policy-6.18.conf

	# R310 Primary（权威）：固件仓不会写此路径；两边配置同时存在时以本层优先
	$(INSTALL_DIR) $(1)/usr/lib/ztjm/policy
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf $(1)/usr/lib/ztjm/policy/plugin-policy-5.4.conf
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf $(1)/usr/lib/ztjm/policy/plugin-policy-6.18.conf

	# R311 跨版本适配：运行期探测脚本 + 只读矩阵 + sysupgrade -c 保留清单
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt $(1)/etc/uci-defaults/32_ztjm-version-adapt
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf $(1)/etc/ztjm/version-adapt-matrix.conf
	$(INSTALL_DIR) $(1)/lib/upgrade/keep.d
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/lib/upgrade/keep.d/ztjm $(1)/lib/upgrade/keep.d/ztjm
endef

define Package/ztjm-role/postinst
#!/bin/sh
[ -n "$$IPKG_INSTROOT" ] && exit 0
# 装完清 LuCI 缓存，防白屏
rm -f /tmp/luci-indexcache* /tmp/luci-modulecache/* 2>/dev/null
/etc/init.d/rpcd reload 2>/dev/null
/etc/init.d/uhttpd reload 2>/dev/null
echo "ztjm-role 已安装：开 http://172.10.10.241/cgi-bin/luci/admin/ztjm/role"
echo "首次请修改 root 密码（默认 root/admin）"
exit 0
endef

$(eval $(call BuildPackage,ztjm-role))
