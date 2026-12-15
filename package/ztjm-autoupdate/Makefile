include $(TOPDIR)/rules.mk

PKG_NAME:=ztjm-autoupdate
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_MAINTAINER:=gggbin2026
PKG_LICENSE:=MIT

include $(INCLUDE_DIR)/package.mk

define Package/ztjm-autoupdate
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=Themes
  TITLE:=AP-WDS-ZTJM theme auto updater
  DEPENDS:=+luci-theme-ap-wds-ztjm +curl
  PKGARCH:=all
endef

define Package/ztjm-autoupdate/description
  Periodically checks GitHub Releases for a newer AP-WDS-ZTJM theme and
  installs the matching .apk (25.12+) or .ipk (24.10 and earlier).
endef

define Package/ztjm-autoupdate/install
	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) ./files/usr/bin/ztjm-autoupdate $(1)/usr/bin/
	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./files/root/etc/init.d/ztjm-autoupdate $(1)/etc/init.d/
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) ./files/root/etc/uci-defaults/30_ztjm-autoupdate $(1)/etc/uci-defaults/
endef

define Package/ztjm-autoupdate/postinst
#!/bin/sh
/etc/init.d/ztjm-autoupdate enable >/dev/null 2>&1 || true
exit 0
endef

$(eval $(call BuildPackage,ztjm-autoupdate))
