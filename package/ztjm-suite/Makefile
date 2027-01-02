# ============================================================
#  ztjm-suite —— 单包合体（R317）
#  一个安装包里含：主题界面 + 取数后端 + 切换引擎 + 中文资源 + 插件策略
#  给"固件仓只会拉主题/只拉一个文件"的场景：只装这一个就有全套界面与配置。
#
#  与三包【二选一】，不要同时装（文件同路径会被后装者覆盖）。
#  纯 noarch；24.10 SDK → .ipk，25.12 SDK → .apk，同一份 Makefile。
#  R286 口径：只用 SDK 自带的 package.mk，不依赖 feeds/luci.mk。
# ============================================================
include $(TOPDIR)/rules.mk

PKG_NAME:=ztjm-suite
PKG_VERSION:=1.0.1
PKG_RELEASE:=1
PKG_MAINTAINER:=gggbin2026
PKG_LICENSE:=Apache-2.0
PKG_ARCH:=all

include $(INCLUDE_DIR)/package.mk

define Package/ztjm-suite
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=3. Applications
  TITLE:=ZTJM 全套界面单包（主题+界面+取数+切换+中文）
  PKGARCH:=all
  # R362：iwinfo 改为可选运行期能力（精简固件常不编该包），不再进入 Depends；
  #   缺 iwinfo 时无线协商速率/频点/噪声等字段取不到 → 显示 --，绝不编造、绝不阻断安装。
  #   其余四项是界面运行基础，21.02~25.12 全自带，离线 apk add 从 installed 即可满足。
  # R366「任意 OpenWrt 一装即用」：零额外硬依赖。
  # rpcd / uhttpd / jsonfilter / iwinfo / iperf3 在精简或第三方 OpenWrt 上可能没编，
  # 写进 DEPENDS 会让 opkg/apk 在安装期直接判 "no such package"（R362 的 iwinfo
  # 就是这么炸的）。现全部降为运行期能力探测：缺 rpcd 走 CGI 双路径、缺 jsonfilter
  # 走 awk/sed 文本回退、缺 iwinfo 无线字段留 --、缺 iperf3 测速给明确原因、
  # 缺 uhttpd 时 CLI 引擎仍可用并在装后体检里如实提示（不假装界面已托管）。
  # uci 是 OpenWrt 定义性基础组件，保留唯一一项；其余文件全部物理随包。
  DEPENDS:=+uci
  # R320：不再 +ip-full。取数侧已做 busybox ip 文本 / sysfs 三级回退，
  # 老 5.4 QSDK 没编 ip-full（.config 里 is not set）也能拿到 self.ip / self.mac 真值；
  # 去掉可让"退一步真用 opkg install"的依赖解析也不被 ip-full 卡住。
  # 不 DEPENDS 三包本身：合包已物理包含它们的文件，装一个即全有，
  # 不需要包管理器再去解析/下载另外三个包（固件仓只拉一个也不会缺）。
endef

define Package/ztjm-suite/description
  All-in-one ZTJM package: theme, AP/WDS/Admin pages, read-only data backend,
  role switch engine, plugin policy, cross-version adaptation and Chinese
  language resources. Install this ONE package instead of the three separate
  packages when your firmware CI fetches only one file.
  R317: 内置中文词表与中文菜单，界面全中文，不依赖 luci-i18n-base-zh-cn。
endef

define Build/Configure
endef
define Build/Compile
endef

