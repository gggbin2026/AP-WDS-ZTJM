#!/bin/sh
# nwrt-hw.sh — 输出本机物理网口与射频清单（JSON），供 LuCI 模板按数量渲染
# 用法: nwrt-hw.sh [--cache]   --cache 走 30s 缓存，页面高频调用时省开销
# 不写死数量：几口几频就输出几条，模板循环渲染，绝不补占位卡

CACHE=/tmp/run/nwrt-hw.json
CACHE_TTL=30

# --- 网口：只认物理口，排除虚拟/桥接/回环 ---
# 判定物理口：/sys/class/net/<if> 下存在 device 符号链接（或并非 bridge/lo/tap/*/veth*）
_is_phys() {
	local f="$1"
	case "$f" in lo|wlan*|ath*|ra*|mtl*|wifi*|br-*|br|tap*|tun*|veth*|docker*|sit*|gre*|ifb*|nfq*|pppoe-*|ppp*|nwg*|wg*|nx*|phy*-ap|phy*-sta) return 1;; esac
	[ -e "/sys/class/net/$f/device" ] && return 0
	# 部分驱动把端口挂在父设备下，eth*/lan*/wan* 名称兜底
	case "$f" in eth*|wan|lan*|ge*|rgmii*) return 0;; esac
	return 1
}

_port_speed() {
	local f="$1" s=""
	# 优先 ethtool 实测速率，取不到再看 sysfs，再退 UCI
	if command -v ethtool >/dev/null 2>&1; then
		s=$(ethtool "$f" 2>/dev/null | awk -F: '/Speed/{gsub(/[^0-9]/,"",$2); print $2}')
	fi
	[ -n "$s" ] || s=$(cat "/sys/class/net/$f/speed" 2>/dev/null | grep -o '^[0-9]*')
	[ -n "$s" ] || s=$(uci_get_state_port_speed "$f")
	[ -n "$s" ] || s="0"
	printf '%s' "$s"
}

_port_duplex() {
	local f="$1" d=""
	command -v ethtool >/dev/null 2>&1 && d=$(ethtool "$f" 2>/dev/null | awk -F: '/Duplex/{gsub(/^[ \t]+/,"",$2); print $2}')
	case "$d" in Full|full|Half|half) echo "";; *) echo "";; esac  # R242: 双工字样不再对外显示
}

_port_role() {
	# 角色：由交换机/DSA 配置推断，取不到按名称猜
	local f="$1"
	uci -q get network."$f" >/dev/null 2>&1 && {
		case "$(uci -q get network.$f.proto 2>/dev/null)" in pppoe*|dhcp*|static*) [ "$f" != "lan" ] && echo "WAN" && return;; esac
	}
	local nw
	for nw in $(uci -q get network.lan.ports 2>/dev/null); do [ "$nw" = "$f" ] && { echo "LAN"; return; }; done
	for nw in $(uci -q get network.wan.ports 2>/dev/null; uci -q get network.wan.ifname 2>/dev/null); do
		[ "$nw" = "$f" ] && { echo "WAN"; return; }
	done
	case "$(uci -q get network.wan.device 2>/dev/null; uci -q get network.wan.ifname 2>/dev/null)" in *"$f"*) echo "WAN"; return;; esac
	case "$f" in wan|wan*|eth0.[0-9]*) echo "WAN";; *) echo "LAN";; esac
}

CDIR=/tmp/run/nwrt-cnt
# 计数走文件：$(ports_json) 在子 shell 执行，变量回不到父 shell
mkdir -p "$CDIR" 2>/dev/null

