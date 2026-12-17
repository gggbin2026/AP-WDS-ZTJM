#!/bin/sh
# ZTJM 主题安装器 —— 自动识别 APK(25.x) / IPK(5.4、6.18) 并安装
# 用法：
#   sh install.sh              # 自动探测，装全部四个子包
#   sh install.sh base ap wds # 只装指定子包
# 环境变量：
#   ZTJM_NO_ROOT=1   不覆盖根路径 /（保留 LuCI 首页）
#   ZTJM_DEFAULT=wds 输 IP 默认落地页（默认 ap）
set -e

PKG_BASE=${PKG_BASE:-ztjm-theme-base}
PKG_AP=${PKG_AP:-ztjm-theme-ap}
PKG_WDS=${PKG_WDS:-ztjm-theme-wds}
PKG_LUCI=${PKG_LUCI:-ztjm-theme-luci}
D=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

say(){ echo "[ztjm] $*"; }
die(){ echo "[ztjm][ERR] $*" >&2; exit 1; }

# —— 探测包管理格式 ——
if command -v apk >/dev/null 2>&1 && [ -f /etc/apk/arch ]; then
  FMT=apk
elif command -v opkg >/dev/null 2>&1; then
  FMT=opkg
else
  FMT=unknown
fi
say "检测到包格式: $FMT"

# —— 落配置 ——
mkdir -p /etc/config
if [ ! -f /etc/config/ztjm ]; then
  cat > /etc/config/ztjm <<'EOF'
config theme 'main'
	option mode 'ap'
	option default_page 'ap'
	option root_redirect '1'
	option theme 'dark'
EOF
  say "已写入 /etc/config/ztjm"
fi
[ -n "$ZTJM_DEFAULT" ] && uci set ztjm.main.default_page="$ZTJM_DEFAULT" 2>/dev/null && uci commit ztjm 2>/dev/null || true
[ -n "$ZTJM_NO_ROOT" ] && uci set ztjm.main.root_redirect='0' 2>/dev/null && uci commit ztjm 2>/dev/null || true

# —— 安装本地包 ——
install_local(){
  want="$*"
  case "$FMT" in
    apk)
      # 25.x：apk add 本地文件需允许未信任签名
      set -- $want
      for p in "$@"; do
        f=$(ls "$D"/${p}_*.apk 2>/dev/null | head -n1)
        [ -n "$f" ] && [ -f "$f" ] && apk add --allow-untrusted "$f" \
          && say "已安装 $(basename "$f")" || say "跳过 $p（未找到 apk 或已安装）"
      done
      ;;
    opkg)
      for p in $want; do
        f=$(ls "$D"/${p}_*.ipk 2>/dev/null | head -n1)
        if [ -n "$f" ] && [ -f "$f" ]; then
          opkg install "$f" && say "已安装 $(basename "$f")" \
            || opkg install --force-reinstall "$f" && say "已重装 $(basename "$f")"
        else
          say "跳过 $p（未找到 ipk，可尝试 opkg install $p）"
        fi
      done
      ;;
    *)
      die "未识别的包管理方式：请手工安装 apk/ipk"
      ;;
  esac
}

if [ $# -ge 1 ]; then
  install_local "$@"
else
  install_local "$PKG_BASE" "$PKG_AP" "$PKG_WDS" "$PKG_LUCI"
fi

# —— 重启 uhttpd 使落地页与 CGI 生效（不中断其它服务） ——
if /etc/init.d/uhttpd enabled >/dev/null 2>&1; then
  /etc/init.d/uhttpd reload >/dev/null 2>&1 || /etc/init.d/uhttpd restart >/dev/null 2>&1 || true
  say "uhttpd 已重载"
fi

IP=$(uci get network.lan.ipaddr 2>/dev/null || echo '<设备IP>')
say "完成。浏览器访问："
say "  http://$IP/            （自动进入 $(uci get ztjm.main.default_page 2>/dev/null || echo ap) 界面）"
say "  http://$IP/ztjm/ap      AP 界面"
say "  http://$IP/ztjm/wds     WDS 界面"
say "  http://$IP/ztjm/backend 后台界面"
exit 0
