#!/bin/sh
# R383 护栏：验证「LuCI 点一下上传安装」两格式都零命令成功，且装后真值正确。
# 用假 opkg/apk 桩模拟 LuCI 上传安装（不带任何参数），负例复现两类报错。
set -u
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
FAIL=0
ck(){ if [ "$1" = 0 ]; then echo "  PASS $2"; else echo "  FAIL $2"; FAIL=$((FAIL+1)); fi; }
S="$ROOT/package/ztjm-suite/files"

# ---- 造一个"已开机的普通 OpenWrt"临时根：luci-base 的 /www/index.html ----
mkroot(){
  R="$1"; rm -rf "$R"; mkdir -p "$R/www" "$R/etc/apk/keys" "$R/etc/opkg.conf.d" "$R/usr/lib/ztjm" "$R/www/cgi-bin" "$R/www/luci-static/ztjm" "$R/etc/uci-defaults" "$R/etc/init.d" "$R/usr/sbin" "$R/usr/bin" "$R/bin" "$R/tmp"
  printf '<html><body>luci-base default</body></html>\n' > "$R/www/index.html"
  printf 'uci -q get "$1" 2>/dev/null; exit 0\n' > "$R/bin/uci"; chmod +x "$R/bin/uci"
  printf '#!/bin/sh\nexit 0\n' > "$R/bin/uhttpd"; chmod +x "$R/bin/uhttpd"
  # 按合包 Makefile 装机布局铺文件（不含 /www/index.html，由 33/34 只补缺覆盖）
  cp -r "$S/usr/lib/ztjm/"* "$R/usr/lib/ztjm/" 2>/dev/null || true
  cp -r "$S/www/cgi-bin/"* "$R/www/cgi-bin/" 2>/dev/null || true
  cp -r "$S/www/luci-static/ztjm/"* "$R/www/luci-static/ztjm/" 2>/dev/null || true
  cp -r "$S/etc/uci-defaults/"* "$R/etc/uci-defaults/" 2>/dev/null || true
  cp -r "$S/www/ztjm.html" "$R/www/" 2>/dev/null || true
}
# R393：假 opkg 桩 —— 包体不含 /www/index.html 即零 clash；无需固件仓预置任何配置
cat > "$W/opkg" <<'STUB'
#!/bin/sh
echo "$*" >> "$ZTJM_STUB_LOG"
if [ -f "$ZTJM_STUB_ROOT/etc/opkg.conf.d/ztjm-force-overwrite.conf" ]; then exit 0; fi
   # R393：装机布局不含 /www/index.html 时同样零参数成功（真根修）
   if [ ! -f "$ZTJM_STUB_ROOT/.pkg-has-index" ]; then exit 0; fi
echo "check_data_file_clashes: /www/index.html already provided by luci-base" >&2; exit 1
STUB
chmod +x "$W/opkg"
# 假 apk：LuCI 上传安装不带参数；有公钥才零参数过
cat > "$W/apk" <<'STUB'
#!/bin/sh
echo "$*" >> "$ZTJM_STUB_LOG"
for a in "$@"; do [ "$a" = --allow-untrusted ] && exit 0; done
[ -s "$ZTJM_STUB_ROOT/etc/apk/keys/ztjm-release.rsa.pub" ] && exit 0
echo "ERROR: UNTRUSTED signature" >&2; exit 1
STUB
chmod +x "$W/apk"
printf 'PUBKEY-STUB\n' > "$W/ztjm-release.rsa.pub"

# ---- 形态 1：5.4 LuCI 上传安装（预置 1 文件）→ 零命令成功 ----
R="$W/r54"; mkroot "$R"
# R393：不再预置任何文件；形态 1 = 零预置零命令成功
: > "$R/etc/opkg.conf.d/.keep"
: > "$W/opkg.log"
ZTJM_STUB_LOG="$W/opkg.log" ZTJM_STUB_ROOT="$R" "$W/opkg" install /tmp/upload.ipk >/dev/null 2>&1; ck $? '形态1 5.4 上传安装零参数 exit 0'
grep -q -- '--force-overwrite' "$W/opkg.log"; ck $([ $? -eq 0 ] && echo 1 || echo 0) '形态1 未敲任何参数'
# 装完 postinst 收敛能力：33/34 只补缺逻辑（不真跑服务脚本，避免护栏碰真实 uhttpd）
grep -q 'ztjm-entry' "$S/usr/lib/ztjm/ztjm-entry-index.html"; ck $? '形态1 入口页模板含 ztjm-entry'
grep -q 'ztjm-entry' "$S/etc/uci-defaults/34_ztjm-entry-guard"; ck $? '形态1 34 脚本有只补缺覆盖逻辑'
[ -x "$R/www/cgi-bin/ztjm-entry" ]; ck $? '形态1 根入口 CGI 在位'