ports_json() {
	local f n=0
	: > "$CDIR/ports"
	printf '['
	for f in /sys/class/net/*; do
		f=$(basename "$f")
		_is_phys "$f" || continue
		[ "$n" -gt 0 ] && printf ','
		[ -d "/sys/class/net/$f" ] || continue
		local sp dup up rx tx
		sp=$(_port_speed "$f")
		dup=$(_port_duplex "$f")
		up=$(cat "/sys/class/net/$f/operstate" 2>/dev/null)
		rx=$(cat "/sys/class/net/$f/statistics/rx_bytes" 2>/dev/null); rx=${rx:-0}
		tx=$(cat "/sys/class/net/$f/statistics/tx_bytes" 2>/dev/null); tx=${tx:-0}
		printf '{"ifname":"%s","role":"%s","speed_mbps":%s,"duplex":"%s","up":%s,"rx":%s,"tx":%s}' \
			"$f" "$(_port_role "$f")" "$sp" "$dup" \
			$(case "$up" in up) echo true;; *) echo false;; esac) "$rx" "$tx"
		n=$((n+1))
		echo x >> "$CDIR/ports"
	done
	printf ']'
}

# --- 射频：数 uci wireless wifi-device，逐一取频段/信道/带宽 ---
_radio_names() {
	# 1) 具名节 wireless.<name>.key ；2) 匿名节 wireless.@wifi-device[N].key
	uci -q show wireless 2>/dev/null | sed -n 's/^wireless\.\([^.]*\)\.[A-Za-z0-9_]*=.*/\1/p' | awk '!a[$0]++'
}
radios_json() {
	local r n=0 band ch bw htmode
	: > "$CDIR/radios"
	printf '['
	# 不用 type= 行判定：部分 busybox uci 输出格式不同；直接列出 wifi-device 节名逐节取
	for r in $(_radio_names); do
		[ "$n" -gt 0 ] && printf ','
		band=$(uci -q get wireless.$r.band); band=${band:-5g}
		ch=$(uci -q get wireless.$r.channel); ch=${ch:-0}
		htmode=$(uci -q get wireless.$r.htmode); htmode=${htmode:-HE80}
		case "$htmode" in
			*80+80|*160) bw="160MHz";; *80) bw="80MHz";; *40) bw="40MHz";; *20) bw="20MHz";; *) bw="-";;
		esac
		case "$band" in 2g|2.4g|bgn|bg) band="2.4GHz";; 5g|anac|ac|ax) band="5GHz";; 6g) band="6GHz";; *) band="5GHz";; esac
		printf '{"radio":"%s","band":"%s","channel":%s,"bw":"%s","htmode":"%s"}' "$r" "$band" "$ch" "$bw" "$htmode"
		n=$((n+1))
		echo x >> "$CDIR/radios"
	done
	if [ "$n" -gt 0 ]; then printf '%s\n' "$n" >> "$CDIR/radios"; fi
	# 无 UCI 时用 iwinfo 兜底
	if [ "$n" -eq 0 ] && command -v iwinfo >/dev/null 2>&1; then
		local w
		for w in $(iwinfo 2>/dev/null | awk '/^[[:alnum:]]+[[:space:]]+ESSID/{print $1}'); do
			[ "$n" -gt 0 ] && printf ','
			band=$(iwinfo "$w" info 2>/dev/null | awk '/Frequency/{print $2}' | grep -q '^\(2\.\|24[0-9][0-9]\)' && echo "2.4GHz" || echo "5GHz")
			printf '{"radio":"%s","band":"%s","channel":0,"bw":"-","htmode":"-"}' "$w" "$band"
			n=$((n+1))
		done
		[ "$n" -gt 0 ] && printf '%s\n' "$n" >> "$CDIR/radios"
	fi
	printf ']'
}

_cnt() { # 计数兜底：文件缺失时按 JSON 数一遍，绝不输出空值
	local f="$CDIR/$1" n
	if [ -r "$f" ]; then wc -l < "$f" 2>/dev/null | tr -d " "; return; fi
	case "$1" in
		ports) n=$(printf "%s" "$P" | grep -o "\"ifname\"") ;;
		radios) n=$(printf "%s" "$R" | grep -o "\"radio\"") ;;
		esac
	printf "%s" "${n:-0}" | wc -l
}

main() {
	if [ "$1" = "--cache" ] && [ -s "$CACHE" ]; then
		local m t now
		m=$(stat -c %Y "$CACHE" 2>/dev/null || echo 0); now=$(date +%s)
		[ $((now-m)) -lt "$CACHE_TTL" ] && { cat "$CACHE"; return 0; }
	fi
	mkdir -p /tmp/run 2>/dev/null
	local P R
	P=$(ports_json); R=$(radios_json)
	printf '{"ports":%s,"radios":%s,"nports":%s,"nradios":%s,"ts":%s}\n' \
		"$P" "$R" "$(_cnt ports)" "$(_cnt radios)" "$(date +%s)" | tee "$CACHE"
}

main "$@"
