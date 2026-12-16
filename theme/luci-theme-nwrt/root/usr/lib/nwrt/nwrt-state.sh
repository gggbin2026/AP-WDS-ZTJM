#!/bin/sh
# nwrt-state —— 采集 WDS / AP 页面状态，输出 JSON 到 stdout
# 供 LuCI 模板 (wds.htm / ap.htm) 读取；取不到的字段输出 "-" 或空，页面显示“未获取”
# 依赖: nwrt-hw.sh（网口/射频物理数量探测）；iwinfo；uci
# 缓存: /tmp/run/nwrt-state.<mode>.json （默认 5s，避免频繁 fork）

CACHE_DIR=/tmp/run/nwrt-state
CACHE_TTL=${NWRT_STATE_TTL:-5}
HW_SH=/usr/lib/nwrt/nwrt-hw.sh
[ -f "$HW_SH" ] && . "$HW_SH" >/dev/null 2>&1

mkdir -p "$CACHE_DIR" 2>/dev/null
MODE="${1:-wds}"
NOW=$(date +%s 2>/dev/null || echo 0)
CF="$CACHE_DIR/$MODE.json"
CT="$CACHE_DIR/$MODE.ts"

# ---------- 工具 ----------
_j() { # 转义 JSON 字符串
	printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g; s/\t/ /g' | tr -d '\n\r'
}
_ucig() { uci -q get "$1" 2>/dev/null | head -1; }
_iwinfo() { iwinfo "$1" "$2" 2>/dev/null | head -1; }

# 射频名：优先 iwinfo 枚举，取不到则从 UCI wireless.wifi-device / wifi-iface 兜底
_radio_names() {
	if command -v iwinfo >/dev/null 2>&1; then
		n=$(iwinfo 2>/dev/null | awk '/^[[:alnum:]]/{print $1}' | grep -E '^(wlan|ath|ra|mtl|wl)[0-9]+$' | sort -u)
		[ -n "$n" ] && { printf '%s\n' $n; return; }
	fi
	{
		uci -q show wireless 2>/dev/null | sed -n 's/^wireless\.\([A-Za-z0-9_]*\)\.band=.*/\1/p'
		uci -q show wireless 2>/dev/null | sed -n 's/^wireless\.\([A-Za-z0-9_]*\)\.device=.*/\1/p'
	} | sort -u
}

# 信号 dBm -> 等级文字 + 颜色
sig_level() {
	local s=${1:-0} a=${2:-0}
	[ "$s" = "-" ] || [ -z "$s" ] && { echo '|—|#9aa4b2'; return; }
	case $((s)) in
		-127) echo '|无信号|#e5484d' ;;
		*) if   [ "$s" -ge -50 ]; then echo '|优|#30a46c'
		   elif [ "$s" -ge -60 ]; then echo '|良|#53a613'
		   elif [ "$s" -ge -70 ]; then echo '|中|#f5a623'
		   elif [ "$s" -ge -80 ]; then echo '|弱|#f76b15'
		   else echo '|差|#e5484d'; fi ;;
	esac
}

# ---------- 时间 ----------
_clock() { date '+%Y-%m-%d %H:%M:%S' 2>/dev/null; }
_uptime_s() { cut -d. -f1 /proc/uptime 2>/dev/null || echo 0; }
_dur() { # 秒 -> 2天7时12分
	local t=${1:-0} d h m
	t=${t%.*}
	d=$((t/86400)); h=$((t%86400/3600)); m=$((t%3600/60))
	[ "$d" -gt 0 ] && printf '%d天%d时%d分' "$d" "$h" "$m" && return
	[ "$h" -gt 0 ] && printf '%d时%d分' "$h" "$m" && return
	printf '%d分' "$m"
}

