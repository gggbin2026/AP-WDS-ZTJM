# R182 — NWR T 主题（AP / WDS / LuCI 三界面同肤）
# 兼容 OpenWrt 24.10（opkg，5.4 内核线）与 25.12+（apk，6.x 内核线）
include $(TOPDIR)/rules.mk

LUCI_TITLE:=NWR T Theme (AP/WDS/LuCI unified skin)
LUCI_DESCRIPTION:=R182 深色/浅色双肤、彩色 SVG 导航图标、顶栏时钟、WDS 桥接状态表、AP 用户表滚动
LUCI_DEPENDS:=+luci-base
LUCI_PKGARCH:=all
PKG_VERSION:=1.0.0
PKG_RELEASE:=r182
PKG_LICENSE:=GPL-3.0
PKG_MAINTAINER:=nwrt

include $(TOPDIR)/feeds/luci/luci.mk

# 25.12+（apk）用 $(INSTALL_DIR)/$(INSTALL_DATA)；24.10（opkg）同样支持，无需分支
define Package/luci-theme-nwrt/install
	$(INSTALL_DIR) $(1)/www/luci-static/nwrt
	$(CP) ./htdocs/luci-static/nwrt/* $(1)/www/luci-static/nwrt/
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_DATA) ./root/etc/uci-defaults/30-luci-theme-nwrt $(1)/etc/uci-defaults/
endef

$(eval $(call BuildPackage,$(PKG_NAME)))
