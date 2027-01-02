#!/bin/sh
# ============================================================
# R408 · 普通 OpenWrt 一次性安装器（现行三模式主题包唯一照抄命令）
# ------------------------------------------------------------
# 适用：任何已开机的普通 OpenWrt（21.02~24.10 用 .ipk / opkg，
#       25.12+ 用 .apk / apk），不要求是主题仓对接的两个固件仓的固件。
#
# 解决三件让"装不上 / 装完看不到"的老问题：
#   ① apk 本地包未预置信任锚 → UNTRUSTED signature；无外网时还会拉 feed 索引报
#      "wget Operation not permitted / packages.adb unexpected end of file"；
#   ② 一次装多个模式包 → 同名界面文件互相覆盖（clash / 进错界面），一次只装一个；
#   ③ 装完不知道从哪进、数值为什么是 "--" → 装后自检 + 真值回显如实打印。
#
# 用法（TTL 串口 / SSH / LuCI 上传后执行，任选其一）：
#   sh /tmp/ztjm-install-offline.sh /tmp/ztjm-theme-ap_1.0.1-1_all.ipk
#   sh /tmp/ztjm-install-offline.sh /tmp/ztjm-theme-wds-master_1.0.1-1_all.ipk
#   sh /tmp/ztjm-install-offline.sh /tmp/ztjm-theme-wds-client-1.0.1-r1.apk
#   sh /tmp/ztjm-install-offline.sh <包 URL>          # 设备能联网时
#   sh /tmp/ztjm-install-offline.sh                  # 自动在 /tmp /root ./ 找唯一一个模式包
#   sh /tmp/ztjm-install-offline.sh --status          # R415 只读诊断：不装包、不写 uci、不碰包数据库
#   sh /tmp/ztjm-install-offline.sh --dry-run         # 同 --status（现行安装器不预演安装动作）
# 选哪个包：按自己固件/期望的模式，从 latest-release.json 的 mode_packages
#   或下载页取对应 `ztjm-theme-ap` / `ztjm-theme-wds-master` / `ztjm-theme-wds-client` 资产。
#
# 铁律（R405 分工，安装器属 Release 资产、不进装机包）：
#   不写 uci、不碰 /etc/shadow、不改 uhttpd、不改固件配置、不装其它包、不启常驻、无运行期包依赖（R413）；
#   /etc/apk/repositories 只备份 + 安装期临时停用 + trap 恢复（绝不永久清空）；
#   包内 14 个文件（R438：含 R436 回模式菜单/视图、R437 系统更新视图/图标 CSS）全是新路径、
#   不装 /www/index.html → 零 clash，opkg 无需 --force-overwrite。
#   R438：装后自检与 --status 对齐现行 14 文件清单 + 真跑「进界面 / 进系统后台」两条入口 CGI，
#   防止后续轮次修固件仓接线时把普通系统直接安装这条链路弄丢。
# ============================================================
export PATH=${ZTJM_INSTALL_PATH:-/usr/sbin:/usr/bin:/sbin:/bin}
REPOS=${ZTJM_APK_REPOS:-/etc/apk/repositories}
REPOSD=${ZTJM_APK_REPOSD:-/etc/apk/repositories.d}
KEYS=${ZTJM_APK_KEYS:-/etc/apk/keys}
TRUST_PUBKEY=0
TRUST_MODE=opkg
BAK=${ZTJM_APK_REPOS_BAK:-/etc/apk/repositories.ztjm-bak}
WORK=${ZTJM_INSTALL_WORK:-/tmp/ztjm-install}
PUBNAME=ztjm-release.rsa.pub

say(){ echo "[ztjm-install] $*"; }
die(){ echo "[ztjm-install] 错误: $*" >&2; exit 1; }
fetch(){
  u="$1"; o="$2"
  if command -v wget >/dev/null 2>&1; then wget -q -O "$o" "$u" 2>/dev/null && return 0; fi
  if command -v curl >/dev/null 2>&1; then curl -fsSL -o "$o" "$u" 2>/dev/null && return 0; fi
  if command -v uclient-fetch >/dev/null 2>&1; then uclient-fetch -q -O "$o" "$u" 2>/dev/null && return 0; fi
  return 1
}

