# ZTJM 主题 Makefile —— 一份通吃 5.4(ipk)/6.18(apk)，按 LINUX_VERSION 选资源
# 覆盖到主题仓: package/luci-theme-ap-wds-ztjm/Makefile
# 与固件仓 nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh 配套：
#   - 编译固件(浅克隆直取)路径：标识由 nwrt-sync-ztjm-theme.sh 写(/etc/ztjm-release)
#   - 单独打包 ipk/apk 路径  ：标识由本 Makefile 的 Build/Compile 写进包内
include $(TOPDIR)/rules.mk

LUCI_TITLE:=ZTJM AP/WDS Theme (UBNT dark, full-width)
LUCI_DEPENDS:=
LUCI_PKGARCH:=all
PKG_NAME:=luci-theme-ap-wds-ztjm
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_LICENSE:=MIT

# ---- 按内核大版本选资源目录（绝不可混用）----
#  LINUX_VERSION 由 buildroot 传入(如 6.18.64 / 5.4.284)，取首段判大版本
_KVER:=$(firstword $(subst ., ,$(LINUX_VERSION)))
ifeq ($(_KVER),5)
  ZTJM_FAM:=5.4
  ZTJM_PKGFMT:=ipk
else ifeq ($(_KVER),6)
  ZTJM_FAM:=6.18
  ZTJM_PKGFMT:=apk
else
  # 识别不了默认按 6.18，并告警（不静默用错）
  ZTJM_FAM:=6.18
  ZTJM_PKGFMT:=apk
  $(warning [ztjm] 无法识别 LINUX_VERSION='$(LINUX_VERSION)'，默认按 6.18 选资源)
endif

# 资源目录候选：主题包源码-<fam>/resources → 主题包源码-<fam> → resources
ZTJM_RES_DIR:=$(if $(wildcard $(CURDIR)/../../主题包源码-$(ZTJM_FAM)/resources),$(CURDIR)/../../主题包源码-$(ZTJM_FAM)/resources,$(if $(wildcard $(CURDIR)/../../主题包源码-$(ZTJM_FAM)),$(CURDIR)/../../主题包源码-$(ZTJM_FAM),$(CURDIR)/../../resources))

include $(TOPDIR)/feeds/luci/luci.mk

