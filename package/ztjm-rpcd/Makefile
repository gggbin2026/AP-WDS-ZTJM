# ============================================================
#  ztjm-rpcd —— ZTJM 主题取数后端（R254）
#  提供 /www/cgi-bin/ztjm-data（只读，输出 JSON）
#  只读系统真实值；取不到输出 null，页面显示 "--"
# ============================================================
include $(TOPDIR)/rules.mk

PKG_NAME:=ztjm-rpcd
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_LICENSE:=Apache-2.0
PKG_MAINTAINER:=ZTJM
PKG_ARCH:=all

include $(INCLUDE_DIR)/package.mk

define Package/ztjm-rpcd
  SECTION:=utils
  CATEGORY:=Utilities
  TITLE:=ZTJM theme data backend (read-only)
  DEPENDS:=+uci  # R366：与合包同口径，零额外硬依赖
  # R320：不再 +ip-full（取数脚本已自带老系统回退）；本 Makefile 仅作合包 install 的源码来源，
  # CI 不编译、不发布，口径与合包保持一致以免看源码的人误会。
endef

define Package/ztjm-rpcd/description
  Read-only CGI backend for the ZTJM AP/WDS/Admin theme.
  Emits real system values as JSON; never fabricates data.
endef

# 纯脚本/noarch 包：必须显式定义空的 Build/Configure 与 Build/Compile。
# 否则继承 include/package-defaults.mk 的 Build/Compile/Default：
#   +$(MAKE_VARS) $(MAKE) $(PKG_JOBS) -C $(PKG_BUILD_DIR)/. $(MAKE_FLAGS)
# 空 build 目录里没有 Makefile → "No targets specified and no makefile found"，
# 两个 SDK、三级兜底都会挂（#21 唯一失败包）。主题包/ztjm-role 都已这样写。
define Build/Configure
endef
define Build/Compile
endef

define Package/ztjm-rpcd/install
	$(INSTALL_DIR) $(1)/www/cgi-bin
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-rpcd/files/usr/bin/ztjm-data.sh $(1)/www/cgi-bin/ztjm-data
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_CONF) $(TOPDIR)/package/ztjm/ztjm-rpcd/files/etc/uci-defaults/30_ztjm-rpcd $(1)/etc/uci-defaults/30_ztjm-rpcd
endef

define Package/ztjm-rpcd/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
chmod +x /www/cgi-bin/ztjm-data 2>/dev/null
exit 0
endef

$(eval $(call BuildPackage,ztjm-rpcd))