# ---- 0) R415 · 只读诊断（参考 UniWRT 安装器可观测性；不装包、不写 uci、不碰包数据库）----
# 对齐 UniWRT "checks the package database" 与 "static checks" 的排障思路：
# 把包管理器、已装模式包、装机文件、取数能力、资源缓存戳一次打印完，贴回即可定位。
if [ "${1:-}" = "--status" ] || [ "${1:-}" = "--dry-run" ]; then
  say "---- 只读诊断（不安装、不写 uci、不启服务、不碰包数据库写操作）----"
  if command -v apk >/dev/null 2>&1; then say "包管理器: apk（25.12+ / .apk）"
  elif command -v opkg >/dev/null 2>&1; then say "包管理器: opkg（21.02~24.10 / .ipk）"
  else say "包管理器: 未发现 apk / opkg（普通 OpenWrt 应至少有其一）"; fi
  [ -r /etc/os-release ] && sed -n 's/^VERSION_ID=/  OpenWrt 版本: /p' /etc/os-release 2>/dev/null | head -1
  INST=""
  if command -v opkg >/dev/null 2>&1; then INST="$(opkg list-installed 2>/dev/null | grep '^ztjm-theme-' || true)"; fi
  if command -v apk >/dev/null 2>&1; then INST="$INST $(apk info 2>/dev/null | grep '^ztjm-theme-' || true)"; fi
  case "$INST" in *ztjm-theme-*) echo "  已装模式包: $INST" ;; *) echo "  已装模式包: 无（或包管理器不可读）" ;; esac
  MISS=0
  # R438 现行 14 文件（R434 起零独立 admin 面板，核 admin.htm 会误报"不齐"）
  for f in /www/luci-static/ztjm/css/cascade.css /www/luci-static/ztjm/js/ztjm.js \
           /www/luci-static/ztjm/login.htm /www/ztjm.html \
           /usr/lib/ztjm/ztjm-entry-index.html /etc/ztjm/i18n/zh-cn.json \
           /usr/share/luci/menu.d/ztjm-zh-cn.json /usr/share/luci/menu.d/ztjm-mode-link.json \
           /www/luci-static/resources/view/ztjm/mode.js \
           /www/luci-static/resources/view/ztjm/upgrade.js \
           /www/luci-static/ztjm/ztjm-menu-icons.css; do
    [ -s "$f" ] || { echo "  缺: $f"; MISS=1; }
  done
  for f in /www/cgi-bin/ztjm-data /www/cgi-bin/ztjm-entry; do
    [ -x "$f" ] || { echo "  缺或不可执行: $f"; MISS=1; }
  done
  # 模式界面页（三模式包只装一个）
  P="$(ls /www/luci-static/ztjm/ap.htm /www/luci-static/ztjm/wds.htm 2>/dev/null | head -1)"
  [ -s "$P" ] || { echo "  缺: 模式界面页 ap.htm / wds.htm"; MISS=1; }
  [ "$MISS" = 0 ] && echo "  装机清单: 14 文件齐（含 2 个可执行 CGI）" || echo "  装机清单: 不齐（贴回本段可定位）"
  if [ -x /www/cgi-bin/ztjm-data ]; then
    J="$(/www/cgi-bin/ztjm-data 2>/dev/null | head -c 160)"
    case "$J" in *'{'*) echo "  13 段取数 CGI: 正常（本机真值，缺能力 null → --）" ;;
                 *) echo "  13 段取数 CGI: 本次未出 JSON（核可执行位 / /tmp 可写）" ;; esac
  fi
  E="$(/www/cgi-bin/ztjm-entry 2>/dev/null | sed -n 's/^Location: //p' | head -1)"
  [ -n "$E" ] && echo "  根入口 CGI（进界面）: 302 → $E"
  A="$(QUERY_STRING=admin=1 /www/cgi-bin/ztjm-entry 2>/dev/null | sed -n 's/^Location: //p' | head -1)"
  [ -n "$A" ] && echo "  进系统后台: 界面点「系统后台」→ 302 → $A → LuCI sysauth → /cgi-bin/luci/（真后台）"
  [ -s /www/luci-static/resources/view/ztjm/upgrade.js ] && echo "  后台「⬆ 系统更新」菜单: 视图齐，落 LuCI 原生备份/升级页"
  ST="$(grep -rhoE '\?v=[0-9A-Za-z.\-]+' /www/luci-static/ztjm/*.htm 2>/dev/null | sort -u | tr '\n' ' ')"
  [ -n "$ST" ] && echo "  静态资源版本戳: $ST（跟随发布版本，升级后一次硬刷新即可）" \
                || echo "  静态资源版本戳: 未读到（页面缺失或格式异常）"
  uci -q get uhttpd.main.index_page 2>/dev/null | sed 's/^/  uhttpd.main.index_page: /'
  say "---- 诊断结束 ----"
  echo "  装/更新后浏览器硬刷新一次（Ctrl+Shift+R / Cmd+Shift+R）；资源 ?v= 随版本变，只需一次"
  echo "  不做 --rollback：现行三模式包无配置层、无主题切换，回滚=装回另一模式包（一次只装一个）"
  exit 0