# ---------- 编译期：把选定资源拷进暂存 + 写内核/大小标识 ----------
define Build/Compile
	rm -rf $(PKG_BUILD_DIR)/ztjm
	mkdir -p $(PKG_BUILD_DIR)/ztjm
	cp -R $(ZTJM_RES_DIR)/. $(PKG_BUILD_DIR)/ztjm/ 2>/dev/null || true
	# 剔除异内核模板：6.18 用 .ut，5.4 用 .htm（login.htm 两代通用保留）
	@if [ "$(ZTJM_FAM)" = "6.18" ]; then \
		find $(PKG_BUILD_DIR)/ztjm -type f -name '*.htm' ! -name 'login.htm' -delete 2>/dev/null || true; \
	else \
		find $(PKG_BUILD_DIR)/ztjm -type f -name '*.ut' -delete 2>/dev/null || true; \
	fi
	# 统计大小（KB/Bytes/文件数）
	$(eval ZTJM_SZ_KB:=$(shell du -sk $(PKG_BUILD_DIR)/ztjm 2>/dev/null | awk '{print $$1}'))
	$(eval ZTJM_SZ_B:=$(shell du -sb $(PKG_BUILD_DIR)/ztjm 2>/dev/null | awk '{print $$1}'))
	$(eval ZTJM_NFILE:=$(shell find $(PKG_BUILD_DIR)/ztjm -type f 2>/dev/null | wc -l))
	# 主题级标识（进包内 /www/luci-static/ztjm/.ztjm-kernel）
	@echo "kernel=$(ZTJM_FAM)"         >  $(PKG_BUILD_DIR)/ztjm/.ztjm-kernel
	@echo "kernel_full=$(LINUX_VERSION)" >> $(PKG_BUILD_DIR)/ztjm/.ztjm-kernel
	@echo "pkg_fmt=$(ZTJM_PKGFMT)"     >> $(PKG_BUILD_DIR)/ztjm/.ztjm-kernel
	@echo "theme_ver=$(PKG_VERSION)-$(PKG_RELEASE)" >> $(PKG_BUILD_DIR)/ztjm/.ztjm-kernel
	@echo "res_dir=$(ZTJM_RES_DIR)"    >> $(PKG_BUILD_DIR)/ztjm/.ztjm-kernel
	@echo "pkg_size_kb=$(ZTJM_SZ_KB)"  >> $(PKG_BUILD_DIR)/ztjm/.ztjm-kernel
	@echo "pkg_size_bytes=$(ZTJM_SZ_B)">> $(PKG_BUILD_DIR)/ztjm/.ztjm-kernel
	@echo "res_size_kb=$(ZTJM_SZ_KB)"  >> $(PKG_BUILD_DIR)/ztjm/.ztjm-kernel
	@echo "file_count=$(ZTJM_NFILE)"   >> $(PKG_BUILD_DIR)/ztjm/.ztjm-kernel
	@echo "theme_size_kb=$(ZTJM_SZ_KB)">> $(PKG_BUILD_DIR)/ztjm/.ztjm-kernel
	# 固件级标识（打包路径也会落到 /etc/ztjm-release）
	@mkdir -p $(PKG_BUILD_DIR)/etc
	@echo "# ZTJM 主题标识(打包路径生成)"        >  $(PKG_BUILD_DIR)/etc/ztjm-release
	@echo "ZTJM_KERNEL=$(ZTJM_FAM)"             >> $(PKG_BUILD_DIR)/etc/ztjm-release
	@echo "ZTJM_LINUX_FULL=$(LINUX_VERSION)"    >> $(PKG_BUILD_DIR)/etc/ztjm-release
	@echo "ZTJM_PKG_FMT=$(ZTJM_PKGFMT)"         >> $(PKG_BUILD_DIR)/etc/ztjm-release
	@echo "ZTJM_THEME_VER=$(PKG_VERSION)-$(PKG_RELEASE)" >> $(PKG_BUILD_DIR)/etc/ztjm-release
	@echo "ZTJM_THEME_RES=$(ZTJM_RES_DIR)"      >> $(PKG_BUILD_DIR)/etc/ztjm-release
	@echo "ZTJM_PKG_SIZE_KB=$(ZTJM_SZ_KB)"      >> $(PKG_BUILD_DIR)/etc/ztjm-release
	@echo "ZTJM_PKG_SIZE_BYTES=$(ZTJM_SZ_B)"    >> $(PKG_BUILD_DIR)/etc/ztjm-release
	@echo "ZTJM_RES_SIZE_KB=$(ZTJM_SZ_KB)"      >> $(PKG_BUILD_DIR)/etc/ztjm-release
	@echo "ZTJM_THEME_SIZE_KB=$(ZTJM_SZ_KB)"    >> $(PKG_BUILD_DIR)/etc/ztjm-release
	@echo "ZTJM_FILE_COUNT=$(ZTJM_NFILE)"       >> $(PKG_BUILD_DIR)/etc/ztjm-release
	@echo "ZTJM_THEME_SIZE=$(ZTJM_SZ_KB)K"      >> $(PKG_BUILD_DIR)/etc/ztjm-release
	@echo "[ztjm] family=$(ZTJM_FAM) fmt=$(ZTJM_PKGFMT) size=$(ZTJM_SZ_KB)KB files=$(ZTJM_NFILE)"
endef

# ---------- install：落地到固件树 ----------
define Package/luci-theme-ap-wds-ztjm/install
	$(INSTALL_DIR) $(1)/www/luci-static/ztjm
	cp -R $(PKG_BUILD_DIR)/ztjm/. $(1)/www/luci-static/ztjm/
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_DATA) ./files/root/etc/uci-defaults/30_luci-theme-ap-wds-ztjm \
		$(1)/etc/uci-defaults/30_luci-theme-ap-wds-ztjm
	$(INSTALL_DIR) $(1)/etc
	$(CP) $(PKG_BUILD_DIR)/etc/ztjm-release $(1)/etc/ztjm-release 2>/dev/null || true
endef

# 首次开机把媒体路径指到本主题（幂等，仅写一次）
define Package/luci-theme-ap-wds-ztjm/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
( . /etc/uci-defaults/30_luci-theme-ap-wds-ztjm ) && \
	rm -f /etc/uci-defaults/30_luci-theme-ap-wds-ztjm
rm -rf /tmp/luci-indexcache /tmp/luci-modulecache
exit 0
endef

$(eval $(call BuildPackage,luci-theme-ap-wds-ztjm))
