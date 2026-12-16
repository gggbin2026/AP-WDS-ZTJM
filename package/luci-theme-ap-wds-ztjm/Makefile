include $(TOPDIR)/rules.mk

PKG_NAME:=luci-theme-ap-wds-ztjm
PKG_VERSION:=1.0.0
PKG_RELEASE:=R190
PKG_LICENSE:=GPL-3.0
PKG_MAINTAINER:=nwrt
PKGARCH:=all

include $(TOPDIR)/feeds/luci/luci.mk

# 编译进固件时: 只放静态资源与取数脚本
# 不装 30-luci-theme-ztjm (uci-defaults 设 mediaurlbase), 避免与固件侧 luci-fix 抢键
# 该 uci-defaults 仅在单独装 ipk/apk 时由 install 段带入
define Package/$(PKG_NAME)/install
	$(INSTALL_DIR) $(1)/www/luci-static/ztjm
	$(CP) ./htdocs/luci-static/ztjm/* $(1)/www/luci-static/ztjm/
	$(INSTALL_DIR) $(1)/usr/lib/nwrt
	$(CP) ./root/usr/lib/nwrt/* $(1)/usr/lib/nwrt/
	$(INSTALL_DIR) $(1)/www/cgi-bin
	$(CP) ./root/www/cgi-bin/* $(1)/www/cgi-bin/
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(CP) ./root/etc/uci-defaults/30-luci-theme-ztjm-standalone $(1)/etc/uci-defaults/30-luci-theme-ztjm
endef

$(eval $(call BuildPackage,$(PKG_NAME)))