fi

# ---- 1) 定位安装包（一次只装一个模式包）----
mkdir -p "$WORK" 2>/dev/null || die "建不了工作目录 $WORK"
PKG=""
case "${1:-}" in
  http://*|https://*)
    PKG="$WORK/$(basename "${1%%\?*}")"
    say "下载 $1"
    fetch "$1" "$PKG" || die "下载失败（设备需能访问该地址；否则把模式包放进 /tmp 后带路径重跑）"
    [ -s "$PKG" ] || die "下载为空"
    if fetch "$1.sha256" "$PKG.sha256" 2>/dev/null; then
      W="$(awk '{print $1}' "$PKG.sha256" 2>/dev/null | head -1)"
      R="$(sha256sum "$PKG" 2>/dev/null | awk '{print $1}')"
      [ -n "$W" ] && [ "$W" = "$R" ] || die "SHA256 不符，拒绝安装"
      say "SHA256 校验通过"
    fi
    # 同 Release 的 apk 原生签名公钥一并取（可选，不联网也能继续）
    UBASE="${1%/*}"
    fetch "$UBASE/$PUBNAME" "$WORK/$PUBNAME" 2>/dev/null || rm -f "$WORK/$PUBNAME"
    ;;
  *) if [ -n "${1:-}" ]; then PKG="$1"; else
       FOUND=""
       for d in /tmp /root .; do
         for f in "$d"/ztjm-theme-*_*.ipk "$d"/ztjm-theme-*-*.apk; do
           [ -f "$f" ] && [ -s "$f" ] || continue
           FOUND="$FOUND $f"
         done
       done
       N=0; for f in $FOUND; do N=$((N+1)); PKG="$f"; done
       [ "$N" -eq 0 ] && die "找不到模式包：把对应 ztjm-theme-*.ipk / .apk 放进 /tmp 后重跑，或直接带包路径/URL"
       [ "$N" -gt 1 ] && die "发现 $N 个模式包，一次只装一个：$FOUND（同名界面文件会互相覆盖；请按固件模式选一个）"
     fi ;;
esac
[ -n "$PKG" ] && [ -f "$PKG" ] && [ -s "$PKG" ] || die "安装包不存在或为空：$PKG"
say "安装包: $PKG ($(wc -c < "$PKG" | tr -d ' ') B)"
case "$PKG" in
  *.apk) FMT=apk ;;
  *.ipk) FMT=ipk ;;
  *) die "扩展名不是 .apk / .ipk（21.02~24.10 下 .ipk，25.12+ 下 .apk，不要交叉内核格式）" ;;
esac
case "$(basename "$PKG")" in
  ztjm-theme-ap_*.ipk|ztjm-theme-ap-*.apk) MODE=ap; PAGE=ap.htm; LABEL="AP 接入点" ;;
  ztjm-theme-wds-master_*.ipk|ztjm-theme-wds-master-*.apk) MODE=wds-master; PAGE=wds.htm; LABEL="WDS 主模式" ;;
  ztjm-theme-wds-client_*.ipk|ztjm-theme-wds-client-*.apk) MODE=wds-client; PAGE=wds.htm; LABEL="WDS 客户端" ;;
  *) die "不是现行三模式主题包（ztjm-theme-ap / ztjm-theme-wds-master / ztjm-theme-wds-client）；ztjm-suite 合包为 R405 前历史归档，不再产出" ;;
esac
say "模式: $LABEL（$MODE）"

