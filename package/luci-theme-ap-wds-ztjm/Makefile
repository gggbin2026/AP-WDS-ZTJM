# ============================================================
#  ZTJM 仿 UBNT 主题 —— 纯静态包（noarch）
#  24.10 SDK → ipk（5.4 内核口径）；25.12 SDK → apk（6.18 内核口径）
#  同一份源码两个 SDK 各编一次，不需要维护两套 Makefile
#
#  R286 修复：弃用 luci.mk。
#  旧写法 include $(TOPDIR)/feeds/luci/luci.mk + include ../../luci.mk
#  要求 SDK 已跑过 feeds install，且包必须位于 feeds/luci/themes/ 下；
#  本仓 workflow 把包拷到 $D/package/ztjm/，SDK 未跑 feeds，
#  两个 include 路径都不存在 → make 直接 "No such file or directory" 退出 2。
#  改用 SDK 一定自带的 $(INCLUDE_DIR)/package.mk，与 ztjm-rpcd/ztjm-role 同构。
# ============================================================
include $(TOPDIR)/rules.mk

PKG_NAME:=luci-theme-ap-wds-ztjm
PKG_VERSION:=1.0.1
PKG_RELEASE:=1
PKG_MAINTAINER:=gggbin2026
PKG_LICENSE:=Apache-2.0
PKG_ARCH:=all

include $(INCLUDE_DIR)/package.mk

define Package/luci-theme-ap-wds-ztjm
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=3. Applications
  TITLE:=ZTJM AP/WDS Theme (UBNT style)
  PKGARCH:=all
  # 不写 +luci-base：SDK 未装 luci feed 时该包未定义，会触发缺依赖告警。
  # 主题是纯静态文件，固件自带 LuCI，无需强制运行期依赖。
endef

define Package/luci-theme-ap-wds-ztjm/description
  UBNT-style LuCI theme with AP / WDS / Admin views.
  Static assets only; runtime values come from ztjm-rpcd.
endef

# 纯静态包，无源码可编译
define Build/Configure
endef
define Build/Compile
endef

define Package/luci-theme-ap-wds-ztjm/install
	$(INSTALL_DIR) $(1)/www/luci-static/ztjm/css $(1)/www/luci-static/ztjm/js
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/controller $(1)/usr/lib/lua/luci/view/ztjm $(1)/usr/lib/lua/luci/view/themes/ztjm
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(CP) $(TOPDIR)/package/ztjm/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/. $(1)/www/luci-static/ztjm/
	$(CP) $(TOPDIR)/package/ztjm/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/controller/. $(1)/usr/lib/lua/luci/controller/
	$(CP) $(TOPDIR)/package/ztjm/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/. $(1)/usr/lib/lua/luci/view/ztjm/
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/themes/ztjm/header.htm $(1)/usr/lib/lua/luci/view/themes/ztjm/header.htm
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/themes/ztjm/footer.htm $(1)/usr/lib/lua/luci/view/themes/ztjm/footer.htm
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/luci-theme-ap-wds-ztjm/files/etc/uci-defaults/30_luci-theme-ap-wds-ztjm $(1)/etc/uci-defaults/
endef

define Package/luci-theme-ap-wds-ztjm/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
rm -f /tmp/luci-indexcache* /tmp/luci-modulecache/* 2>/dev/null
exit 0
endef

$(eval $(call BuildPackage,luci-theme-ap-wds-ztjm))
