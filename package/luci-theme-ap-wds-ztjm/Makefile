# ZTJM 主题 Makefile —— 一份通吃 5.4(ipk)/6.18(apk)，按 LINUX_VERSION 选资源
# 覆盖到主题仓: package/luci-theme-ap-wds-ztjm/Makefile
# 与固件仓 nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh 配套：
#   - 编译固件(浅克隆直取)路径：标识由 nwrt-sync-ztjm-theme.sh 写(/etc/ztjm-release)
#   - 单独打包 ipk/apk 路径  ：标识由本 Makefile 的 Build/Compile 写进包内
include $(TOPDIR)/rules.mk

LUCI_DEPENDS:=
LUCI_PKGARCH:=all
PKG_NAME:=luci-theme-ap-wds-ztjm
PKG_LICENSE:=MIT

# ---- 按内核大版本选资源目录 + 版本号 + 包格式（绝不可混用）----
#  5.4 内核 → OpenWrt 21.x 系列 → 产物 .ipk（opkg）
#  6.18 内核 → OpenWrt 25.x 系列 → 产物 .apk（apk，新包格式）
#  LINUX_VERSION 由 buildroot 传入(如 6.18.64 / 5.4.284)，取首段判大版本
_KVER:=$(firstword $(subst ., ,$(LINUX_VERSION)))
ifeq ($(_KVER),5)
  ZTJM_FAM:=5.4
  ZTJM_PKGFMT:=ipk
  PKG_VERSION:=21.02
  PKG_RELEASE:=1
else ifeq ($(_KVER),6)
  ZTJM_FAM:=6.18
  ZTJM_PKGFMT:=apk
  PKG_VERSION:=25.12
  PKG_RELEASE:=1
else
  # 识别不了默认按 6.18(25.x/apk)，并告警（不静默用错）
  ZTJM_FAM:=6.18
  ZTJM_PKGFMT:=apk
  PKG_VERSION:=25.12
  PKG_RELEASE:=1
  $(warning [ztjm] 无法识别 LINUX_VERSION='$(LINUX_VERSION)'，默认按 6.18/25.x 选资源)
endif
# 包显示名带内核系列，便于区分两个安装包
LUCI_TITLE:=ZTJM AP/WDS Theme (内核$(ZTJM_FAM) / OpenWrt $(PKG_VERSION) / $(ZTJM_PKGFMT))

# 资源目录候选（按优先级）：
#   1) 仓库根 resources-<fam>/      ← 本仓库标准布局（整理后）
#   2) 主题包源码-<fam>/resources  ← 兼容旧的外部布局
#   3) 主题包源码-<fam>/
#   4) htdocs/luci-static/ztjm     ← 兜底，保证绝不打到空包
# 注意：不用 $(abspath)（include 阶段展开时机不稳），改用 $(CURDIR) 前缀规范化
# 定位资源目录：OpenWrt 编译时 CURDIR 可能是 SDK 根，也可能是包目录，两种都要能命中。
# 候选基目录（去重后按序探测）：SDK根/包目录/上两级/上三级
_ZTJM_D1:=$(CURDIR)
_ZTJM_D2:=$(patsubst %/,%,$(dir $(CURDIR)))
_ZTJM_D3:=$(patsubst %/,%,$(dir $(_ZTJM_D2)))
_ZTJM_D4:=$(patsubst %/,%,$(dir $(_ZTJM_D3)))
_ZTJM_BASES:=$(sort $(_ZTJM_D1) $(_ZTJM_D2) $(_ZTJM_D3) $(_ZTJM_D4))
# 在每个基目录下找 resources-<fam> / 主题包源码-<fam>(/resources)
# 注意：wildcard 结果取首个时不能用 $(firstword ...) 内联（逗号会被外层函数误切），先赋变量
_ZTJM_CANDS:=resources-$(ZTJM_FAM) 主题包源码-$(ZTJM_FAM)/resources 主题包源码-$(ZTJM_FAM)
_ZTJM_HIT:=
$(foreach b,$(_ZTJM_BASES),$(foreach c,$(_ZTJM_CANDS),$(if $(wildcard $(b)/$(c)),$(if $(_ZTJM_HIT),,$(eval _ZTJM_HIT:=$(b)/$(c))))))
ZTJM_RES_DIR:=$(if $(_ZTJM_HIT),$(_ZTJM_HIT),$(CURDIR)/htdocs/luci-static/ztjm)

# luci.mk 路径：21.x 在 feeds/luci/，部分 25.x 布局在 package/feeds/luci/
_LUCI_MK:=$(firstword $(wildcard $(TOPDIR)/feeds/luci/luci.mk $(TOPDIR)/package/feeds/luci/luci.mk $(TOPDIR)/package/luci/luci.mk))
ifeq ($(_LUCI_MK),)
  $(error [ztjm] 找不到 luci.mk，请确认已 ./scripts/feeds update -a \&\& ./scripts/feeds install luci)
endif
include $(_LUCI_MK)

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
	@echo "ZTJM_OWRT_VER=$(PKG_VERSION)"        >> $(PKG_BUILD_DIR)/etc/ztjm-release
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
