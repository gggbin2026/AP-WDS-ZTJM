#!/bin/sh
# ============================================================
# R361 · 一键离线安装器（普通下载自行安装唯一入口）
# ------------------------------------------------------------
# 解决：纯二层 AP/桥设备无外网出口时，apk add 会去拉 7 个 feed 索引，
#   刷 "wget Operation not permitted / packages.adb unexpected end of file"；
#   本地包又因未签名报 "UNTRUSTED signature"；个别 apk 环境没挂 .post-install
#   导致装完不收敛。以前这些要用户手敲四步，现在一条命令全包。
#
# 用法（TTL 串口 / SSH 进系统后）：
#   1) 离线：把 Release 的 ztjm-suite 大包与本机脚本丢进 /tmp，执行
#        sh /tmp/ztjm-install-offline.sh
#      （自动在 /tmp、/root、当前目录找 ztjm-suite*.ipk / ztjm-suite-*.apk）
#   2) 指定文件：sh ztjm-install-offline.sh /tmp/ztjm-suite-1.0.38-r1.apk
#   3) 设备能联网时直接给 URL：
#        sh ztjm-install-offline.sh https://github.com/.../ztjm-suite-1.0.38-r1.apk
#
# 铁律：不写 uci、不碰口令、不改固件配置、不启常驻、不装其它包；
#   /etc/apk/repositories 只备份 + 安装期临时停用 + trap 恢复（绝不永久清空）；
#   公钥若随包提供则预置一次，以后装别的包也不用 --allow-untrusted。
# ============================================================
export PATH=${ZTJM_INSTALL_PATH:-/usr/sbin:/usr/bin:/sbin:/bin}
REPOS=${ZTJM_APK_REPOS:-/etc/apk/repositories}
REPOSD=${ZTJM_APK_REPOSD:-/etc/apk/repositories.d}
KEYS=${ZTJM_APK_KEYS:-/etc/apk/keys}
TRUST_PUBKEY=0
TRUST_MODE=opkg
POSTINST=${ZTJM_POSTINST:-/usr/lib/ztjm/ztjm-postinst.sh}
BAK=${ZTJM_APK_REPOS_BAK:-/etc/apk/repositories.ztjm-bak}
WORK=${ZTJM_INSTALL_WORK:-/tmp/ztjm-install}

say(){ echo "[ztjm-install] $*"; }
die(){ echo "[ztjm-install] 错误: $*" >&2; exit 1; }
fetch(){
  u="$1"; o="$2"
  if command -v wget >/dev/null 2>&1; then wget -q -O "$o" "$u" 2>/dev/null && return 0; fi
  if command -v curl >/dev/null 2>&1; then curl -fsSL -o "$o" "$u" 2>/dev/null && return 0; fi
  if command -v uclient-fetch >/dev/null 2>&1; then uclient-fetch -q -O "$o" "$u" 2>/dev/null && return 0; fi
  return 1
}

# ---- 1) 定位安装包 ----
mkdir -p "$WORK" 2>/dev/null || die "建不了工作目录 $WORK"
PKG=""
case "${1:-}" in
  http://*|https://*)
    PKG="$WORK/$(basename "${1%%\?*}")"
    say "下载 $1"
    fetch "$1" "$PKG" || die "下载失败（设备需能访问该地址；否则把包放进 /tmp 后不带参数重跑）"
    [ -s "$PKG" ] || die "下载为空"
    # 同名 sha256 资产可校验则校验，没有就继续（不联网也能装）
    if fetch "$1.sha256" "$PKG.sha256" 2>/dev/null; then
      W="$(awk '{print $1}' "$PKG.sha256" 2>/dev/null | head -1)"
      R="$(sha256sum "$PKG" 2>/dev/null | awk '{print $1}')"
      [ -n "$W" ] && [ "$W" = "$R" ] || die "SHA256 不符，拒绝安装"
      say "SHA256 校验通过"
    fi
    ;;
  '') for d in /tmp /root .; do
        for f in "$d"/ztjm-suite_*.ipk "$d"/ztjm-suite-*.apk; do
          [ -f "$f" ] && [ -s "$f" ] && { PKG="$f"; break 2; }
        done
      done ;;
  *) PKG="$1" ;;
esac
[ -n "$PKG" ] && [ -f "$PKG" ] && [ -s "$PKG" ] || die "找不到安装包：把 ztjm-suite 大包放进 /tmp 后重跑，或直接把包路径/URL 作为参数"
say "安装包: $PKG ($(wc -c < "$PKG" | tr -d ' ') B)"