define Package/ztjm-suite/install
	# R317：逐条等价于三包 install 段之和（同一绝对路径源、同一目标），
	# 合包装完与"三包全装"文件布局一致；不依赖包管理器解析 DEPENDS。
	$(INSTALL_DIR) $(1)/www/luci-static/ztjm/css $(1)/www/luci-static/ztjm/js
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/controller $(1)/usr/lib/lua/luci/view/ztjm $(1)/usr/lib/lua/luci/view/themes/ztjm
	$(INSTALL_DIR) $(1)/etc/uci-defaults $(1)/etc/config $(1)/etc/ztjm $(1)/etc/ztjm/i18n
	$(INSTALL_DIR) $(1)/usr/sbin $(1)/usr/bin $(1)/usr/libexec/rpcd $(1)/usr/lib/ztjm
	$(INSTALL_DIR) $(1)/usr/lib/rpcd/acl.d $(1)/usr/share/luci/menu.d $(1)/www/cgi-bin
	$(INSTALL_DIR) $(1)/www/luci-static/resources/view/ztjm
	$(INSTALL_DIR) $(1)/etc/init.d $(1)/usr/lib/ztjm/policy $(1)/lib/upgrade/keep.d

	# --- 主题 luci-theme-ap-wds-ztjm ---
	$(CP) $(TOPDIR)/package/ztjm/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/. $(1)/www/luci-static/ztjm/
	$(CP) $(TOPDIR)/package/ztjm/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/controller/. $(1)/usr/lib/lua/luci/controller/
	$(CP) $(TOPDIR)/package/ztjm/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/. $(1)/usr/lib/lua/luci/view/ztjm/
	# R374：Lua LuCI 按 mediaurlbase basename 找 themes/ztjm/header.htm；纯 HTML 最小模板随包，
	# R392 由 34 唯一写者把 mediaurlbase 归一到 /luci-static/ztjm，不再报 No valid theme found，固件仓零动作。
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/themes/ztjm/header.htm $(1)/usr/lib/lua/luci/view/themes/ztjm/header.htm
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/themes/ztjm/footer.htm $(1)/usr/lib/lua/luci/view/themes/ztjm/footer.htm
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/luci-theme-ap-wds-ztjm/files/etc/uci-defaults/30_luci-theme-ap-wds-ztjm $(1)/etc/uci-defaults/

	# --- 取数后端 ztjm-rpcd ---
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-rpcd/files/usr/bin/ztjm-data.sh $(1)/www/cgi-bin/ztjm-data
	$(INSTALL_CONF) $(TOPDIR)/package/ztjm/ztjm-rpcd/files/etc/uci-defaults/30_ztjm-rpcd $(1)/etc/uci-defaults/30_ztjm-rpcd

	# --- 切换引擎 ztjm-role ---
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/sbin/ztjm-role $(1)/usr/sbin/ztjm-role
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/sbin/ztjm-update $(1)/usr/sbin/ztjm-update
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/libexec/rpcd/ztjm $(1)/usr/libexec/rpcd/ztjm
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/lib/rpcd/acl.d/ztjm.json $(1)/usr/lib/rpcd/acl.d/ztjm.json
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/lib/ztjm/ztjm-role.js $(1)/usr/lib/ztjm/ztjm-role.js
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/share/luci/menu.d/ztjm-role.json $(1)/usr/share/luci/menu.d/ztjm-role.json
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/www/cgi-bin/ztjm-role $(1)/www/cgi-bin/ztjm-role
	$(INSTALL_CONF) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/config/ztjm $(1)/etc/config/ztjm
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/init.d/ztjm-role $(1)/etc/init.d/ztjm-role
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/uci-defaults/30_ztjm-role $(1)/etc/uci-defaults/30_ztjm-role
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/uci-defaults/31_ztjm-plugin-policy $(1)/etc/uci-defaults/31_ztjm-plugin-policy
	$(INSTALL_BIN) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/uci-defaults/32_ztjm-version-adapt $(1)/etc/uci-defaults/32_ztjm-version-adapt
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf $(1)/etc/ztjm/plugin-policy-5.4.conf
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf $(1)/etc/ztjm/plugin-policy-6.18.conf
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/ztjm/plugin-policy-5.4.conf $(1)/usr/lib/ztjm/policy/plugin-policy-5.4.conf
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/ztjm/plugin-policy-6.18.conf $(1)/usr/lib/ztjm/policy/plugin-policy-6.18.conf
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/etc/ztjm/version-adapt-matrix.conf $(1)/etc/ztjm/version-adapt-matrix.conf
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/lib/upgrade/keep.d/ztjm $(1)/lib/upgrade/keep.d/ztjm

	# --- 中文资源（合包内置，只拉这一个也不缺中文；与独立中文包路径不重叠） ---
	$(INSTALL_DATA) ./files/etc/ztjm/i18n/zh-cn.json $(1)/etc/ztjm/i18n/zh-cn.json
	$(INSTALL_DATA) ./files/usr/share/luci/menu.d/ztjm-zh-cn.json $(1)/usr/share/luci/menu.d/ztjm-zh-cn.json
	# R436：真后台菜单「↩ 返回仿 UBNT 模式界面」+ 零接口重定向视图 + 自愈副本
	$(INSTALL_DATA) ./files/usr/share/luci/menu.d/ztjm-mode-link.json $(1)/usr/share/luci/menu.d/ztjm-mode-link.json
	# R437：UBNT 皮左侧菜单彩色图标覆盖层（接线主件追加进 ubnt/cascade.css）
	$(INSTALL_DATA) ./files/www/luci-static/ztjm/ztjm-menu-icons.css $(1)/www/luci-static/ztjm/ztjm-menu-icons.css
	$(INSTALL_DATA) ./files/www/luci-static/resources/view/ztjm/mode.js $(1)/www/luci-static/resources/view/ztjm/mode.js
	$(INSTALL_DATA) ./files/www/luci-static/resources/view/ztjm/upgrade.js $(1)/www/luci-static/resources/view/ztjm/upgrade.js
	$(INSTALL_DATA) ./files/www/luci-static/resources/view/ztjm/mode.js $(1)/usr/lib/ztjm/ztjm-mode-view.js
	$(INSTALL_DATA) ./files/www/luci-static/resources/view/ztjm/upgrade.js $(1)/usr/lib/ztjm/ztjm-upgrade-view.js
	# R337：普通下载安装的当场收敛脚本（postinst 调用；也供 apk 侧手动补跑）
	$(INSTALL_BIN) ./files/usr/lib/ztjm/ztjm-postinst.sh $(1)/usr/lib/ztjm/ztjm-postinst.sh