# ---------- 射频（只按物理数量） ----------
radio_json() {
	local r band ch bw ht ssi noise txp peers out='['
	for r in $(_radio_names 2>/dev/null); do
		band=$(_ucig "wireless.$r.band"); [ -n "$band" ] || band=$(_iwinfo "$r" band)
		ch=$(_iwinfo "$r" channel); ch=${ch%% *}
		ht=$(_ucig "wireless.$r.htmode")
		bw="-"; case "$ht" in HT20|NOHT) bw=20MHz ;; HT40*) bw=40MHz ;; VHT80|HE80) bw=80MHz ;; VHT160|HE160) bw=160MHz ;; esac
		ssi=$(_iwinfo "$r" signal); noise=$(_iwinfo "$r" noise)
		txp=$(_ucig "wireless.$r.txpower")
		case "$band" in *5*|a|ac|ax) band=5GHz ;; *2*|b|g) band=2.4GHz ;; esac
		peers=$(_iwinfo "$r" assoclist 2>/dev/null | grep -c 'dBm')
		out="$out{\"radio\":\"$r\",\"band\":\"$(_j "$band")\",\"channel\":\"$(_j "${ch:--}")\","
		out="$out\"bw\":\"$(_j "$bw")\",\"htmode\":\"$(_j "${ht:--}")\","
		out="$out\"signal\":\"$(_j "${ssi:--}")\",\"noise\":\"$(_j "${noise:--}")\","
		out="$out\"txpower\":\"$(_j "${txp:--}")\",\"peers\":${peers:-0}},"
	done
	out="${out%,}]"; [ "$out" = "]" ] && out='[]'; echo "$out"
}

# ---------- 关联客户端（AP 页可滚动表） ----------
clients_json() {
	local r mac rest sig rx tx rate lv col out='' line
	for r in $(_radio_names 2>/dev/null); do
		_iwinfo "$r" assoclist 2>/dev/null | while IFS= read -r line; do
			mac=${line%% *}; rest=${line#* }
			case "$mac" in *:*) ;; *) continue ;; esac
			sig=$(printf '%s' "$rest" | sed -n 's/.*signal: *\(-[0-9]*\).*/\1/p')
			rx=$(printf '%s' "$rest"  | sed -n 's/.*rx: *\([0-9.]* [KMGT]*i*B\/s\).*/\1/p')
			tx=$(printf '%s' "$rest"  | sed -n 's/.*tx: *\([0-9.]* [KMGT]*i*B\/s\).*/\1/p')
			rate=$(printf '%s' "$rest"| sed -n 's/.*rate: *\([0-9.]*\).*/\1/p')
			lv=$(sig_level "$sig" | cut -d'|' -f2); col=$(sig_level "$sig" | cut -d'|' -f3)
			[ -n "$lv" ] || lv=—; [ -n "$col" ] || col='#9aa4b2'
			printf '{"mac":"%s","radio":"%s","signal":"%s","level":"%s","color":"%s","rx":"%s","tx":"%s","rate":"%s"}\n' \
				"$(_j "$mac")" "$(_j "$r")" "$(_j "${sig:--}")" "$lv" "$col" \
				"$(_j "${rx:-0}")" "$(_j "${tx:-0}")" "$(_j "${rate:--}")"
		done
	done | sed '/^$/d' | paste -sd, - | sed 's/^/[/;s/$/]/'
}

# ---------- WDS 对端（从 iwinfo assoc / station dump 取） ----------
peer_json() {
	local r mac sig txrx txrate rxrate ht bw mcs up
	for r in $(_radio_names 2>/dev/null); do
		mac=$(_iwinfo "$r" assoclist 2>/dev/null | grep -m1 'dBm' | awk '{print $1}')
		[ -n "$mac" ] || continue
		sig=$(_iwinfo "$r" assoclist 2>/dev/null | grep -m1 "$mac" | sed -n 's/.*signal: *\(-[0-9]*\).*/\1/p')
		if command -v iw >/dev/null 2>&1; then
			txrate=$(iw "$r" station dump 2>/dev/null | grep -A20 "$mac" | sed -n 's/.*tx bitrate: *\([0-9.]* [KMGT]*bit\/s\).*/\1/p' | head -1)
			rxrate=$(iw "$r" station dump 2>/dev/null | grep -A20 "$mac" | sed -n 's/.*rx bitrate: *\([0-9.]* [KMGT]*bit\/s\).*/\1/p' | head -1)
		fi
		lv=$(sig_level "$sig" | cut -d'|' -f2); col=$(sig_level "$sig" | cut -d'|' -f3)
		up=$(_dur "$(_uptime_s)")
		printf '{"mac":"%s","radio":"%s","signal":"%s","level":"%s","color":"%s","txrate":"%s","rxrate":"%s","uptime":"%s"}' \
			"$(_j "$mac")" "$(_j "$r")" "$(_j "${sig:--}")" "${lv:-—}" "${col:-#9aa4b2}" \
			"$(_j "${txrate:--}")" "$(_j "${rxrate:--}")" "$(_j "$up")"
		return
	done
	echo 'null'
}

