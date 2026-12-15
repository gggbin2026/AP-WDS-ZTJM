include $(TOPDIR)/rules.mk

PKG_NAME:=luci-theme-vs010-ubnt
PKG_VERSION:=R160
PKG_RELEASE:=1
PKG_BUILD_DIR:=$(BUILD_DIR)/$(PKG_NAME)

include $(INCLUDE_DIR)/package.mk

define Package/luci-theme-vs010-ubnt
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=Themes
  TITLE:=VS010 UBNT 三界面主题 (AP / WDS / 高级后台)
  MAINTAINER:=gggbin2026
  PKGARCH:=all
  DEPENDS:=+luci-base
endef

define Package/luci-theme-vs010-ubnt/description
  R160 独立主题包：把 AP 接入点界面、WDS 网桥界面、LuCI 高级后台三套
  仿 UBNT 深蓝界面收进一个包。改界面只重编本包并安装，无需重编固件。
  三套界面各自单独文件、互不嵌入；色板唯一入口 vs010-theme.css。
endef

define Package/luci-theme-vs010-ubnt/install
	$(CP) ./files/* $(1)/
endef

define Package/luci-theme-vs010-ubnt/postinst
#!/bin/sh
[ -f /etc/uci-defaults/99-vs010-ubnt-theme ] && sh /etc/uci-defaults/99-vs010-ubnt-theme
exit 0
endef

$(eval $(call BuildPackage,luci-theme-vs010-ubnt))
