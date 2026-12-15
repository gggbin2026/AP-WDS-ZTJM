include $(TOPDIR)/rules.mk

PKG_NAME:=luci-theme-ap-wds-ztjm
# 由 .github/workflows/autoupdate.yml 从 VERSION 自动同步，请勿手改
PKG_VERSION:=1.0.0
PKG_RELEASE:=1

PKG_MAINTAINER:=gggbin2026
PKG_LICENSE:=MIT

include $(INCLUDE_DIR)/package.mk

define Package/luci-theme-ap-wds-ztjm
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=Themes
  TITLE:=AP-WDS-ZTJM dark theme
  DEPENDS:=+luci-base
  DEFAULT:=y
  PKGARCH:=all
endef

define Package/luci-theme-ap-wds-ztjm/description
  Dark glassmorphism LuCI theme for AP / WDS setups.
  Pure static assets, works with both opkg (.ipk) and apk (.apk) SDKs.
endef

# 静态资源：不编译、不下载源码，直接安装 files/ 下的内容
define Package/luci-theme-ap-wds-ztjm/install
	$(INSTALL_DIR) $(1)/www/luci-static/ztjm
	$(INSTALL_DATA) ./files/www/luci-static/ztjm/cascade.css $(1)/www/luci-static/ztjm/
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) ./files/root/etc/uci-defaults/30_luci-theme-ap-wds-ztjm $(1)/etc/uci-defaults/
endef

# opkg 分支走 postinst；apk 分支由 mkpkg 的 post-install 脚本承担
define Package/luci-theme-ap-wds-ztjm/postinst
#!/bin/sh
[ -x /etc/uci-defaults/30_luci-theme-ap-wds-ztjm ] && \
  /etc/uci-defaults/30_luci-theme-ap-wds-ztjm && \
  rm -f /etc/uci-defaults/30_luci-theme-ap-wds-ztjm
exit 0
endef

$(eval $(call BuildPackage,luci-theme-ap-wds-ztjm))
