#!/bin/sh
# ZTJM 装完自验：装到路由器后跑，确认这个包装全了、装对了
# 用法：opkg install xxx.ipk (或 apk add xxx.apk) 之后执行  sh verify-pkg.sh
D=/www/luci-static/ztjm
fail=0
say(){ printf '%-32s %s\n' "$1" "$2"; }
chk(){ if eval "$2" >/dev/null 2>&1; then say "$1" "OK"; else say "$1" "缺失"; fail=1; fi; }

echo "--- ZTJM 安装包自验 ---"
[ -f /etc/ztjm-release ] && . /etc/ztjm-release
say "内核标识 ZTJM_KERNEL"    "${ZTJM_KERNEL:-?}"
say "内核版本 ZTJM_LINUX_FULL" "${ZTJM_LINUX_FULL:-?}"
say "系统系列 ZTJM_OWRT_VER"  "${ZTJM_OWRT_VER:-?}"
say "包格式   ZTJM_PKG_FMT"   "${ZTJM_PKG_FMT:-?}"
say "资源目录 ZTJM_THEME_RES" "${ZTJM_THEME_RES:-?}"
echo "--- 界面文件 ---"
chk "AP 界面"   "ls $D/ap.*"
chk "WDS 界面"  "ls $D/wds.*"
chk "登录页"    "test -f $D/login.htm"
chk "样式 css"  "ls $D/*.css"
chk "脚本 js"   "ls $D/*.js"
echo "--- 后台与取数 ---"
chk "模式判断脚本" "ls /usr/libexec/nwrt-mode.sh || ls /www/cgi-bin/nwrt-mode*"
chk "状态取数脚本" "ls /usr/libexec/nwrt-state.sh || ls /www/cgi-bin/nwrt-state*"
chk "CGI"         "ls /www/cgi-bin/ | grep -i ztjm"
echo "--- 结果 ---"
if [ "$fail" = 0 ]; then echo "全部通过，重进 LuCI 页面即可看到 AP/WDS 界面";
else echo "有缺失：把上面标‘缺失’的行截图反馈"; fi
exit $fail