# ---- 2) 安装期停用 feed 索引（备份 + trap 恢复，不永久清空）----
REPOS_OFF=0
REPOSD_OFF=0
restore_repos(){
  [ "$REPOS_OFF" -eq 1 ] || return 0
  [ -n "$REPOS_BAK_TMP" ] && [ -f "$REPOS_BAK_TMP" ] && cp -f "$REPOS_BAK_TMP" "$REPOS" 2>/dev/null
  [ -n "$REPOS_BAK_TMP" ] && rm -f "$REPOS_BAK_TMP" 2>/dev/null
  if [ "$REPOSD_OFF" -eq 1 ]; then
    [ -d "$REPOSD" ] && rm -rf "$REPOSD" 2>/dev/null
    [ -n "$REPOSD_TMP" ] && [ -d "$REPOSD_TMP" ] && mv "$REPOSD_TMP" "$REPOSD" 2>/dev/null
    REPOSD_OFF=0
  fi
  REPOS_OFF=0
}
trap restore_repos EXIT HUP INT TERM
if [ "$FMT" = apk ]; then
  command -v apk >/dev/null 2>&1 || die "缺 apk（.apk 只能装在 25.12+ 口径；21.02~24.10 请下 .ipk）"
  if [ -f "$REPOS" ]; then
    REPOS_BAK_TMP="$WORK/repositories.orig"
    cp -f "$REPOS" "$REPOS_BAK_TMP" 2>/dev/null || die "备份 $REPOS 失败"
    [ -f "$BAK" ] || cp -f "$REPOS" "$BAK" 2>/dev/null
    N_SRC="$(grep -c '^[^#[:space:]]' "$REPOS" 2>/dev/null || echo 0)"
    : > "$REPOS"
    REPOS_OFF=1
    if [ -d "$REPOSD" ]; then
      REPOSD_TMP="$WORK/repositories.d.orig"
      rm -rf "$REPOSD_TMP" 2>/dev/null
      mv "$REPOSD" "$REPOSD_TMP" 2>/dev/null && { mkdir -p "$REPOSD" 2>/dev/null; REPOSD_OFF=1; } || REPOSD_TMP=""
    fi
    say "安装期停用 feed 索引拉取（主文件 ${N_SRC} 条源 + repositories.d 一并备份，装完自动恢复）"
  fi
  # ---- 3) 公钥预置（该 Release 做过原生 apk 签名时）----
  D="$(dirname "$PKG")"
  for c in "$D/$PUBNAME" "$WORK/$PUBNAME" /tmp/$PUBNAME; do
    if [ -s "$c" ]; then
      mkdir -p "$KEYS" 2>/dev/null && cp -f "$c" "$KEYS/" 2>/dev/null \
        && { TRUST_PUBKEY=1; say "已预置公钥（信任锚）$KEYS/$PUBNAME（本次 apk add 零参数，不靠 --allow-untrusted）"; }
      break
    fi
  done
fi

# ---- 4) 一次性安装 ----
if [ "$FMT" = apk ]; then
  # 信任锚已预置 → apk add 零参数；仅本 Release 未做原生签名（detached）且零参数被拒时，
  # 才显式降级 --allow-untrusted 并如实打印，绝不静默吞掉 UNTRUSTED。
  if [ "$TRUST_PUBKEY" = 1 ] && apk add --no-cache "$PKG" >/dev/null 2>&1; then
    TRUST_MODE=native
  else
    apk add --no-cache --allow-untrusted "$PKG" >/dev/null 2>&1 \
      || die "apk 安装失败：确认下的是 .apk（不是 .ipk）、包完整、空间够；repositories 已恢复"
    TRUST_MODE=detached
    say "本次 Release 未做原生包内签名 → 降级 --allow-untrusted（按 SIGNING.md 保留 detached 验签）；预置公钥后下次零参数"
  fi
else
  command -v opkg >/dev/null 2>&1 || die "缺 opkg（.ipk 装在 21.02~24.10 口径；25.12+ 请下 .apk）"
  # R413：不因缺 uci 判死（参考酷猫主题装即用）。包无运行期依赖声明，CGI 全走能力探测，
  #   极简系统缺 uci 仍出合法 13 段 JSON、页面缺项显示 --，安装照常成功。
  command -v uci >/dev/null 2>&1 || say "提示：本机无 uci，安装照常；取数 CGI 的配置类读数会显示 --（能力探测，不挂服务）"
  # R393/R408：包内不装 /www/index.html → 与 luci-base 零 clash，opkg install 零参数直接过，
  # 不需要 --force-overwrite（R377 历史口径作废），也不卸载/覆盖任何别的包。
  opkg install "$PKG" >/dev/null 2>&1 \
    || die "opkg 安装失败：确认下的是 .ipk（不是 .apk）、Architecture: all 被允许、空间够；若已装过另一个模式包请先 opkg remove 它再装本包"
fi
restore_repos
say "安装完成（一次成功、无需重启服务；信任形态=${TRUST_MODE}）"