# R396：装后契约自检（包管理器没跑 postinst 时，由既有触发点补一次收敛）
	$(INSTALL_BIN) ./files/usr/lib/ztjm/ztjm-install-settle.sh $(1)/usr/lib/ztjm/ztjm-install-settle.sh
	# R391：刷机后「没主题界面」一次性定性 + 自愈（复用 33/34/引擎口径，TTL 可上传单跑）
	$(INSTALL_BIN) ./files/usr/sbin/ztjm-fix-ui $(1)/usr/sbin/ztjm-fix-ui
	# R338：根入口分流三件套 + 入口页自愈模板（不改 uhttpd 配置/不写 index_page）
	$(INSTALL_BIN) ./files/www/cgi-bin/ztjm-entry $(1)/www/cgi-bin/ztjm-entry
	# R393 根修：不装机 /www/index.html —— 运行时 opkg/apk 安装时该文件由 luci-base 提供，
	#   带它会触发 check_data_file_clashes 且 LuCI 界面安装无法注入 --force-overwrite。
	#   模板随包落 /usr/lib/ztjm/ztjm-entry-index.html，由 33/34/postinst/引擎「只补缺」自愈铺页；
	#   编译进 files/ 的形态由接线主件解包后从模板补写，34 项映射与硬断言不破。
	$(INSTALL_DATA) ./files/www/ztjm.html $(1)/www/ztjm.html
	$(INSTALL_DATA) ./files/usr/lib/ztjm/ztjm-entry-index.html $(1)/usr/lib/ztjm/ztjm-entry-index.html

	# --- R324 真机症状根治（5.4 刷机实测：点什么都没反应 / 数值全 -- / 免密进后台） ---
	# ① 角色切换 JS 直装静态目录：原先只装 /usr/lib/ztjm/ztjm-role.js，
	#    靠 30_ztjm-role 的 uci-defaults 软链接补到 js/，装配树铺文件时链路易断 → 按钮无监听。
	$(INSTALL_DATA) $(TOPDIR)/package/ztjm/ztjm-role/files/usr/lib/ztjm/ztjm-role.js $(1)/www/luci-static/ztjm/js/ztjm-role.js
	# ② UBNT 风登录页（完整独立 HTML，form 交 LuCI sysauth，主题仓不碰口令）；
	#    同时放一份到 LuCI view 目录供固件仓 sysauth 主题化引用。
	$(INSTALL_DATA) ./files/www/luci-static/ztjm/login.htm $(1)/www/luci-static/ztjm/login.htm
	$(INSTALL_DATA) ./files/www/luci-static/ztjm/login.htm $(1)/usr/lib/lua/luci/view/ztjm/login.htm
	# ③ 资源自愈 uci-defaults（只补缺、不写 uci、不启服务、不碰密码）
	$(INSTALL_BIN) ./files/etc/uci-defaults/33_ztjm-ui-entry $(1)/etc/uci-defaults/33_ztjm-ui-entry
	# R339：根入口唯一写者（主题包全责，固件仓零配置零脚本）
	$(INSTALL_BIN) ./files/etc/uci-defaults/34_ztjm-entry-guard $(1)/etc/uci-defaults/34_ztjm-entry-guard
	# ④ R333 LAN DHCP 回退快速响应（非常驻，逻辑复用引擎 lan_fallback_check）
	$(INSTALL_DIR) $(1)/etc/hotplug.d/iface
	$(INSTALL_BIN) ./files/etc/hotplug.d/iface/99-ztjm-lan-fallback $(1)/etc/hotplug.d/iface/99-ztjm-lan-fallback
	# ⑤ R362：开机收敛链软链随包走（编译进 files/ 不走 postinst enable）。
	#   6.18 主件另有幂等 ln -sfn 同款兜底；5.4 仓零脚本覆盖也必须有 S96，
	#   否则开机没人跑 ztjm-role boot → network.lan 停在固件默认 192.168.1.1。
	$(INSTALL_DIR) $(1)/etc/rc.d
	ln -sf ../init.d/ztjm-role $(1)/etc/rc.d/S96ztjm-role
endef

define Package/ztjm-suite/postinst
#!/bin/sh
# R337：普通下载安装（opkg install / apk add）当场收敛唯一入口。
# 编译进固件（解包进 files/）时 IPKG_INSTROOT 非空，直接退出，不执行收敛。
# 完整逻辑放在随包的 /usr/lib/ztjm/ztjm-postinst.sh，便于护栏实桩与手动补跑；
# 任何一步失败都由该脚本 exit 0 兜住，绝不把 opkg/apk 安装判成失败。
[ -n "$${IPKG_INSTROOT}" ] && exit 0
[ -x /usr/lib/ztjm/ztjm-postinst.sh ] && /usr/lib/ztjm/ztjm-postinst.sh
exit 0
endef

$(eval $(call BuildPackage,ztjm-suite))