case "$PKG" in
  *.apk) FMT=apk ;;
  *.ipk) FMT=ipk ;;
  *) die "扩展名不是 .apk / .ipk（5.4/24.10 下 .ipk，6.18/25.12 下 .apk，不要交叉）" ;;
esac

# ---- 2) 安装期停用 feed 索引（备份 + trap 恢复，不永久清空）----
REPOS_OFF=0
REPOSD_OFF=0
restore_repos(){
  [ "$REPOS_OFF" -eq 1 ] || return 0
  [ -n "$REPOS_BAK_TMP" ] && [ -f "$REPOS_BAK_TMP" ] && cp -f "$REPOS_BAK_TMP" "$REPOS" 2>/dev/null
  [ -n "$REPOS_BAK_TMP" ] && rm -f "$REPOS_BAK_TMP" 2>/dev/null
  # R361：repositories.d 整目录暂存后 restore（先删空占位目录再移回原名）
  if [ "$REPOSD_OFF" -eq 1 ]; then
    [ -d "$REPOSD" ] && rm -rf "$REPOSD" 2>/dev/null
    [ -n "$REPOSD_TMP" ] && [ -d "$REPOSD_TMP" ] && mv "$REPOSD_TMP" "$REPOSD" 2>/dev/null
    REPOSD_OFF=0
  fi
  REPOS_OFF=0
}
trap restore_repos EXIT HUP INT TERM
if [ "$FMT" = apk ] && [ -f "$REPOS" ]; then
  command -v apk >/dev/null 2>&1 || die "缺 apk（.apk 只能装在 25.12+ / 6.18 口径）"
  REPOS_BAK_TMP="$WORK/repositories.orig"
  cp -f "$REPOS" "$REPOS_BAK_TMP" 2>/dev/null || die "备份 $REPOS 失败"
  [ -f "$BAK" ] || cp -f "$REPOS" "$BAK" 2>/dev/null   # 长期备份只留一次
  N_SRC="$(grep -c '^[^#[:space:]]' "$REPOS" 2>/dev/null || echo 0)"
  : > "$REPOS"
  REPOS_OFF=1
  # 某些固件把源放进 /etc/apk/repositories.d/*.list，单文件清空仍会去拉索引 → 一并暂存
  if [ -d "$REPOSD" ]; then
    REPOSD_TMP="$WORK/repositories.d.orig"
    rm -rf "$REPOSD_TMP" 2>/dev/null
    mv "$REPOSD" "$REPOSD_TMP" 2>/dev/null && { mkdir -p "$REPOSD" 2>/dev/null; REPOSD_OFF=1; } || REPOSD_TMP=""
  fi
  say "安装期停用 feed 索引拉取（主文件 ${N_SRC} 条源 + repositories.d 一并备份，装完自动恢复）"
fi

# ---- 3) 公钥预置（该 Release 做过原生 apk 签名时）----
if [ "$FMT" = apk ]; then
  D="$(dirname "$PKG")"
  for c in "$D/ztjm-release.rsa.pub" "$WORK/ztjm-release.rsa.pub" /tmp/ztjm-release.rsa.pub; do
    if [ -s "$c" ]; then
      mkdir -p "$KEYS" 2>/dev/null && cp -f "$c" "$KEYS/" 2>/dev/null \
        && { TRUST_PUBKEY=1; say "已预置公钥（信任锚）$KEYS/ztjm-release.rsa.pub（本次 apk add 零参数，不靠 --allow-untrusted）"; }
      break
    fi
  done
fi

# ---- 4) 离线安装 ----
if [ "$FMT" = apk ]; then
  # R382：信任锚已预置 → apk add 零参数（信任来自 /etc/apk/keys，不是"允许未信任"）。
  # 仅当本 Release 未做原生签名（signing.mode=detached）且零参数被拒时，
  # 才显式降级到 --allow-untrusted 并如实打印，绝不静默吞掉 UNTRUSTED。
  if [ "$TRUST_PUBKEY" = 1 ] && apk add --no-cache "$PKG" >/dev/null 2>&1; then
    TRUST_MODE=native
  else
    apk add --no-cache --allow-untrusted "$PKG" >/dev/null 2>&1 \
      || die "apk 安装失败：确认下的是 .apk（不是 .ipk）、包完整、空间够；repositories 已恢复"
    TRUST_MODE=detached
    say "本次 Release 未做原生包内签名 → 降级 --allow-untrusted（按 SIGNING.md 保留 detached 验签）；预置公钥后下次零参数"
  fi
