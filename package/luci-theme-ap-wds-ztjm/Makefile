# ============================================================
#  luci-theme-ap-wds-ztjm  (R254)
#  一份源码 → 两个安装包：
#    5.4 内核 (OpenWrt 21.x/24.10) → .ipk (opkg)
#    6.18内核 (OpenWrt 25.x)       → .apk (apk)
#  包格式由 SDK 内核决定，Makefile 不写死格式。
#  本包为纯静态主题(CSS/JS/HTM)，无常驻服务、无内核模块。
# ============================================================
include $(TOPDIR)/rules.mk

LUCI_TITLE:=ZTJM AP/WDS/Admin Theme
LUCI_DEPENDS:=+luci-base
LUCI_PKGARCH:=all
PKG_NAME:=luci-theme-ap-wds-ztjm
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_LICENSE:=Apache-2.0
PKG_MAINTAINER:=ZTJM

# 刷机即生效：首次开机把 mediaurlbase 指向本主题
DEFAULT:=y

include $(TOPDIR)/feeds/luci/luci.mk

define Package/luci-theme-ap-wds-ztjm/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
# 清 LuCI 缓存，避免旧样式残留
rm -f /tmp/luci-modulecache/* /tmp/luci-indexcache* 2>/dev/null
# 提示浏览器强刷（设备不重启）
echo "ZTJM 主题已安装：请在浏览器按 Ctrl+F5 强刷一次"
exit 0
endef

# 只装静态资源，不覆盖用户配置
define Package/luci-theme-ap-wds-ztjm/conffiles
endef

$(eval $(call BuildPackage,luci-theme-ap-wds-ztjm))
