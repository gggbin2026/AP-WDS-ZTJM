#!/bin/sh
# 在 25.12 / 6.18 设备上跑一次，让 LuCI「系统 → 软件包 → 上传软件包」
# 能装未签名的自制 .apk，且不再逐源 wget 超时刷屏。
#
# 用法：scp 到设备 /tmp/ 后 sh /tmp/fix-luci-upload.sh
# 幂等：已改过就跳过；会先备份 /usr/libexec/package-manager-call
set -eu

F=/usr/libexec/package-manager-call
[ -f "$F" ] || { echo "没找到 $F，可能不是 25.12 的 luci-app-package-manager，退出"; exit 0; }

echo "=== 改前 ==="
grep -n 'action=' "$F" || true

if grep -q 'action="add --allow-untrusted' "$F"; then
	echo "已经改过，跳过"
else
	cp "$F" "$F.bak"
	# 官方 issue #8482 确认的单行改动：action="add" → action="add --allow-untrusted"
	# 再挂 --network=no 关掉首次 add 自动刷 packages.adb 的行为
	sed -i 's/action="add"/action="add --allow-untrusted --network=no"/' "$F"
fi

echo "=== 改后 ==="
grep -n 'action=' "$F" || true

# 清一下 LuCI 缓存，页面立即生效
rm -rf /tmp/luci-modulecache/* /tmp/luci-indexcache* 2>/dev/null || true
echo "完成：现在去 LuCI 重新点「上传软件包」即可。"
echo "若报 unknown option，把 --network=no 去掉："
echo "  sed -i 's/ --network=no//' $F"
echo "回退：cp $F.bak $F"