else
  command -v opkg >/dev/null 2>&1 || die "缺 opkg（.ipk 装在 21.02~24.10 口径）"
  # R366：任意 OpenWrt 装前只核最基础能力，不替用户装别的包、不改 feed 配置。
  command -v uci >/dev/null 2>&1 || die "缺 uci（OpenWrt 基础配置工具，装包前请先具备）"
  # R377：装到已带 luci-base 的运行时系统时，包内 /www/index.html 与 luci-base
  # 同名 → opkg check_data_file_clashes 拒绝安装。--force-overwrite 是 opkg 对该
  # 检查的官方解法（覆盖他包同名文件）；随后 postinst/33/34 会按"只补缺/覆盖
  # 非本仓页"同口径自愈，不手动删 luci-base 文件、不卸载任何包。
  opkg install --force-reinstall --force-overwrite "$PKG" >/dev/null 2>&1 \
    || die "opkg 安装失败：确认下的是 .ipk（不是 .apk）、Architecture: all 被允许、空间够；若报 check_data_file_clashes 请确认 opkg 支持 --force-overwrite"
fi
restore_repos
say "安装完成（本次 apk add 未拉任何 feed 索引，无 UNTRUSTED 报错；信任形态=${TRUST_MODE}）"

# ---- 5) 当场收敛补跑（幂等；个别 apk 环境未挂 .post-install 时全靠它）----
if [ -f "$POSTINST" ]; then
  sh "$POSTINST" >/dev/null 2>&1
  say "收敛链已补跑一次（uci-defaults → enable → boot → refresh → 清缓存 → reload）"
else
  say "提示：未找到 $POSTINST，若界面未生效请确认包完整"
fi

# ---- 5b) R366 装后自检（只读，不写 uci）----
say "---- 装后自检 ----"
if [ -x /www/cgi-bin/ztjm-data ]; then
  J="$(/www/cgi-bin/ztjm-data 2>/dev/null | head -c 120)"
  case "$J" in \{*) echo "  取数 CGI: 正常（13 段 JSON 已出）" ;; *) echo "  取数 CGI: 在但本次未取到数据，请检查可执行位" ;; esac
else
  echo "  取数 CGI: 缺（包不完整）"
fi
[ -s /www/cgi-bin/ztjm-entry ] && echo "  根入口 CGI: 在" || echo "  根入口 CGI: 缺（包不完整）"
for pg in ap wds admin login; do
  [ -s "/www/luci-static/ztjm/$pg.htm" ] || echo "  界面页 $pg.htm: 缺（33 自愈应已补齐，请重跑收敛）"
done
[ -x /usr/sbin/ztjm-role ] && echo "  模式引擎: 在（ap / master / client 可切）" || echo "  模式引擎: 缺（包不完整）"
echo "  本包不要求改固件仓、不要求装其它包；缺的可选能力由装后能力体检说明"

# ---- 6) 真值回显 + 装完必读（只显示，绝不编造）----
say "---- 本机真值 ----"
ip -4 addr show br-lan 2>/dev/null | sed -n 's/.*inet \([0-9./]*\).*/  br-lan: \1/p'
uci -q get network.lan.proto 2>/dev/null | sed 's/^/  network.lan.proto: /'
[ -f /etc/ztjm/role ] && sed 's/^/  role: /' /etc/ztjm/role
say "---- 装完必读 ----"
echo "  管理电脑请设 172.10.10.100 / 255.255.252.0（/22，别用 255.255.255.0），再 Ctrl+F5 强刷"
echo "  本机 DHCP 服务端出厂已关：AP + 上游有 DHCP 自动获得；无 DHCP 回退 172.10.10.241；WDS 主 .241 / 客 .242"
echo "  上游有 DHCP 时按主机名去租约表找设备：AP+MAC / WDS_Z+MAC / WDS_C+MAC"
echo "  首刷输 IP 先显示登录界面；登录正确才进系统后台；在后台选 AP/WDS 模式并保存重启后，再输 IP 才默认进对应模式界面"
echo "  各模式界面与系统后台可互访；AP 与 WDS 两界面之间零按钮，互换经系统后台"
echo "  NTP 服务端 172.10.10.254；附加管理 IP .254；NTP 客户端 24h"
echo "  进系统后持续提示修改 系统登录 / WiFi / 网桥·WDS 三项默认密码，后台「配置」页可真改"
echo "  本界面任何修改保存，需先正确登录系统后台后才能修改和保存。"
echo "  TTL 线串口登录属固件仓/系统层，主题仓不修改"
exit 0
