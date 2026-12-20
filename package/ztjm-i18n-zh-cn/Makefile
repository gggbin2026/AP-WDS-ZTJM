# ============================================================
#  ztjm-i18n-zh-cn —— 中文语言资源包（R317）
#  给已经在用"三包"的固件仓补中文：菜单中文、词表、登录页提示。
#  纯数据 noarch，无守护进程、无编译、无 uci 写入。
#  注意：与 ztjm-suite 合包【二选一】，合包已内置中文资源（不同路径，不冲突）。
# ============================================================
include $(TOPDIR)/rules.mk

PKG_NAME:=ztjm-i18n-zh-cn
PKG_VERSION:=1.0.1
PKG_RELEASE:=1
PKG_MAINTAINER:=gggbin2026
PKG_LICENSE:=Apache-2.0
PKG_ARCH:=all

include $(INCLUDE_DIR)/package.mk

define Package/ztjm-i18n-zh-cn
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=3. Applications
  TITLE:=ZTJM 中文语言资源（简体中文）
  PKGARCH:=all
endef

define Package/ztjm-i18n-zh-cn/description
  Simplified Chinese resources for the ZTJM theme: Chinese LuCI menu titles,
  plain-text string table and login-page hints. Pure data, no daemon, no uci write.
endef

define Build/Configure
endef
define Build/Compile
endef

define Package/ztjm-i18n-zh-cn/install
	$(INSTALL_DIR) $(1)/usr/share/ztjm-i18n $(1)/usr/share/luci/menu.d $(1)/etc/uci-defaults
	$(CP) ./files/usr/share/ztjm-i18n/zh-cn.po $(1)/usr/share/ztjm-i18n/
	$(CP) ./files/usr/share/luci/menu.d/ztjm-i18n-zh-cn.json $(1)/usr/share/luci/menu.d/
	$(INSTALL_BIN) ./files/etc/uci-defaults/32_ztjm-i18n-zh-cn $(1)/etc/uci-defaults/
endef

$(eval $(call BuildPackage,ztjm-i18n-zh-cn))