# ---------- 链路地理（坐标/高度来自 UCI nwrt.geo，距离方位由脚本算） ----------
geo_json() {
	local la lo pla plo ah ph
	la=$(_ucig nwrt.geo.lat); lo=$(_ucig nwrt.geo.lon)
	pla=$(_ucig nwrt.geo.peer_lat); plo=$(_ucig nwrt.geo.peer_lon)
	ah=$(_ucig nwrt.geo.alt); ph=$(_ucig nwrt.geo.peer_alt)
	[ -n "$la" ] || la="-"; [ -n "$lo" ] || lo="-"
	[ -n "$pla" ] || pla="-"; [ -n "$plo" ] || plo="-"
	[ -n "$ah" ] || ah="-"; [ -n "$ph" ] || ph="-"
	# 距离/方位：有坐标时由 nwrt-geo 计算，脚本不存在则留 "-"
	if command -v nwrt-geo >/dev/null 2>&1 && [ "$la" != "-" ] && [ "$pla" != "-" ]; then
		nwrt-geo "$la" "$lo" "$pla" "$plo" 2>/dev/null && return
	fi
	printf '{"lat":"%s","lon":"%s","peer_lat":"%s","peer_lon":"%s","alt":"%s","peer_alt":"%s","dist":"-","azimuth":"-","back_az":"-","delta_alt":"-","fresnel":"-","clearance":"-","tilt":"-"}' \
		"$(_j "$la")" "$(_j "$lo")" "$(_j "$pla")" "$(_j "$plo")" "$(_j "$ah")" "$(_j "$ph")"
}

# ---------- Ping（对端 IP，前端控制启停；这里只给目标与历史） ----------
# 默认目标: 主 -> 对端IP; 客 -> 主AP的IP（LAN 网关）
_ping_default() {
	local r; r=$(_wds_role)
	if [ "$r" = "client" ]; then
		_ucig network.lan.gateway || _ucig network.wan.gateway || echo "172.10.10.241"
	else
		_ucig nwrt.peer.ip || echo "172.10.10.242"
	fi
}
ping_json() {
	local t
	t=$(_ucig nwrt.wds.peer_ip); [ -n "$t" ] || t=$(_ucig nwrt.peer.ip)
	[ -n "$t" ] || t="172.10.10.242"
	printf '{"target":"%s","log":[]}' "$(_j "$t")"
}

# ---------- 主流程 ----------
# WDS 角色: main / client（看 wifi-iface 的 mode，取不到按 main）
_wds_role() {
	local m
	m=$(uci -q show wireless 2>/dev/null | sed -n 's/^wireless\.[A-Za-z0-9_]*\.mode=//p' | head -1)
	case "$m" in sta|client|apsta) echo "client";; *) echo "main";; esac
}

main() {
	local ports radios hwq
	ports=$(ports_json 2>/dev/null || echo '[]')
	radios=$(radio_json)
	hwq="{\"ports\":$ports,\"radios\":$radios,\"nport\":$(echo "$ports"  | grep -o '"ifname"' | wc -l),\
\"nradio\":$(echo "$radios" | grep -o '"radio"' | wc -l)}"
	case "$MODE" in
		wds) printf '{"mode":"wds","role":"%s","clock":"%s","uptime":"%s","hw":%s,"peer":%s,"geo":%s,"ping":%s}\n' \
			"$(_wds_role)" "$(_clock)" "$(_dur "$(_uptime_s)")" "$hwq" "$(peer_json)" "$(geo_json)" "$(ping_json)" ;;
		ap)  printf '{"mode":"ap","clock":"%s","uptime":"%s","hw":%s,"clients":%s}\n' \
			"$(_clock)" "$(_dur "$(_uptime_s)")" "$hwq" "$(clients_json)" ;;
		*)   printf '{"mode":"%s","hw":%s}\n' "$MODE" "$hwq" ;;
	esac
}

if [ -n "$1" ] && [ -f "$CF" ] && [ -f "$CT" ]; then
	ts=$(cat "$CT" 2>/dev/null || echo 0)
	if [ $((NOW - ts)) -lt "$CACHE_TTL" ]; then cat "$CF"; exit 0; fi
fi
main "$MODE" | tee "$CF"; echo "$NOW" > "$CT" 2>/dev/null
