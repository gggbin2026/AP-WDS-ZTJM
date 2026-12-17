#!/bin/sh
# nwrt-mode.sh —— WDS 主/客 与 AP 模式 的读写（真正写后台）
# 用法:
#   nwrt-mode.sh get                  # 输出 JSON: 当前模式
#   nwrt-mode.sh set <main|client|ap> [radio_ifname]
#   nwrt-mode.sh setap <radio_ifname>
# 说明:
#   - 主  = AP + WDS(mesh/点对点), 即 apsta/wds 根桥
#   - 客  = STA 上行 (sta), 即 WDS 客户端
#   - AP  = 纯接入点 (ap), 不参与 WDS 桥接
# 兼容: 5.4(24.10, ipk) 与 6.x(25.12+, apk) 都用 uci, 无内核依赖

STATE_DIR=/tmp/nwrt
mkdir -p "$STATE_DIR" 2>/dev/null
LOCK="$STATE_DIR/mode.lock"

# 无线加密/网络归属的稳妥默认值
WDS_NET="${WDS_NET:-lan}"
STA_NET="${STA_NET:-wwan}"

log(){ logger -t nwrt-mode "$*" 2>/dev/null; }

# 找到要操作的 wifi-iface 段: 优先按 ifname, 否则第一个 wds/sta 相关段, 再退化到第一个 wifi-iface
pick_iface_sec(){
	local want="$1" sec ifn mode
	[ -n "$want" ] && {
		sec=$(uci show wireless 2>/dev/null | awk -F'[.=]' '/=wifi-iface$/{print $2}' | while read s; do
			ifn=$(uci -q get wireless.$s.ifname); [ "$ifn" = "$want" ] && { echo $s; break; }
		done)
		[ -n "$sec" ] && { echo "$sec"; return; }
	}
	# 找已有的 sta/wds 段
	sec=$(uci show wireless 2>/dev/null | awk -F'[.=]' '/=wifi-iface$/{print $2}' | while read s; do
		mode=$(uci -q get wireless.$s.mode)
		case "$mode" in sta|apsta|wds|mesh) echo $s; break;; esac
	done)
	[ -n "$sec" ] && { echo "$sec"; return; }
	# 退化: 第一个 wifi-iface
	uci show wireless 2>/dev/null | awk -F'[.=]' '/=wifi-iface$/{print $2; exit}'
}

cmd_get(){
	local sec mode ifn band
	sec=$(pick_iface_sec)
	mode=$(uci -q get wireless.$sec.mode)
	ifn=$(uci -q get wireless.$sec.ifname)
	band=$(uci -q get wireless.$sec.band 2>/dev/null)
	case "$mode" in
		sta)          role=client; disp="WDS 桥接 · 客户端（上行 STA）";;
		apsta|wds|mesh) role=main;   disp="WDS 桥接 · 主 AP 根桥";;
		*)            role=ap;     disp="AP 接入点（非 WDS）";;
	esac
	printf '{"role":"%s","mode":"%s","ifname":"%s","band":"%s","display":"%s"}\n' \
		"$role" "${mode:-unknown}" "${ifn:-}" "${band:-}" "$disp"
}

# 切换: 主 / 客 / AP
cmd_set(){
	local role="$1" radio="$2"
	local sec mode net
	case "$role" in
		main)   mode=apsta; net="$WDS_NET";;
		client) mode=sta;   net="$STA_NET";;
		ap)     mode=ap;    net="$WDS_NET";;
		*) echo '{"ok":false,"err":"bad role (main|client|ap)"}'; return 1;;
	esac
	sec=$(pick_iface_sec "$radio")
	[ -z "$sec" ] && { echo '{"ok":false,"err":"no wifi-iface section"}'; return 1; }

	# 单写锁, 防并发
	(
		flock -x 9 2>/dev/null || true
		uci set "wireless.$sec.mode=$mode"
		uci set "wireless.$sec.network=$net"
		# 主/客都是 WDS 桥接, 打开 wds; 纯 AP 关掉
		if [ "$role" = "ap" ]; then
			uci delete "wireless.$sec.wds" 2>/dev/null
			uci delete "wireless.$sec.peer_bssid" 2>/dev/null
		else
			uci set "wireless.$sec.wds=1"
		fi
		uci commit wireless
		log "set role=$role section=$sec mode=$mode net=$net"
	) 9>"$LOCK"

	# 重起无线使生效(后台, 避免阻塞页面)
	(ifdown=$(command -v ifdown); wifi=$(command -v wifi)
	 [ -n "$ifdown" ] && ifdown "$radio" >/dev/null 2>&1 || true
	 sleep 1
	 [ -n "$wifi" ] && wifi reload >/dev/null 2>&1 || true
	 sleep 2
	 [ -n "$wifi" ] && wifi up >/dev/null 2>&1 || true
	 log "wifi reloaded after role=$role") >/dev/null 2>&1 &

	# 清状态缓存, 让页面立刻看到新角色
	rm -f "$STATE_DIR"/state*.json 2>/dev/null
	printf '{"ok":true,"role":"%s","mode":"%s","section":"%s","applying":true}\n' "$role" "$mode" "$sec"
}

case "$1" in
	get)              cmd_get ;;
	set)              cmd_set "$2" "$3" ;;
	setap)            cmd_set ap "$2" ;;
	*)                echo '{"ok":false,"err":"usage: get|set <main|client|ap> [radio]|setap [radio]"}'; exit 1 ;;
esac
