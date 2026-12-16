# ============================================================
#  luci-theme-ap-wds-ztjm  —  AP / WDS / 后台 三套同款 UBNT 深色主题
#  特点：按“内核大版本”自动选择资源目录（5.4 / 6.18），一份 Makefile 通吃
#        编译期把 主题包源码-5.4 或 主题包源码-6.18 的 resources 装进固件
# ============================================================
include $(TOPDIR)/rules.mk

LUCI_TITLE:=AP-WDS-ZTJM Theme (UBNT dark, kernel-aware)
LUCI_DEPENDS:=+luci-base
LUCI_PKGARCH:=all
PKG_NAME:=luci-theme-ap-wds-ztjm
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_MAINTAINER:=gggbin2026

include $(TOPDIR)/feeds/luci/luci.mk

# ------------------------------------------------------------
#  内核大版本判定：从 buildroot 传入的 $(LINUX_VERSION)（如 5.4.234 / 6.18.0）
#  取第一段大版本号，决定用哪套资源目录
# ------------------------------------------------------------
ZTJM_KVER:=$(firstword $(subst ., ,$(LINUX_VERSION)))

ifeq ($(ZTJM_KVER),6)
  ZTJM_RES_DIR:=主题包源码-6.18/resources
  ZTJM_KVER_NAME:=6.18
else ifeq ($(ZTJM_KVER),5)
  ZTJM_RES_DIR:=主题包源码-5.4/resources
  ZTJM_KVER_NAME:=5.4
else
  # 识别不了时默认走 6.18，并打出告警，避免静默用错
  ZTJM_RES_DIR:=主题包源码-6.18/resources
  ZTJM_KVER_NAME:=6.18-unknown
  $(warning [ztjm-theme] 未能从 LINUX_VERSION='$(LINUX_VERSION)' 判定内核，默认使用 6.18 资源)
endif

# 主题在固件里的落地路径
ZTJM_WWW:=/www/luci-static/ztjm

# 资源根目录：优先用“内核专属”目录，缺失则回退到仓库根 resources/
ZTJM_SRC_KERNEL:=$(CURDIR)/../../$(ZTJM_RES_DIR)
ZTJM_SRC_FALLBACK:=$(CURDIR)/../../resources

define Package/luci-theme-ap-wds-ztjm/description
  AP / WDS / 后台 三套同款 UBNT 深色主题。
  按内核大版本自动选用 主题包源码-5.4 或 主题包源码-6.18 的静态资源，
  纯静态 CSS + 一次性 uci-defaults，无常驻服务、无内核模块。
  当前选定内核: $(ZTJM_KVER_NAME)   资源: $(ZTJM_RES_DIR)
endef

# ------------------------------------------------------------
#  安装：把选定内核的 resources 拷进 /www/luci-static/ztjm
# ------------------------------------------------------------
define Build/Compile
	rm -rf $(CURDIR)/.ztjm-build
	mkdir -p $(CURDIR)/.ztjm-build
	if [ -d "$(ZTJM_SRC_KERNEL)" ]; then \
		cp -a "$(ZTJM_SRC_KERNEL)/." "$(CURDIR)/.ztjm-build/"; \
	elif [ -d "$(ZTJM_SRC_FALLBACK)" ]; then \
		echo "[ztjm-theme] 警告: 未找到 $(ZTJM_RES_DIR)，回退到 resources/"; \
		cp -a "$(ZTJM_SRC_FALLBACK)/." "$(CURDIR)/.ztjm-build/"; \
	else \
		echo "[ztjm-theme] 错误: 既无 $(ZTJM_RES_DIR) 也无 resources/"; \
		exit 1; \
	fi
	# 去掉可能的编辑器/系统垃圾，保持固件干净
	find "$(CURDIR)/.ztjm-build" -type f \( -name '.DS_Store' -o -name 'Thumbs.db' -o -name '*.swp' \) -delete
endef

define Package/luci-theme-ap-wds-ztjm/install
	$(INSTALL_DIR) $(1)$(ZTJM_WWW)
	$(CP) -a $(CURDIR)/.ztjm-build/. $(1)$(ZTJM_WWW)/
	# 内核标识文件：刷机后 cat /www/luci-static/ztjm/.ztjm-kernel 即可区分 5.4 / 6.18
	printf 'ZTJM_KERNEL=%s\nZTJM_KERNEL_RAW=%s\nZTJM_RES=%s\nZTJM_THEME_VER=%s-%s\n' \
		"$(ZTJM_KVER_NAME)" "$(LINUX_VERSION)" "$(ZTJM_RES_DIR)" "$(PKG_VERSION)" "$(PKG_RELEASE)" \
		> $(1)$(ZTJM_WWW)/.ztjm-kernel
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
