# ztjm-role —— WDS主 / WDS客户端 / AP 三角色切换引擎（noarch 纯shell）
# 与 luci-theme-ap-wds-ztjm、ztjm-rpcd 同装：主题按钮 → ubus/CGI → 本包
include $(TOPDIR)/rules.mk

PKG_NAME:=ztjm-role
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_LICENSE:=GPL-2.0
PKG_MAINTAINER:=gggbin2026
PKG_ARCH:=all

include $(INCLUDE_DIR)/package.mk

define Package/ztjm-role
	SECTION:=utils
	CATEGORY:=Utilities
	TITLE:=ZTJM WDS/AP role switch engine
	DEPENDS:=+rpcd +uci +jsonfilter
	PKGARCH:=all
endef

define Package/ztjm-role/description
三角色切换引擎：WDS主(.241) / WDS客户端(.242) / AP(.241)，掩码/22。
移植自 5.4 仓 vs010-role / vs010-wds-pair 与 6.18 仓 nwrt-apply-mode。
纯 shell、noarch，5.4(ipk) 与 6.18(apk) 共包。含失联自动回滚。
endef

define Build/Compile
	true
endef

define Package/ztjm-role/install
	$(INSTALL_DIR) $(1)/usr/sbin
	$(INSTALL_BIN) ./files/usr/sbin/ztjm-role $(1)/usr/sbin/ztjm-role

	$(INSTALL_DIR) $(1)/usr/libexec/rpcd
	$(INSTALL_BIN) ./files/usr/libexec/rpcd/ztjm $(1)/usr/libexec/rpcd/ztjm

	$(INSTALL_DIR) $(1)/www/cgi-bin
	$(INSTALL_BIN) ./files/www/cgi-bin/ztjm-role $(1)/www/cgi-bin/ztjm-role

	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./files/etc/init.d/ztjm-role $(1)/etc/init.d/ztjm-role

	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) ./files/etc/uci-defaults/30_ztjm-role $(1)/etc/uci-defaults/30_ztjm-role

	$(INSTALL_DIR) $(1)/etc/config
	$(INSTALL_CONF) ./files/etc/config/ztjm $(1)/etc/config/ztjm

	$(INSTALL_DIR) $(1)/etc/ztjm
	$(INSTALL_DIR) $(1)/usr/share/rpcd/acl.d

	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/controller
	$(INSTALL_DATA) ./files/root/usr/lib/lua/luci/controller/ztjmrole.lua $(1)/usr/lib/lua/luci/controller/ztjmrole.lua

	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/view/ztjm
	$(INSTALL_DATA) ./files/root/usr/lib/lua/luci/view/ztjm/ap_page.htm $(1)/usr/lib/lua/luci/view/ztjm/ap_page.htm
	$(INSTALL_DATA) ./files/root/usr/lib/lua/luci/view/ztjm/wds_page.htm $(1)/usr/lib/lua/luci/view/ztjm/wds_page.htm

	$(INSTALL_DIR) $(1)/usr/lib/ztjm
	$(INSTALL_DATA) ./files/root/www/luci-static/ztjm/js/ztjm-role.js $(1)/usr/lib/ztjm/ztjm-role.js
endef

define Package/ztjm-role/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
chmod +x /usr/sbin/ztjm-role /usr/libexec/rpcd/ztjm /www/cgi-bin/ztjm-role /etc/init.d/ztjm-role 2>/dev/null
/etc/init.d/ztjm-role enable >/dev/null 2>&1
# 首次装：把当前运行态写进 role 文件，避免“装完角色被重置”
[ -f /etc/ztjm/role ] || { \
	case "$$(uci -q get wireless.default_radio1.mode 2>/dev/null || uci -q get wireless.default_radio0.mode)" in \
		sta) echo client > /etc/ztjm/role ;; \
		*)   echo master > /etc/ztjm/role ;; \
	esac; }
rm -f /tmp/luci-indexcache* /tmp/luci-modulecache/* 2>/dev/null
luci-reload >/dev/null 2>&1 || /etc/init.d/uhttpd reload >/dev/null 2>&1 || true
logger -t ztjm-role "ztjm-role 安装完成（角色=$$(cat /etc/ztjm/role 2>/dev/null)）"
exit 0
endef

define Package/ztjm-role/prerm
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
/etc/init.d/ztjm-role disable >/dev/null 2>&1
rm -f /tmp/ztjm.role.confirm /var/run/ztjm-watchdog.pid 2>/dev/null
rm -f /tmp/luci-indexcache* /tmp/luci-modulecache/* 2>/dev/null
exit 0
endef

$(eval $(call BuildPackage,ztjm-role))
