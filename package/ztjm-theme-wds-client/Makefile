# ============================================================
#  ztjm-theme-wds-client —— R405 分模式主题包（WDS 客户端）
#  现行架构：主题仓只出「界面 + 系统后台界面」，每模式一个包、每内核各出一次。
#    · 本包固化为 WDS 客户端，界面只与系统后台互相进入，无任何模式切换 / 角色转换；
#    · 不写 uci、不装 /etc/config、不装 uci-defaults / init.d / hotplug、
#      不装切换引擎、不装插件策略、不装 postinst 收敛 —— 配置全由固件仓出厂固化；
#    · 只读取数 CGI 与中文词表随包，保证界面显示真值；不打包任何配置。
#  纯 noarch；24.10 SDK → .ipk，25.12 SDK → .apk，同一份 Makefile。
# ============================================================
include $(TOPDIR)/rules.mk

PKG_NAME:=ztjm-theme-wds-client
PKG_VERSION:=1.0.1
PKG_RELEASE:=1
PKG_MAINTAINER:=gggbin2026
PKG_LICENSE:=Apache-2.0
PKG_ARCH:=all

include $(INCLUDE_DIR)/package.mk

define Package/ztjm-theme-wds-client
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=3. Applications
  TITLE:=ZTJM WDS 客户端主题界面（界面+系统后台，无切换无配置）
  PKGARCH:=all
  # R413（参考酷猫主题「装即用」）：零运行期包依赖。不声明 +uci / +luci-base / +rpcd
  #   等任何包或"依赖服务"，普通 OpenWrt 直接 opkg install / apk add 不因缺依赖判红；
  #   ztjm-data 对 uci/iw/iwinfo/ip 等一律 command -v 能力探测，取不到输出 null→页面 "--"，
  #   绝不编造真值、不要求用户挂服务。
endef

define Package/ztjm-theme-wds-client/description
  R405 mode-fixed ZTJM theme package: WDS 客户端 interface and the unified system
  backend pages, read-only data CGI and Chinese UI strings only. No role switching,
  no uci write, no factory config: all configuration belongs to the firmware repo.
endef

define Build/Configure
endef
define Build/Compile
endef

define Package/ztjm-theme-wds-client/install
	$(INSTALL_DIR) $(1)/www/luci-static/ztjm/css $(1)/www/luci-static/ztjm/js
	$(INSTALL_DIR) $(1)/www/cgi-bin $(1)/usr/lib/ztjm $(1)/etc/ztjm/i18n $(1)/usr/share/luci/menu.d
	$(INSTALL_DIR) $(1)/www/luci-static/resources/view/ztjm
	# R405：视觉与只读取数资源来自共享源码树（三个模式包同一份真值，避免分叉）
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-theme-common/files/www/luci-static/ztjm/css/cascade.css $(1)/www/luci-static/ztjm/css/cascade.css
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js $(1)/www/luci-static/ztjm/js/ztjm.js
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-theme-common/files/www/luci-static/ztjm/login.htm $(1)/www/luci-static/ztjm/login.htm
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-theme-common/files/www/cgi-bin/ztjm-data $(1)/www/cgi-bin/ztjm-data
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-theme-common/files/www/ztjm.html $(1)/www/ztjm.html
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-theme-common/files/usr/lib/ztjm/ztjm-entry-index.html $(1)/usr/lib/ztjm/ztjm-entry-index.html
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-theme-common/files/etc/ztjm/i18n/zh-cn.json $(1)/etc/ztjm/i18n/zh-cn.json
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-theme-common/files/usr/share/luci/menu.d/ztjm-zh-cn.json $(1)/usr/share/luci/menu.d/ztjm-zh-cn.json
	# R436：真后台「返回仿 UBNT 模式界面」菜单 + 重定向视图（零接口/零面板）
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-theme-common/files/usr/share/luci/menu.d/ztjm-mode-link.json $(1)/usr/share/luci/menu.d/ztjm-mode-link.json
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-theme-common/files/www/luci-static/resources/view/ztjm/mode.js $(1)/www/luci-static/resources/view/ztjm/mode.js
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-theme-common/files/www/luci-static/resources/view/ztjm/upgrade.js $(1)/www/luci-static/resources/view/ztjm/upgrade.js
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-theme-common/files/www/luci-static/ztjm/ztjm-menu-icons.css $(1)/www/luci-static/ztjm/ztjm-menu-icons.css
	# R434：只装模式界面页；系统后台走 /cgi-bin/luci/ 真 LuCI，无独立面板
	$(INSTALL_DATA) ./files/www/luci-static/ztjm/wds.htm $(1)/www/luci-static/ztjm/wds.htm
		# R405：根入口 CGI 按包固化分流，不读角色、不做登录闸、不写 uci 配置
	$(INSTALL_BIN) ./files/www/cgi-bin/ztjm-entry $(1)/www/cgi-bin/ztjm-entry
	# R393 口径延续：不装机 /www/index.html（由 luci-base 提供，装会触发 clash）；
	#   固件仓把 uhttpd.main.index_page 设为 ztjm.html 即可进本包界面。
endef

$(eval $(call BuildPackage,ztjm-theme-wds-client))
