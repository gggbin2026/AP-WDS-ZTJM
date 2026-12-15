include $(TOPDIR)/rules.mk
LUCI_TITLE:=nwrt UBNT-style Theme (AP/WDS/OpenWrt UI)
LUCI_DEPENDS:=+luci-base
PKG_VERSION:=1.0.0
PKG_RELEASE:=r178
PKG_LICENSE:=Apache-2.0
PKGARCH:=all
include $(TOPDIR)/feeds/luci/luci.mk
define Package/luci-theme-nwrt/install
	$(INSTALL_DIR) $(1)/www/luci-static/nwrt
	$(CP) -a ./htdocs/luci-static/nwrt/* $(1)/www/luci-static/nwrt/
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(CP) -a ./root/etc/uci-defaults/* $(1)/etc/uci-defaults/
endef
define Package/luci-theme-nwrt/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] || { [ -f /etc/uci-defaults/30-luci-theme-nwrt ] && . /etc/uci-defaults/30-luci-theme-nwrt && rm -f /etc/uci-defaults/30-luci-theme-nwrt; }
exit 0
endef
$(eval $(call BuildPackage,luci-theme-nwrt))