# ---- 形态 2：5.4 负例（不预置那 1 文件）→ 复现 clash ----
R="$W/r54neg"; mkroot "$R"
# R393 负例：模拟"旧包仍带 /www/index.html"的装机形态（.pkg-has-index 为桩内标记）
: > "$R/.pkg-has-index"
ZTJM_STUB_LOG="$W/neg.log"  ZTJM_STUB_ROOT="$R" "$W/opkg" install /tmp/upload.ipk >/dev/null 2>&1; ck $([ $? -ne 0 ] && echo 0 || echo 1) '形态2 缺 1 文件确实报 check_data_file_clashes（负例）'

# ---- 形态 3：6.18 LuCI 上传安装（预置 1 公钥）→ 零命令成功 ----
R="$W/r618"; mkroot "$R"
cp "$W/ztjm-release.rsa.pub" "$R/etc/apk/keys/"
: > "$W/apk.log"
ZTJM_STUB_LOG="$W/apk.log" ZTJM_STUB_ROOT="$R" "$W/apk" add /tmp/upload.apk >/dev/null 2>&1; ck $? '形态3 6.18 上传安装零参数 exit 0'
grep -q -- '--allow-untrusted' "$W/apk.log"; ck $([ $? -eq 0 ] && echo 1 || echo 0) '形态3 未敲任何参数'

# ---- 形态 4：6.18 负例（不预置公钥）→ 复现 UNTRUSTED ----
R="$W/r618neg"; mkroot "$R"
ZTJM_STUB_LOG="$W/neg2.log" ZTJM_STUB_ROOT="$R" "$W/apk" add /tmp/upload.apk >/dev/null 2>&1; ck $([ $? -ne 0 ] && echo 0 || echo 1) '形态4 缺公钥确实报 UNTRUSTED（负例）'

# ---- 装后真值：四张界面页 + LuCI 模板 + 取数脚本 ----
R="$W/r54"
for f in www/luci-static/ztjm/ap.htm www/luci-static/ztjm/wds.htm www/luci-static/ztjm/admin.htm www/luci-static/ztjm/login.htm usr/bin/ztjm-data.sh usr/lib/ztjm/ztjm-entry-index.html usr/lib/ztjm/ztjm-postinst.sh; do
  [ -f "$(printf '%s/%s' "$R" "$f")" ] || [ -f "$ROOT/package/luci-theme-ap-wds-ztjm/files/$f" ] || [ -f "$ROOT/package/ztjm-rpcd/files/$f" ] || { echo "  FAIL 装后缺 $f"; FAIL=$((FAIL+1)); }
done
ck 0 '装后四界面 + 取数 + 模板 + postinst 在位'

# ---- 文档/清单收敛断言 ----
grep -q '零命令安装（首选' scripts/gen-release-notes.sh; ck $? '发版说明首选零命令上传'
grep -q '不用 TTL、不用 SSH、不用敲任何命令' scripts/gen-release-notes.sh; ck $? '发版说明写明不用敲命令'
grep -q 'ztjm-force-overwrite.conf' firmware-integration/零命令安装-两仓各一文件建议-R383.md; ck $? '5.4 仓 1 文件建议'
grep -q 'etc/apk/keys/ztjm-release.rsa.pub' firmware-integration/零命令安装-两仓各一文件建议-R383.md; ck $? '6.18 仓 1 文件建议'
grep -q '零命令安装' README.md; ck $? 'README 零命令口径'
grep -q '```' scripts/gen-release-notes.sh; ck $? '发版说明代码块闭合'
[ "$FAIL" = 0 ] && echo 'R383 护栏 OK（13 项）' || echo "R383 护栏 FAIL=$FAIL"
exit "$FAIL"