# ---- 5) 装后自检（只读；R438 对齐现行 14 文件清单，不查历史引擎/收敛链）----
say "---- 装后自检 ----"
MISS=0
for f in /www/luci-static/ztjm/css/cascade.css /www/luci-static/ztjm/js/ztjm.js \
         /www/luci-static/ztjm/login.htm /www/luci-static/ztjm/"$PAGE" /www/ztjm.html \
         /usr/lib/ztjm/ztjm-entry-index.html /etc/ztjm/i18n/zh-cn.json \
         /usr/share/luci/menu.d/ztjm-zh-cn.json /usr/share/luci/menu.d/ztjm-mode-link.json \
         /www/luci-static/resources/view/ztjm/mode.js \
         /www/luci-static/resources/view/ztjm/upgrade.js \
         /www/luci-static/ztjm/ztjm-menu-icons.css; do
  [ -s "$f" ] || { echo "  缺: $f"; MISS=1; }
done
for f in /www/cgi-bin/ztjm-data /www/cgi-bin/ztjm-entry; do
  [ -x "$f" ] || { echo "  缺或不可执行: $f"; MISS=1; }
done
[ "$MISS" = 0 ] && echo "  14 文件齐（含 2 个可执行 CGI）" || echo "  装机清单不齐，请核包完整后重装本模式包"
if [ -x /www/cgi-bin/ztjm-data ]; then
  J="$(/www/cgi-bin/ztjm-data 2>/dev/null | head -c 200)"
  case "$J" in *'{'*) echo "  取数 CGI: 正常（13 段 JSON 已出，只报本机真值）" ;; *) echo "  取数 CGI: 本次未取到数据，请核可执行位与 /tmp 可写" ;; esac
else
  echo "  取数 CGI: 缺（包不完整）"
fi
E="$(/www/cgi-bin/ztjm-entry 2>/dev/null | sed -n 's/^Location: //p' | head -1)"
[ -n "$E" ] && echo "  根入口 CGI（进界面）: 302 → $E" || echo "  根入口 CGI: 未出 302（包不完整）"
A="$(QUERY_STRING=admin=1 /www/cgi-bin/ztjm-entry 2>/dev/null | sed -n 's/^Location: //p' | head -1)"
[ -n "$A" ] && echo "  进系统后台: 302 → $A（登录页 → LuCI sysauth → /cgi-bin/luci/ 真后台）" \
            || echo "  进系统后台: admin=1 未出 302（请核 /www/cgi-bin/ztjm-entry）"
[ -s /www/luci-static/resources/view/ztjm/upgrade.js ] \
  && echo "  后台菜单「⬆ 系统更新」: 视图齐（→ LuCI 原生备份/升级页，可刷 sysupgrade 固件）"

# ---- 6) 真值回显 + 装完必读（只显示，绝不编造）----
say "---- 本机真值 ----"
ip -4 addr show br-lan 2>/dev/null | sed -n 's/.*inet \([0-9./]*\).*/  br-lan: \1/p'
uci -q get uhttpd.main.index_page 2>/dev/null | sed 's/^/  uhttpd.main.index_page: /'
say "---- 装完必读 ----"
echo "  进界面：浏览器开 http://<设备IP>/ztjm.html （→ /cgi-bin/ztjm-entry → $LABEL 界面）"
echo "  装/更新后浏览器硬刷新一次（Ctrl+Shift+R / Cmd+Shift+R）：静态资源 ?v= 跟随发布版本，只需一次，不是每次都要"
echo "  普通 OpenWrt 不改 uhttpd 配置：本安装器不写 uci；若想输裸 IP 直达，请自行设 uhttpd.main.index_page=ztjm.html（固件仓出厂固化的做法）"
echo "  模式界面 ↔ 系统后台互相进入：界面点「系统后台」→ 主题登录页 → LuCI 标准 sysauth → /cgi-bin/luci/ 真后台（后台菜单含「⬆ 系统更新」）"
echo "  后台登录走 LuCI 标准 sysauth：普通 OpenWrt 已装 LuCI 即可用；未装 LuCI 时后台不可用（界面本身照常显示）"
echo "  界面数值 = ztjm-data 读本机 uci/iw/iwinfo//proc//sys/ip 的 13 段真值；全为能力探测，缺哪项显示 --，不挂依赖服务、绝不补演示值"
echo "  本包不改网络、不碰口令、不装插件、不启常驻、不做模式切换；配置归固件仓/设备本身"
exit 0
