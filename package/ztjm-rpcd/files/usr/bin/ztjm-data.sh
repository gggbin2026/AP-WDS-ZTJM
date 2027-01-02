#!/bin/sh
# ============================================================
#  ztjm-data.sh —— ZTJM 主题取数后端（R254）
#  输出 JSON 到 stdout，供 /www/cgi-bin/ztjm-data 调用
# ------------------------------------------------------------
#  【铁律】
#   1) 只输出从系统真实读到的值。取不到 → 输出 null。
#      **禁止 echo 示例值 / 默认值 / 猜测值**。
#      页面侧收到 null 会显示 "--"。
#   2) 无线速率只取 station dump / iwinfo 的协商速率，
#      不假设 1000 / 1200 / 2400。双极化多流协商到多少就报多少。
#   3) 距离只在两端坐标都有值时按 haversine 算；
#      缺一端输出 null。禁止用 RSSI 反推距离。
#   4) 机型读 board_name/model，VS010 换 VS020 界面自动跟着变，
#      本文件不得出现任何机型常量。
#   5) 本脚本只读，不改写系统状态。
#   6) R306：poll_interval 随同一次响应下发；uplink_dev/uplink_ip 取默认路由真值。
#   7) R307：两端坐标只认配置/GPS 真值，距离由前端 haversine 算；禁用 RSSI 反推。
#   8) R320：self.ip/self.mac 三级能力回退，老 busybox ip 无 -j / 无 ip-full 也取真值；
#      任何一级都读不到仍按铁律 1 输出 null，不因为"系统老"降级成示例值。
#   9) R322：系统状态（CPU / 内存 / 剩余内存 / 存储 / 温度）只报 /proc 与 df 的真值；
#      CPU 需相邻两次 /proc/stat 采样才能算，首次无前值一律输出 null → 页面 "--"，
#      绝不把 loadavg、uptime 平均值或任何估算当 CPU 使用率。
# ============================================================

PATH=/usr/sbin:/usr/bin:/sbin:/bin
export PATH

# ---------- CGI 头（R291：显式 JSON 头 + 禁缓存） ----------
printf 'Content-Type: application/json; charset=utf-8\r\nCache-Control: no-store\r\n\r\n'

# ---------- 轻量结果缓存（R291 稳定性：防多标签/慢后端反复 fork） ----------
# 主题前端 5s 拉一次；后端一次采集要 fork 几十个 uci/iw/iwinfo/awk。
# 3 秒内的重复请求直接复用 /tmp(tmpfs) 上几 KB 的 JSON，不额外起进程链。
CACHE=/tmp/ztjm-data.cache
CACHE_TS=/tmp/ztjm-data.ts
LOCK=/tmp/ztjm-data.lock
CACHE_TTL=3
NOW="$(date +%s 2>/dev/null)"; case "$NOW" in ''|*[!0-9]*) NOW=0 ;; esac
if [ "$NOW" -gt 0 ] && [ -f "$CACHE" ] && [ -f "$CACHE_TS" ]; then
  TS="$(cat "$CACHE_TS" 2>/dev/null)"; case "$TS" in ''|*[!0-9]*) TS=0 ;; esac
  if [ $((NOW - TS)) -lt "$CACHE_TTL" ]; then cat "$CACHE" 2>/dev/null; exit 0; fi
fi
# 并发锁：已有 CGI 在采集时回上一份缓存（略旧但有真值），不排队、不堆叠
if ! mkdir "$LOCK" 2>/dev/null; then
  LOCKTS="$(cat "$LOCK/ts" 2>/dev/null)"; case "$LOCKTS" in ''|*[!0-9]*) LOCKTS=0 ;; esac
  if [ "$NOW" -gt 0 ] && [ $((NOW - LOCKTS)) -lt 15 ]; then
    [ -f "$CACHE" ] && cat "$CACHE" 2>/dev/null
    exit 0
  fi
  rm -rf "$LOCK" 2>/dev/null
  mkdir "$LOCK" 2>/dev/null
fi
[ -d "$LOCK" ] && echo "$NOW" > "$LOCK/ts" 2>/dev/null

# ---------- 关联用户列表（R297：连接用户表，全部来自 station dump + 租约） ----------
# 只用 iw station dump 的真实值；站名/IP 从 DHCP 租约按 MAC 反查，查不到给 null。
# 连接频率取本 radio 真实工作频点（所有关联站同 radio），band 由频点换算，不猜机型。
# 连接时长只认内核 "connected time: N seconds"，取不到 null（不用 inactive time 反推）。
# R298：已用流量只取 station dump 的累计 "rx bytes" / "tx bytes"（AP 视角收到/发出），
# 页面按用户视角显示为「上传」=rx_bytes、「下载」=tx_bytes；取不到 null→--，不估算。
# R301：一次 CGI 只跑一次 iw station dump，缓存到 tmpfs 文件供所有取数函数复用。
# 旧版 pick_sta/wlan_assoc/wlan_rate/wlan_rssi/V_rxrate/station_links 各起一次进程链，
# 既多 fork 又可能读到不同时刻的采样；统一缓存后同一次响应内口径完全一致。
STA_DUMP=""
dump_stations() {
	[ -n "$STA_DUMP" ] && [ -f "$STA_DUMP" ] && { cat "$STA_DUMP" 2>/dev/null; return; }
	STA_DUMP="/tmp/ztjm-data.sta.$$"
	: > "$STA_DUMP" 2>/dev/null
	if command -v iw >/dev/null 2>&1; then
		iw dev "$R5_DEV" station dump 2>/dev/null > "$STA_DUMP"
	fi
	cat "$STA_DUMP" 2>/dev/null
}
# R440：AP 双频时 2.4G VAP 的关联站点此前完全不采集 → 用户表只显示 5G 上的一两个。
#   新增 2.4G dump 缓存（与 w24_assoc 共用同一份，不增加 fork），并合成带频点标记的
#   采集文件供 station_links / station_leases 共用；标记行是采集元数据，不是用户数据，
#   绝不编造站点，也不把 5G 计数（wlan_assoc / station_stats）混进 2.4G。
STA_DUMP24=""
ALL_STA=""
dump_stations24() {
	[ -n "$STA_DUMP24" ] && [ -f "$STA_DUMP24" ] && { cat "$STA_DUMP24" 2>/dev/null; return; }
	STA_DUMP24="/tmp/ztjm-data.sta24.$$"
	: > "$STA_DUMP24" 2>/dev/null
	if command -v iw >/dev/null 2>&1 && [ -n "$R24_DEV" ] && [ "$R24_DEV" != "$R5_DEV" ]; then
		iw dev "$R24_DEV" station dump 2>/dev/null > "$STA_DUMP24"
	fi
	cat "$STA_DUMP24" 2>/dev/null
}
all_sta_file() {
	[ -n "$ALL_STA" ] && [ -f "$ALL_STA" ] && { printf '%s' "$ALL_STA"; return; }
	ALL_STA="$TMP.sta"
	dump_stations >/dev/null
	{ printf 'ZTJM_FREQ %s\n' "$V_freq"; cat "$STA_DUMP" 2>/dev/null; } > "$ALL_STA" 2>/dev/null
	if [ -n "$R24_DEV" ] && [ "$R24_DEV" != "$R5_DEV" ]; then
		dump_stations24 >/dev/null
		[ -s "$STA_DUMP24" ] || { printf '%s' "$ALL_STA"; return; }
		{ printf 'ZTJM_FREQ %s\n' "$V24_freq"; cat "$STA_DUMP24" 2>/dev/null; } >> "$ALL_STA" 2>/dev/null
	fi
	printf '%s' "$ALL_STA"
}
station_links() {
	local sta leases=/tmp/dhcp.leases
	dump_stations >/dev/null
	sta="$(all_sta_file)"
	[ -s "$sta" ] || { printf '[]'; return; }
	[ -f "$leases" ] || leases=/dev/null
	awk -v freq="$V_freq" -v FREQ="$V_freq" -v LEASEF="$leases" '
		function esc(x){ gsub(/\\/,"\\\\",x); gsub(/"/,"\\\"",x); gsub(/\t/," ",x); return x }
		function emit(  s) {
			if (mac=="") return
			band=""; if (FREQ ~ /^[0-9.]+$/) {
				if (FREQ+0 < 3000) band="2.4 GHz";
				else if (FREQ+0 < 6000) band="5 GHz"; else band="6 GHz"
			}
			s=s "{";
			s=s "\"mac\":\"" esc(mac) "\",";
			s=s "\"host\":" (host[mac]!="" ? "\"" esc(host[mac]) "\"" : "null") ",";
			s=s "\"ip\":" (ip[mac]!="" ? "\"" esc(ip[mac]) "\"" : "null") ",";
			s=s "\"freq_mhz\":" (FREQ ~ /^[0-9.]+$/ ? FREQ : "null") ",";
			s=s "\"band\":" (band!="" ? "\"" band "\"" : "null") ",";
			s=s "\"link_type\":\"wireless\",";
			s=s "\"rate_mbps\":" (txr!="" && txr ~ /^[0-9.]+$/ ? txr : "null") ",";
			s=s "\"rx_rate_mbps\":" (rxr!="" && rxr ~ /^[0-9.]+$/ ? rxr : "null") ",";
			s=s "\"rssi\":" (sig!="" && sig ~ /^-?[0-9.]+$/ ? sig : "null") ",";
			s=s "\"connected_s\":" (csec!="" && csec ~ /^[0-9]+$/ ? csec : "null") ",";
			s=s "\"rx_bytes\":" (rxb!="" && rxb ~ /^[0-9]+$/ ? rxb : "null") ",";
			s=s "\"tx_bytes\":" (txb!="" && txb ~ /^[0-9]+$/ ? txb : "null");
			s=s "}";
			if (out!="") out=out ","; out=out s
			mac=""; sig=""; txr=""; rxr=""; csec=""; rxb=""; txb=""
		}
		# R301 修真 bug：租约文件为空/不存在时 FNR==NR 在第二个文件上仍成立，
		# 会把整个 station dump 当租约行吞掉，连接用户恒为空数组。
		FILENAME==LEASEF { if (NF>=4) { ip[$2]=$3; host[$2]=$4 }; next }
		/^ZTJM_FREQ / { emit(); FREQ=$2; next }
		/^Station / { emit(); mac=$2 }
		/signal:/ { if (match($0,/signal:[[:space:]]*-?[0-9]+/)) { v=substr($0,RSTART,RLENGTH); sub(/.*:[[:space:]]*/,"",v); sig=v } }
		/tx bitrate:/ { if (match($0,/bitrate:[[:space:]]*[0-9.]+/)) { v=substr($0,RSTART,RLENGTH); sub(/.*:[[:space:]]*/,"",v); txr=v } }
		/rx bitrate:/ { if (match($0,/bitrate:[[:space:]]*[0-9.]+/)) { v=substr($0,RSTART,RLENGTH); sub(/.*:[[:space:]]*/,"",v); rxr=v } }
		/connected time:/ { if (match($0,/connected time:[[:space:]]*[0-9]+/)) { v=substr($0,RSTART,RLENGTH); sub(/.*:[[:space:]]*/,"",v); csec=v } }
		/rx bytes:/ { if (match($0,/rx bytes:[[:space:]]*[0-9]+/)) { v=substr($0,RSTART,RLENGTH); sub(/.*:[[:space:]]*/,"",v); rxb=v } }
		/tx bytes:/ { if (match($0,/tx bytes:[[:space:]]*[0-9]+/)) { v=substr($0,RSTART,RLENGTH); sub(/.*:[[:space:]]*/,"",v); txb=v } }
		END { emit(); printf "[%s]", out }
	' "$leases" "$sta" 2>/dev/null
	# 缓存文件由 trap 统一清理，不在本函数删（后面还要取 CCQ/容量真值）
}

# ---------- R305：桥 FDB 真值（区分有线/无线客户端，不靠猜） ----------
# brctl showmacs 给出 MAC→port no；/sys/class/net/br-X/brif/<port>/port_no 给出 port no→端口名。
# 端口名以 wlan/wifi/ath 开头视为无线，其余（eth/lan...）视为有线；取不到输出空，绝不编造。
fdb_ports() {
	local br d pn
	for br in $(ls /sys/class/net/ 2>/dev/null | grep '^br-' | head -4); do
		[ -d "/sys/class/net/$br/brif" ] || continue
		{
			for d in /sys/class/net/$br/brif/*; do
				[ -f "$d/port_no" ] || continue
				pn="$(cat "$d/port_no" 2>/dev/null)"
				case "$pn" in ''|*[!0-9]*) continue ;; esac
				printf 'P %s %s\n' "$pn" "${d##*/}"
			done
			brctl showmacs "$br" 2>/dev/null | awk 'NR>1 && $3=="no" { print "M", $1, $2 }'
		} | awk '$1=="P" { port[$2]=$3; next }
		         $1=="M" && port[$2]!="" { print $3, port[$2] }'
	done
}

# ---------- R302：DHCP 租约真值（连接用户卡的离线徽标/站名反查口径） ----------
# 只读 /tmp/dhcp.leases；每行：expire MAC IP host [id]，expire=0 表示无过期。
# 取不到文件输出 []，前端离线徽标显示 --，绝不编造在线/离线数。
station_leases() {
	local leases=/tmp/dhcp.leases fdb="$FDB_DUMP" sta="$(all_sta_file)"
	# R442：无租约文件不能提前返回 []，否则 FDB 学到的有线侧 MAC 仍会漏；
	# 置 /dev/null 让 awk 继续读 FDB/STA 并在 END 补真值行。
	[ -f "$leases" ] || leases=/dev/null
	[ -s "$fdb" ] || fdb=/dev/null
	[ -s "$sta" ] || sta=/dev/null
	awk -v FDBF="$fdb" -v STAF="$sta" '
		FILENAME==FDBF { m=tolower($1); port[m]=$2; seenf[m]=1;
			if ($2 !~ /^(wlan|wifi|ath)/) { fdbn++; fdbmac[fdbn]=m }
			next }
		FILENAME==STAF { if ($1=="Station") sta[tolower($2)]=1; next }
		NF>=4 {
			e=$1; mac=$2; ip=$3; host=$4
			gsub(/"/,"",host); gsub(/\\/,"",host); gsub(/\t/," ",host)
			if (e !~ /^[0-9]+$/) e="null"
			m=tolower(mac); p=port[m]; lt="offline"; seen[m]=1
			if (m in sta) lt="wireless"
			else if (p!="") { if (p ~ /^(wlan|wifi|ath)/) lt="wireless"; else lt="wired" }
			if (o!="") o=o ","
			o=o "{\"mac\":\"" mac "\",\"ip\":\"" ip "\",\"host\":\"" host "\",\"expire\":" e ",\"link_type\":\"" lt "\"}"
		}
		END {
			# R442：桥 FDB 真实学习到的有线侧 MAC，若本机没有对应 DHCP 租约
			#（AP 模式本机不发 DHCP，上游发租约时 /tmp/dhcp.leases 可能为空/缺失），
			# 仍按 brctl showmacs 真值列出该行；host/ip 无源 → null → 页面 --，绝不编造。
			# 用稳定索引数组输出，保证同一次响应行序确定（不触发 sigCache 每轮重绘）。
			for (i=1; i<=fdbn; i++) { m=fdbmac[i];
				if (!(m in seen) && !(m in sta)) {
					if (o!="") o=o ","
					o=o "{\"mac\":\"" m "\",\"ip\":null,\"host\":null,\"expire\":null,\"link_type\":\"wired\"}"
				} }
			printf "[%s]", o
		}
	' "$fdb" "$sta" "$leases" 2>/dev/null
}

# ---------- JSON 基础 ----------
jstr() { # 转义字符串
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g; s/\t/ /g' | tr -d '\n\r'
}
kv_s() { # key, value -> "key":"value"  (空值 -> null)
  if [ -z "$2" ]; then printf '"%s":null' "$1"; else printf '"%s":"%s"' "$1" "$(jstr "$2")"; fi
}
kv_n() { # key, num -> "key":num (非数字 -> null)
  case "$2" in
    ''|*[!0-9.\-]*) printf '"%s":null' "$1" ;;
    *) printf '"%s":%s' "$1" "$2" ;;
  esac
}
kv_b() { printf '"%s":%s' "$1" "${2:-false}"; }
num_or_null() { case "$1" in ''|*[!0-9.\-]*) printf 'null' ;; *) printf '%s' "$1" ;; esac; }

# ---------- R429：UCI radio 名 → 真实无线 netdev 名（两内核交叉共性） ----------
# 5.4 QSDK 的 wifi-device 段名是 wifi0/wifi1，真实 VAP 是 ath*/wlan*；
# 6.18 25.12 段名是 radio2/radio3，真实 VAP 是 phy0-ap0/phy1-ap0。
# 旧 CGI 把 UCI 段名直接喂给 iwinfo/iw → 恒无输出 → 信道/频点/发射功率/
# 噪声/SNR 全 --（而 ht_mhz 从 UCI htmode 直接算，所以 40/160 MHz 正常）。
# 本函数只用 sysfs 与 iwinfo Channel 真值解析映射；取不到退回原名（页面仍 --），
# 绝不按机型常量补名字、不编造数值。映射落 tmpfs 缓存，radio 名/接口变化才重探。
RADIOMAP=/tmp/ztjm-data.radiomap
# 两份 CGI 取数口径不同：共享 CGI 定义了 uciget()（UCI_DUMP 快照），rpcd 版用裸
# uci -q get。本段必须两份逐字一致，故自带能力探测，绝不依赖外部未定义函数。
rm_uciget() {
  if command -v uciget >/dev/null 2>&1; then uciget "$1"; else uci -q get "$1" 2>/dev/null; fi
}
radio_band() {
  local b hw ch
  b="$(rm_uciget "wireless.$1.band")"
  case "$b" in 5g|5G|a|11a|ax*) echo 5g; return ;; 2g|2G|g|11g|b|11b) echo 2g; return ;; esac
  hw="$(rm_uciget "wireless.$1.hwmode")"
  case "$hw" in 11a|11axa|11ac|a) echo 5g; return ;; 11g|11axg|11ng|b|g|11b) echo 2g; return ;; esac
  ch="$(rm_uciget "wireless.$1.channel")"
  case "$ch" in 3[6-9]|[4-9][0-9]|1[0-6][0-9]) echo 5g; return ;; [1-9]|1[0-4]) echo 2g; return ;; esac
}
iwinfo_band() { # $1=netdev：只认 iwinfo Channel 真值，不猜
  [ -n "$1" ] || return
  command -v iwinfo >/dev/null 2>&1 || return
  iwinfo "$1" info 2>/dev/null | awk -F: '/Channel/{
      s=$2; gsub(/^[ \t]+|[ \t]+$/,"",s); n=s+0;
      if (s ~ /\(5\.|5[0-9][0-9][0-9]|5GHz/ || n>=36) print "5g";
      else if (n>0 || s ~ /\(2\./) print "2g";
      exit }'
}
radio_dev() {
  local r="$1" b d c cb hit="" tmp
  [ -n "$r" ] || return
  [ -d "/sys/class/net/$r/phy80211" ] && { printf '%s' "$r"; return; }
  b="$(radio_band "$r")"
  # R430 铁律：频段判不出时绝不猜 netdev（旧逻辑空 band 会命中第一个无线口，
  # 可能把 2.4G 的真值读到 5G 卡上，属"读到错误数据"）。宁可退回原名 → -- 。
  [ -n "$b" ] || { printf '%s' "$r"; return; }
  # 缓存命中：radio 名 + netdev 仍存在 + 缓存频段与当前真值一致才复用；
  # VAP 重建换绑到另一频段时自动失效重探，不给旧映射。
  if [ -f "$RADIOMAP" ]; then
    c="$(awk -v r="$r" '$1==r {print $2; exit}' "$RADIOMAP" 2>/dev/null)"
    cb="$(awk -v r="$r" '$1==r {print $3; exit}' "$RADIOMAP" 2>/dev/null)"
    if [ -n "$c" ] && [ -d "/sys/class/net/$c/phy80211" ] \
       && [ "$cb" = "$b" ] && [ "$(iwinfo_band "$c")" = "$b" ]; then
      printf '%s' "$c"; return
    fi
  fi
  for d in /sys/class/net/*/phy80211; do
    [ -e "$d" ] || continue
    c="${d%/phy80211}"; c="${c##*/}"
    case "$c" in br-*|gre*|gretap*|erspan*) continue ;; esac
    [ "$(iwinfo_band "$c")" = "$b" ] || continue
    hit="$c"; break
  done
  [ -z "$hit" ] && { printf '%s' "$r"; return; }
  tmp="$RADIOMAP.$$"
  [ -f "$RADIOMAP" ] && awk -v r="$r" '$1!=r' "$RADIOMAP" > "$tmp" 2>/dev/null || : > "$tmp"
  printf '%s %s %s\n' "$r" "$hit" "$b" >> "$tmp"
  mv -f "$tmp" "$RADIOMAP" 2>/dev/null
  printf '%s' "$hit"
}

# ---------- 无线 ----------
# R373：不再假定 @wifi-iface[0] 是 5G（实机第一段常是 2.4G radio0）。
#   按 uci 真值找 5G 段，判据按可靠度排序：band > hwmode > iwinfo 频段 > htmode+信道。
#   全取不到才退"非 radio0 的最后一个 iface"，仍不用机型常量；radio 名一律取该段 .device。
w5_iface() {
  local s d b hw ht ch last
  for s in $(uci -q show wireless 2>/dev/null | sed -n 's/^wireless\.@wifi-iface\[\([0-9]*\)\].*/\1/p' | sort -un); do
    d="$(uci -q get wireless.@wifi-iface[$s].device 2>/dev/null)" || continue
    [ -n "$d" ] || continue
    last="wireless.@wifi-iface[$s]"
    b="$(uci -q get wireless.$d.band 2>/dev/null)"
    case "$b" in 5g|5G|a|11a|ax*) printf '%s' "$last"; return ;; esac
    hw="$(uci -q get wireless.$d.hwmode 2>/dev/null)"
    case "$hw" in 11a|11axa|11ac|a) printf '%s' "$last"; return ;; esac
    # iwinfo 真值：5G 的 Channel 行带 5GHz / 频点 > 5000
    case "$(iwinfo "$(radio_dev "$d")" info 2>/dev/null | grep -i 'Channel' | head -1)" in
      *5GHz*|*5[0-9][0-9][0-9]*) printf '%s' "$last"; return ;;
    esac
    ht="$(uci -q get wireless.$d.htmode 2>/dev/null)"
    ch="$(uci -q get wireless.$d.channel 2>/dev/null)"
    case "$ht" in
      HE*|VHT*) case "$ch" in 3[6-9]|[4-9][0-9]|1[0-6][0-9]) printf '%s' "$last"; return ;; esac ;;
    esac
  done
  # 兜底：多 radio 时取非零号 iface（2.4G 常在 radio0），单 radio 则退首段。
  # 此处不调 radio_count()（定义在本函数之后），只数 wifi-device 段，零前置依赖。
  _n="$(uci -q show wireless 2>/dev/null | grep -c '=wifi-device' 2>/dev/null)"
  case "$_n" in ''|0|1) printf 'wireless.@wifi-iface[0]' ;;
                   *)   printf '%s' "${last:-wireless.@wifi-iface[0]}" ;;
  esac
}
W5_IF="$(w5_iface)"
WL_IF="$(uci -q get "$W5_IF.device" 2>/dev/null)"
[ -z "$WL_IF" ] && WL_IF=""   # R430：取不到不猜 radio0，宁可 -- 不读错设备
STA_MAC=""      # 对端(客户端模式时的上级 / 主模式时的已关联)

wlan_mode() {
  local m w
  m="$(uci -q get "$W5_IF".mode 2>/dev/null)"
  [ -z "$m" ] && return
  # WDS 判定：option wds '1' 时，ap→wds-ap(WDS主)，sta→wds-sta(WDS客户端)
  # 只输出一次；旧版先 printf "$m" 再 printf 'wds-*' 会拼成 "apwds-ap"，
  # 前端 MODE_MAP 正则匹配不到，主客标识会退化成 "--"（R287 修复）
  w="$(uci -q get "$W5_IF".wds 2>/dev/null)"
  if [ "$w" = "1" ] || [ "$w" = "true" ]; then
    case "$m" in
      ap) printf 'wds-ap'; return ;;
      sta) printf 'wds-sta'; return ;;
    esac
  fi
  printf '%s' "$m"
}

# 协商速率(Mbps)：优先 station dump(tx bitrate)，其次 iwinfo bitrate
wlan_rate() {
  local r
  # R301：优先从本次缓存的 station dump 第一个站点取 tx bitrate（真值），不再另起 station get
  r="$(dump_stations | awk '/tx bitrate:/{v=$3; gsub(/[^0-9.]/,"",v); print v; exit}')"
  [ -n "$r" ] && { printf '%s' "$r"; return; }
  if command -v iwinfo >/dev/null 2>&1; then
    r="$(iwinfo "$R5_DEV" info 2>/dev/null | awk -F: '/Bitrate/{gsub(/^[ \t]+|[ \t]+$/,"",$2); print $2; exit}')"
    [ -n "$r" ] && { printf '%s' "$r" | awk '{print $1}'; return; }
  fi
  printf ''
}
wlan_chan() {
  iwinfo "$R5_DEV" info 2>/dev/null | awk -F: '/Channel/{gsub(/^[ \t]+|[ \t]+$/,"",$2); print $2; exit}' | awk '{print $1}'
}
wlan_freq() {
  # R297 修真 bug：OpenWrt iwinfo info 输出是 "Channel: 36 (5.180 GHz)"，
  # 没有 "MHz" 行，旧写法永远取不到频点（页面频段/连接频率恒 --）。
  iwinfo "$R5_DEV" info 2>/dev/null | awk '
    /MHz/ { for(i=1;i<=NF;i++) if($i=="MHz" && $(i-1) ~ /^[0-9.]+$/) { print $(i-1); exit } }
    /Channel:/ { if (match($0,/\([0-9.]+ GHz\)/)) {
      v=substr($0,RSTART+1,RLENGTH-2); gsub(/[^0-9.]/,"",v);
      printf "%d\n", v*1000; exit } }'
}
wlan_ssid() {
  uci -q get "$W5_IF".ssid 2>/dev/null
}
wlan_rssi() {
  dump_stations | awk '/signal:[[:space:]]*-?[0-9]/{v=$2; gsub(/[^0-9.\-]/,"",v); print v; exit}'
  return
}
wlan_noise() {
  iwinfo "$R5_DEV" info 2>/dev/null | awk '/Noise/{print $2; exit}'
}
wlan_assoc() { # 已关联终端数（复用同一份 dump）
  dump_stations | grep -c '^Station'
}
wlan_txpower() {
  iwinfo "$R5_DEV" txpower 2>/dev/null | awk '/Current/{print $2; exit}'
}
# 首个已关联/上行对端 MAC
pick_sta() {
  dump_stations | awk '/^Station/{print $2; exit}'
}

# ---------- R301：CCQ / 链路容量等取设备真实计数 ----------
# 旧口径把 CCQ 与 airMAX 容量当 UBNT 专有值直接写 null→"--"，R301 改为取设备真实值。
# OpenWrt/mac80211 没有 UBNT 专有 CCQ，但 station dump 里有**真实内核计数**：
#   tx packets / tx retries / tx failed / expected throughput / signal avg / tx|rx bitrate
# 这里全部按真值换算，公式明示、不编造：
#   ccq        = (tx_packets - tx_failed) / (tx_packets + tx_retries) * 100  发射成功率%
#   capacity   = expected_throughput / tx_bitrate * 100                      可用容量占协商速率%
# 取不到任一必需计数 → null→"--"，绝不用 SNR 假装 CCQ。
station_stats() {
  dump_stations | awk '
    function emit(  s) {
      if (mac=="") return
      s="{"
      s=s "\"ccq\":" (pk!="" && pk+0>0 ? sprintf("%.0f",(pk-fd)*100/(pk+rt)) : "null") ","
      s=s "\"capacity_pct\":" (et!="" && tb!="" && tb+0>0 ? sprintf("%.0f",et*100/tb) : "null") ","
      s=s "\"tx_rate_mbps\":" (tb!="" && tb ~ /^[0-9.]+$/ ? tb : "null") ","
      s=s "\"rx_rate_mbps\":" (rb!="" && rb ~ /^[0-9.]+$/ ? rb : "null") ","
      s=s "\"expected_throughput_mbps\":" (et!="" && et ~ /^[0-9.]+$/ ? et : "null") ","
      s=s "\"signal_avg\":" (sa!="" && sa ~ /^-?[0-9.]+$/ ? sa : "null") ","
      s=s "\"tx_packets\":" (pk!="" && pk ~ /^[0-9]+$/ ? pk : "null") ","
      s=s "\"tx_retries\":" (rt!="" && rt ~ /^[0-9]+$/ ? rt : "null") ","
      s=s "\"tx_failed\":" (fd!="" && fd ~ /^[0-9]+$/ ? fd : "null")
      s=s "}"
      print s; mac=""; exit
    }
    /^Station / { emit(); mac=$2 }
    /signal avg:/ { v=$3; gsub(/[^0-9.\-]/,"",v); sa=v }
    /tx bitrate:/ { v=$3; gsub(/[^0-9.]/,"",v); tb=v }
    /rx bitrate:/ { v=$3; gsub(/[^0-9.]/,"",v); rb=v }
    /expected throughput:/ { v=$0; sub(/.*expected throughput:[[:space:]]*/,"",v);
                             sub(/[[:space:]].*$/,"",v); gsub(/[^0-9.]/,"",v); et=v }
    /tx packets:/ { v=$3; gsub(/[^0-9]/,"",v); pk=v }
    /tx retries:/ { v=$3; gsub(/[^0-9]/,"",v); rt=v }
    /tx failed:/ { v=$3; gsub(/[^0-9]/,"",v); fd=v }
    END { emit() }
  ' 2>/dev/null
}

# ---------- R303：2.4G 无线真值（AP 页「本机信息」整体换成 2.4G 射频信息） ----------
# R373：WL_IF 由 w5_iface() 按 5G 真值段给出；2.4G 取非 5G 段（优先 device=radio0）。
# 全部只读 uci / iwinfo 真值，取不到输出 null→页面 --，不复制 5G 值、不猜频段。
# R373：2.4G 段按真值取"非 5G 段"，不再写死 radio0（实机 radio0 也可能是 5G）。
#   优先 device=radio0 且不等于 $W5_IF；否则取第一个不等于 $W5_IF 的 iface。
w24_iface() {
	local s i d
	for s in $(uci -q show wireless 2>/dev/null | sed -n 's/^wireless\.@wifi-iface\[\([0-9]*\)\].*/\1/p' | sort -un); do
		i="wireless.@wifi-iface[$s]"
		[ "$i" = "$W5_IF" ] && continue
		d="$(uci -q get "$i.device" 2>/dev/null)" || continue
		[ -n "$d" ] || continue
		case "$d" in radio0) printf '%s' "$i"; return ;; esac
		[ -n "${W24_FALLBACK:-}" ] || W24_FALLBACK="$i"
	done
	printf '%s' "${W24_FALLBACK:-}"
}
W24_IF="$(w24_iface)"
W24_DEV="$(uci -q get "$W24_IF.device" 2>/dev/null)"
[ -z "$W24_DEV" ] && W24_DEV=""   # R430：取不到不猜 radio0，宁可 -- 不读错设备
# R429：一次采集只解析一次 radio→netdev 映射，后续全部复用（零重复 fork）
R5_DEV="$(radio_dev "$WL_IF")"
R24_DEV="$(radio_dev "$W24_DEV")"
w24_ssid() {
	local i; i="$(w24_iface)"; [ -z "$i" ] && return
	uci -q get "$i.ssid" 2>/dev/null
}
w24_info() { # $1=关键字(Channel 括号GHz / Noise)，走 iwinfo $W24_DEV info
	iwinfo "$R24_DEV" info 2>/dev/null | awk -v k="$1" '
		$0 ~ k { print; exit }'
}
w24_chan() {
	# 与 wlan_freq 同口径：直接匹配 "Channel: N"，兼容 Mode 与 Channel 同行
	w24_info 'Channel:' | awk '
		/Channel:/ { if (match($0,/Channel:[[:space:]]*[0-9]+/)) {
			v=substr($0,RSTART,RLENGTH); sub(/.*:[[:space:]]*/,"",v); print v; exit } }'
}
w24_freq() {
	w24_info 'Channel:' | awk '
		/Channel:/ { if (match($0,/\([0-9.]+ GHz\)/)) {
			v=substr($0,RSTART+1,RLENGTH-2); gsub(/[^0-9.]/,"",v);
			printf "%d\n", v*1000; exit } }'
}
w24_noise() { w24_info 'Noise' | awk '/Noise/{print $2; exit}'; }
w24_txpower() { iwinfo "$R24_DEV" txpower 2>/dev/null | awk '/Current/{print $2; exit}'; }
w24_assoc() { # R440：复用同一份 2.4G dump 缓存，与用户表同源、不再另起一次 iw
	dump_stations24 | grep -c '^Station'
}
# R303 布局细节：射频数量 / 频宽 / 2.4G SNR 全部读本机配置或内核真值
radio_count() { # R430：按 wifi-device 段类型数真实射频段，与段名无关
	uci -q show wireless 2>/dev/null | awk '
		# R430：按 UCI 段类型真值数 wifi-device，不写死 radioN 段名
		#   （5.4 QSDK 是 wifi0/wifi1，旧判据会漏数成 0 → 页面显示错误射频数量）
		/=wifi-device$/ { n++ } END { print n+0 }'
}
ht_mhz() { # $1=radioX：uci htmode 里的真实频宽数字（HE80→80；取不到返回空）
	local h; h="$(uci -q get "wireless.$1.htmode" 2>/dev/null)"
	case "$h" in
	  *160*) echo 160 ;; *80*) echo 80 ;; *40*) echo 40 ;; *20*) echo 20 ;; *) : ;;
	esac
}
w24_snr() { # 2.4G 已关联站点的平均 signal avg 减本机噪声；无源返回空
	local dump avg n
	dump="$(iw dev "$R24_DEV" station dump 2>/dev/null)"
	avg="$(printf '%s\n' "$dump" | awk '
		/signal avg:/ { for(i=1;i<=NF;i++) if($i=="avg:") {v=$(i+1); gsub(/[^0-9.\-]/,"",v); if(v!=""){s+=v;n++} } }
		END { if(n>0) printf "%.1f", s/n }')"
	[ -z "$avg" ] && return
	case "$V24_noise" in ''|*[!0-9.\-]*) return ;; esac
	awk -v a="$avg" -v b="$V24_noise" 'BEGIN{printf "%.1f", a-b}' 2>/dev/null
}

# ---------- R303：网桥/WAN 网口累计字节（实时上传下载速率的真实来源） ----------
# 优先 br-lan（AP/WDS 网桥实际转发口），否则第一个 operstate=up 的有线口；
# 只读 /sys/class/net 的 statistics 累计值，取不到输出 null→--，不估算速率。
traffic_if() {
	local p
	if [ -r /sys/class/net/br-lan/statistics/rx_bytes ]; then printf 'br-lan'; return; fi
	for p in /sys/class/net/*; do
		case "$(basename "$p")" in eth*|wan*|lan*) : ;; *) continue ;; esac
		[ "$(cat "$p/operstate" 2>/dev/null)" = "up" ] && { basename "$p"; return; }
	done
}
traffic_rx() { local i="$(traffic_if)"; [ -n "$i" ] && cat "/sys/class/net/$i/statistics/rx_bytes" 2>/dev/null; }
traffic_tx() { local i="$(traffic_if)"; [ -n "$i" ] && cat "/sys/class/net/$i/statistics/tx_bytes" 2>/dev/null; }

# ---------- 系统 ----------
board_model() {
  local m
  m="$(cat /tmp/sysinfo/model 2>/dev/null)"
  [ -z "$m" ] && m="$(uci -q get system.@system[0].pretty_hostname 2>/dev/null)"
  [ -z "$m" ] && m="$(cat /proc/device-tree/model 2>/dev/null | tr -d '\0')"
  # 🔴 R363/R366 实机「没读取到设备型号」：精简固件首次开机 /tmp/sysinfo/model 可能
  #   还没生成、DTS model 被裁掉 → 三处全空显示 --。补 /etc/board.json 的 model.name
  #   只读真值回退：有 jsonfilter 用它精确取，没有就用 sed/awk 取（R366 合包零额外
  #   硬依赖，装到别人的 OpenWrt 也不能因缺 jsonfilter 丢型号）。仍不写死机型常量、
  #   不按 OUI/MAC 猜厂商、取不到一律留空 → 页面 --（主题仓铁律 1）。
  [ -z "$m" ] && [ -s /etc/board.json ] && {
    if command -v jsonfilter >/dev/null 2>&1; then
      m="$(jsonfilter -i /etc/board.json -e '@.model.name' 2>/dev/null | tr -d '"\r\n')"
    fi
    [ -z "$m" ] && m="$(sed -n 's/.*"name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' /etc/board.json 2>/dev/null | head -1)"
  }
  [ -z "$m" ] && m="$(cat /tmp/sysinfo/board_name 2>/dev/null)"
  printf '%s' "$m"
}
board_name() { cat /tmp/sysinfo/board_name 2>/dev/null; }
firmware() { cat /etc/openwrt_release 2>/dev/null | awk -F"'" '/DISTRIB_RELEASE/{print $2; exit}'; }
kernel() { uname -r 2>/dev/null; }
hostname() { uci -q get system.@system[0].hostname 2>/dev/null || uname -n 2>/dev/null; }
uptime_s() { awk '{print int($1)}' /proc/uptime 2>/dev/null; }
epoch_now() { date +%s 2>/dev/null; }
mem_pct() {
  awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{if(t>0)printf "%d",(t-a)*100/t}' /proc/meminfo 2>/dev/null
}
load_pct() {
  awk '{printf "%d",$1*100}' /proc/loadavg 2>/dev/null
}
disk_pct() {
  df 2>/dev/null | awk '/\/overlay|\/rom|\/$/{if($2>0){printf "%d",$3*100/$2; exit}}'
}
temp_c() {
  for z in /sys/class/thermal/thermal_zone*/temp /sys/class/hwmon/hwmon*/temp1_input; do
    [ -r "$z" ] && { v="$(cat "$z" 2>/dev/null)"; [ -n "$v" ] && { echo $((v/1000)); return; }; }
  done
  printf ''
}
# ---------- R322：系统状态真值 ----------
# CPU 使用率 = /proc/stat 相邻两次采样的 (总 jiffies 增量 - idle 增量) / 总增量。
# 与 load_pct（/proc/loadavg 的 1 分钟负载 ×100，可 >100）严格区分，不拿负载冒充 CPU。
# 前值只放 tmpfs 缓存文件（与既有 CACHE/LOCK 同类，非系统状态、非常驻进程）；
# 首次采集没有前值 → 输出空 → kv_n 转 null → 页面 "--"，下一次 5s 轮询起出真值。
CPU_PREV=/tmp/ztjm-cpu.prev
cpu_pct() {
  local cur tot idle ptot pidle dt di out
  cur="$(awk '/^cpu /{print $2+$3+$4+$5+$6+$7+$8, $5+$6; exit}' /proc/stat 2>/dev/null)"
  [ -z "$cur" ] && { printf ''; return; }
  tot="${cur%% *}"; idle="${cur#* }"
  case "$tot" in ''|*[!0-9]*) printf ''; return ;; esac
  case "$idle" in ''|*[!0-9]*) printf ''; return ;; esac
  if [ -r "$CPU_PREV" ]; then
    ptot="$(awk '{print $1}' "$CPU_PREV" 2>/dev/null)"
    pidle="$(awk '{print $2}' "$CPU_PREV" 2>/dev/null)"
    case "$ptot" in ''|*[!0-9]*) ptot=0 ;; esac
    case "$pidle" in ''|*[!0-9]*) pidle=0 ;; esac
    dt=$((tot - ptot)); di=$((idle - pidle))
    # 只在增量自洽时输出真值；/proc 计数器回绕、并发读到旧值一律空，不编造
    if [ "$dt" -gt 0 ] && [ "$di" -ge 0 ] && [ "$di" -le "$dt" ]; then
      out=$(((dt - di) * 100 / dt))
      [ "$out" -ge 0 ] && [ "$out" -le 100 ] && { printf '%s' "$out"; }
    fi
  fi
  printf '%s %s\n' "$tot" "$idle" > "$CPU_PREV" 2>/dev/null
  printf ''
}
# 单位 MB（整数，/proc/meminfo 的 kB / 1024）；取不到输出空，不估。
mem_total_mb() {
  awk '/^MemTotal:/{if($2>0)printf "%d",$2/1024; exit}' /proc/meminfo 2>/dev/null
}
# "剩余内存"取内核 MemAvailable（可回收缓存后真实可用量），与 mem_pct 同口径自洽。
mem_avail_mb() {
  awk '/^MemAvailable:/{if($2>0)printf "%d",$2/1024; exit}' /proc/meminfo 2>/dev/null
}
# 坐标：只认配置或外部 GPS，缺则空（不估算）
coord_self() {
  local la lo al
  la="$(uci -q get ztjm.location.latitude 2>/dev/null)"
  lo="$(uci -q get ztjm.location.longitude 2>/dev/null)"
  al="$(uci -q get ztjm.location.altitude 2>/dev/null)"
  [ -z "$la" ] && [ -x /usr/bin/gpsd-json ] && {
    la="$(/usr/bin/gpsd-json 2>/dev/null | jsonfilter -e '@.lat' 2>/dev/null)"
    lo="$(/usr/bin/gpsd-json 2>/dev/null | jsonfilter -e '@.lon' 2>/dev/null)"
  }
  # 经纬度必须齐全、为数字且在合法范围，否则输出空（调用方转 null），
  # 绝不拼出半截对象；范围校验防止误配置算出荒谬距离（R307）。
  case "$la$lo" in ''|*[!0-9.\-]*) return ;; esac
  [ -z "$la" ] || [ -z "$lo" ] && return
  coord_in_range "$la" "$lo" || return
  printf '{"lat":%s,"lon":%s' "$la" "$lo"
  case "$al" in ''|*[!0-9.\-]*) ;; *) printf ',"alt":%s' "$al" ;; esac
  printf '}'
}
# 纬度 -90~90、经度 -180~180；awk 一次判断，不新增进程链
coord_in_range() {
  awk -v a="$1" -v b="$2" 'BEGIN{exit !((a+0)>=-90&&(a+0)<=90&&(b+0)>=-180&&(b+0)<=180)}' 2>/dev/null
}
# R307 对端坐标：与 UBNT airOS 同口径——由两端坐标（配置/GPS 真值）算距离，
# 绝不从 RSSI 或协商速率反推。缺任一坐标输出字面 null → 前端显示 --。
coord_peer() {
  local la lo al
  la="$(uci -q get ztjm.location.peer_latitude 2>/dev/null)"
  lo="$(uci -q get ztjm.location.peer_longitude 2>/dev/null)"
  al="$(uci -q get ztjm.location.peer_altitude 2>/dev/null)"
  case "$la$lo" in ''|*[!0-9.\-]*) return ;; esac
  [ -z "$la" ] || [ -z "$lo" ] && return
  coord_in_range "$la" "$lo" || return
  printf '{"lat":%s,"lon":%s' "$la" "$lo"
  case "$al" in ''|*[!0-9.\-]*) ;; *) printf ',"alt":%s' "$al" ;; esac
  printf '}'
}
coord_peer_or_null() {
  local c; c="$(coord_peer)"
  if [ -z "$c" ]; then printf 'null'; else printf '%s' "$c"; fi
}
# 供 printf 使用：coord 为空 → 字面 null（旧版 sed 引号写错会吞掉后续整段 JSON）
coord_or_null() {
  local c; c="$(coord_self)"
  if [ -z "$c" ]; then printf 'null'; else printf '%s' "$c"; fi
}

# ---------- 网络 ----------
# R320 老系统能力回退（5.4.164 / 24.10 / QSDK / busybox ip 无 -j、未编 ip-full）：
#   ① ip -j + jsonfilter：iproute2 全功能 / 已装 ip-full 的新系统，原路径不变；
#   ② ip addr|link show 文本 + awk：老 busybox ip，纯 POSIX ash，不要求任何 JSON 能力；
#   ③ /sys/class/net/<dev>/address：sysfs 真值，MAC 在任何 Linux 上都有。
# 候选设备：br-lan 优先，再补 uci 的 network.lan.device / ifname（去重、只取第一个口）。
# 只输出系统真实读到的值，且做格式清洗，防"jsonfilter 对异常/空输入回显全文"被当成 IP/MAC；
# 三级全空 → 空 → kv_s 转 null → 页面 "--"（铁律 1，绝不补默认值 / 示例值 / 猜测值）。
# 不改两固件仓 .config、不新增依赖、不要求 ip-full、不链接任何新 ABI/库。
ip4_clean() { # 只放行合法点分 IPv4，其余一律空
  case "$1" in ''|*[!0-9.]*) return 0 ;; esac
  printf '%s' "$1" | awk -F. 'NF==4 && $1~/^[0-9]+$/ && $2~/^[0-9]+$/ && $3~/^[0-9]+$/ && $4~/^[0-9]+$/ \
    && $1<=255 && $2<=255 && $3<=255 && $4<=255 {print; exit}'
}
mac_clean() { # 只放行 6 组十六进制冒分 MAC，其余一律空
  case "$1" in ''|*[!0-9a-fA-F:]*) return 0 ;; esac
  case "$1" in ??:??:??:??:??:??) printf '%s' "$1" ;; esac
}
lan_dev() {
  local d
  d="$(uci -q get network.lan.device 2>/dev/null || uci -q get network.lan.ifname 2>/dev/null)"
  [ -z "$d" ] && d=br-lan
  printf '%s' "${d%% *}"
}
lan_devs() { # br-lan 优先，再补 uci 的 lan 设备（去重）
  local d; d="$(lan_dev)"
  printf 'br-lan\n'
  [ "$d" != "br-lan" ] && printf '%s\n' "$d"
}
self_ipmac() {
  local d v
  for d in $(lan_devs); do
    v="$(ip4_clean "$(ip -j addr show dev "$d" 2>/dev/null | jsonfilter -e '@[0].addr_info[@.family="inet"].local' 2>/dev/null)")"
    [ -n "$v" ] && { printf '%s' "$v"; return; }
    v="$(ip4_clean "$(ip addr show dev "$d" 2>/dev/null | awk '$1=="inet"{sub(/\/.*/,"",$2); print $2; exit}')")"
    [ -n "$v" ] && { printf '%s' "$v"; return; }
  done
  printf ''
}
self_mac() {
  local d v
  for d in $(lan_devs); do
    v="$(mac_clean "$(ip -j link show dev "$d" 2>/dev/null | jsonfilter -e '@[0].address' 2>/dev/null)")"
    [ -n "$v" ] && { printf '%s' "$v"; return; }
    v="$(mac_clean "$(ip link show dev "$d" 2>/dev/null | awk '$1=="link/ether"{print $2; exit}')")"
    [ -n "$v" ] && { printf '%s' "$v"; return; }
    v="$(mac_clean "$(cat "/sys/class/net/$d/address" 2>/dev/null)")"
    [ -n "$v" ] && { printf '%s' "$v"; return; }
  done
  printf ''
}
# 对端：邻居表 + station dump（本端只能看到 MAC，IP 需 ARP/邻居表命中）
peer_mac() { printf '%s' "$STA_MAC"; }
# R430 契约对齐：对端主机名本端仅能由 DHCP 租约按 station dump 的对端 MAC 反查；
# 查不到输出空 → kv_s 转 null → 页面 "--"，绝不猜主机名、不写机型常量。
peer_host() {
  [ -z "$STA_MAC" ] && return
  [ -f /tmp/dhcp.leases ] || return
  awk -v m="$STA_MAC" '$2==m {print $4; exit}' /tmp/dhcp.leases 2>/dev/null
}
peer_ip_from_arp() {
  [ -z "$STA_MAC" ] && return
  # ip neigh 实际格式：IP dev DEV lladdr MAC STATE
  # 旧版按 $4 判状态（其实是 lladdr），状态列在 $6，导致永远取不到对端 IP。
  # 改为扫描所有字段找状态，命中再取 $1（R287 修复）
  ip neigh 2>/dev/null | grep -i "$STA_MAC" \
    | awk '{for(i=3;i<=NF;i++) if($i=="REACHABLE"||$i=="STALE"||$i=="DELAY"){print $1; exit}}'
}

# ---------- R306：刷新间隔与 AP 上联真值 ----------
# 借鉴 UniWRT Portal 的 netmap_interval：uci 可配 3~60 秒，非法值忽略回默认 5。
# 只随同一次批量响应下发，不改一次采集/链式排程口径，不新增进程链。
poll_interval() {
  p="$(uci -q get ztjm.global.poll_interval 2>/dev/null)"
  case "$p" in ''|*[!0-9]*) p=5 ;; *) [ "$p" -ge 3 ] && [ "$p" -le 60 ] || p=5 ;; esac
  printf '%s' "$p"
}
# AP 模式下把上级路由画成 uplink：默认路由的网关 IP 与上联口，取不到给 null。
uplink_info() {
  ip -4 route show default 2>/dev/null | awk '/^default/{print $3, $5; exit}'
}

# ---------- 主输出 ----------
# R291：一次采集内复用的值先算好，避免同一次 CGI 重复 fork 同名命令
# R301：在主 shell 直接生成一次 station dump 并缓存路径（命令替换的子 shell 会继承
# STA_DUMP 变量，从而命中同一份缓存；否则子 shell 里赋值不回传，每次都重跑 iw）。
dump_stations >/dev/null
STA_MAC="$(pick_sta)"
V_mode="$(wlan_mode)"
V_ssid="$(wlan_ssid)"; V_chan="$(wlan_chan)"; V_freq="$(wlan_freq)"
V_rate="$(wlan_rate)"; V_rssi="$(wlan_rssi)"; V_noise="$(wlan_noise)"
V_txpower="$(wlan_txpower)"; V_assoc="$(wlan_assoc)"
V_host="$(hostname)"; V_model="$(board_model)"; V_board="$(board_name)"
V_fw="$(firmware)"; V_kernel="$(kernel)"
V_uptime="$(uptime_s)"; V_epoch="$(epoch_now)"
V_mem="$(mem_pct)"; V_load="$(load_pct)"; V_disk="$(disk_pct)"; V_temp="$(temp_c)"
V_cpu="$(cpu_pct)"; V_memtotal="$(mem_total_mb)"; V_memavail="$(mem_avail_mb)"
V_coord="$(coord_or_null)"
V_peercoord="$(coord_peer_or_null)"
V_selfip="$(self_ipmac)"; V_selfmac="$(self_mac)"; V_peerip="$(peer_ip_from_arp)"
V_peermac="$(peer_mac)"
# R301：CCQ / 容量 / TX·RX 速率 / 信号均值全部取 station dump 真实计数（见 station_stats）
V_STATS="$(station_stats)"
# 纯 awk 取标量：不依赖 jsonfilter 的版本/实现差异，也不多起一个进程
# （桩环境里 jsonfilter 对未知表达式会回显全文，曾让整串 JSON 被当成数值）。
jsget() {
  printf '%s' "$V_STATS" | awk -v k="\"$1\"" '
    { i=index($0,k); if(i==0){print "";exit}
      r=substr($0,i+length(k)+1); sub(/^:/,"",r); sub(/[, }].*$/,"",r); print r }'
}
V_ccq="$(jsget ccq)"; V_capacity="$(jsget capacity_pct)"
V_txrate="$(jsget tx_rate_mbps)"; V_expected="$(jsget expected_throughput_mbps)"
V_sigavg="$(jsget signal_avg)"
V_rxrate="$(jsget rx_rate_mbps)"
# R297：SNR = RSSI - 噪声（真值差）；链路质量按 SNR 线性换算并明示公式。
V_snr=""; V_quality=""
case "$V_rssi" in ''|*[!0-9.\-]*) ;; *)
  case "$V_noise" in ''|*[!0-9.\-]*) ;; *)
    V_snr=$(awk -v a="$V_rssi" -v b="$V_noise" 'BEGIN{printf "%.1f", a-b}' 2>/dev/null)
    V_quality=$(awk -v s="$V_snr" 'BEGIN{q=(s-5)*2; if(q<0)q=0; if(q>100)q=100; printf "%.0f", q}' 2>/dev/null)
  esac
esac
# R303：2.4G 段与网口流量段（真值，缺则 null）
V24_ssid="$(w24_ssid)"; V24_chan="$(w24_chan)"; V24_freq="$(w24_freq)"
V24_noise="$(w24_noise)"; V24_txp="$(w24_txpower)"; V24_assoc="$(w24_assoc)"
V24_if="$R24_DEV"; V24_ht="$(ht_mhz "$W24_DEV")"; V24_snr="$(w24_snr)"
V_RADIO_COUNT="$(radio_count)"; V_HT_MHZ="$(ht_mhz "$WL_IF")"
V_POLL="$(poll_interval)"; V_UP="$(uplink_info)"
V_upip="${V_UP%% *}"; V_updev="${V_UP#* }"
V_TR_if="$(traffic_if)"; V_TR_rx="$(traffic_rx)"; V_TR_tx="$(traffic_tx)"

TMP=/tmp/ztjm-data.tmp.$$
trap 'rm -rf "$LOCK" "$TMP" "$STA_DUMP" "$STA_DUMP24" "$ALL_STA" "$FDB_DUMP" 2>/dev/null' EXIT
FDB_DUMP="$TMP.fdb"; fdb_ports > "$FDB_DUMP" 2>/dev/null
exec 3>&1 1>"$TMP"

printf '{'
# --- wireless ---
printf '"wireless":{'
printf '%s,' "$(kv_s mode "$V_mode")"
printf '%s,' "$(kv_s ssid "$V_ssid")"
printf '%s,' "$(kv_n channel "$V_chan")"
printf '%s,' "$(kv_n freq_mhz "$V_freq")"
printf '%s,' "$(kv_n rate_mbps "$V_rate")"
printf '%s,' "$(kv_n rssi "$V_rssi")"
printf '%s,' "$(kv_n noise "$V_noise")"
printf '%s,' "$(kv_s txpower "$V_txpower")"
printf '%s,' "$(kv_n assoc_count "$V_assoc")"
printf '%s,' "$(kv_n rx_rate_mbps "$V_rxrate")"
printf '%s,' "$(kv_n snr_db "$V_snr")"
printf '%s,' "$(kv_n quality_pct "$V_quality")"
printf '%s,' "$(kv_n ccq "$V_ccq")"
printf '%s,' "$(kv_n capacity_pct "$V_capacity")"
printf '%s,' "$(kv_n tx_rate_mbps "$V_txrate")"
printf '%s,' "$(kv_n expected_throughput_mbps "$V_expected")"
printf '%s,' "$(kv_n signal_avg "$V_sigavg")"
printf '%s,' "$(kv_n radio_count "$V_RADIO_COUNT")"
printf '%s,' "$(kv_n ht_mhz "$V_HT_MHZ")"
printf '%s,' "$(kv_b associated "$([ -n "$STA_MAC" ] && echo true || echo false)")"
printf '%s'  '"_if":"'"$(jstr "$R5_DEV")"'"'
printf '},'
# --- R303：2.4G 无线（AP 页双射频展示） ---
printf '"w24":{'
printf '%s,' "$(kv_s ssid "$V24_ssid")"
printf '%s,' "$(kv_n channel "$V24_chan")"
printf '%s,' "$(kv_n freq_mhz "$V24_freq")"
printf '%s,' "$(kv_n noise "$V24_noise")"
printf '%s,' "$(kv_s txpower "$V24_txp")"
printf '%s,' "$(kv_n assoc_count "$V24_assoc")"
printf '%s,' "$(kv_n ht_mhz "$V24_ht")"
printf '%s,' "$(kv_n snr_db "$V24_snr")"
printf '%s'  '"_if":"'"$(jstr "$V24_if")"'"'
printf '},'
# --- R303：网口累计字节（前端按相邻轮询增量换算真实 Mbps） ---
printf '"traffic":{'
printf '%s,' "$(kv_n rx_bytes "$V_TR_rx")"
printf '%s,' "$(kv_n tx_bytes "$V_TR_tx")"
printf '%s'  '"_if":"'"$(jstr "$V_TR_if")"'"'
printf '},'
# --- self ---
printf '"self":{'
printf '%s,' "$(kv_s hostname "$V_host")"
printf '%s,' "$(kv_s model "$V_model")"
printf '%s,' "$(kv_s board "$V_board")"
printf '%s,' "$(kv_s ip "$V_selfip")"
printf '%s,' "$(kv_s mac "$V_selfmac")"
printf '%s,' "$(kv_s role "$V_mode")"
printf '"coord":%s' "$V_coord"
printf '},'
# --- peer（本端只能看到 MAC；其余需对端回报）---
printf '"peer":{'
printf '%s,' "$(kv_s hostname "$(peer_host)")"
printf '%s,' "$(kv_s model "")"
printf '%s,' "$(kv_s mac "$V_peermac")"
printf '%s,' "$(kv_s ip "$V_peerip")"
printf '%s,' "$(kv_n rssi "$V_rssi")"
printf '"coord":%s' "$V_peercoord"
printf '},'
# --- system ---
printf '"system":{'
printf '%s,' "$(kv_s hostname "$V_host")"
printf '%s,' "$(kv_s model "$V_model")"
printf '%s,' "$(kv_s firmware "$V_fw")"
printf '%s,' "$(kv_s kernel "$V_kernel")"
printf '%s,' "$(kv_s board "$V_board")"
printf '%s,' "$(kv_n uptime_s "$V_uptime")"
printf '%s,' "$(kv_n mem_pct "$V_mem")"
printf '%s,' "$(kv_n cpu_pct "$V_cpu")"
printf '%s,' "$(kv_n mem_total_mb "$V_memtotal")"
printf '%s,' "$(kv_n mem_avail_mb "$V_memavail")"
printf '%s,' "$(kv_n load_pct "$V_load")"
printf '%s,' "$(kv_n disk_pct "$V_disk")"
printf '%s,' "$(kv_n temp_c "$V_temp")"
printf '%s,' "$(kv_n poll_interval "$V_POLL")"
printf '"coord":%s' "$V_coord"
# R357 默认密码待改真值：随同一次批量响应下发，不新增请求/定时器/常驻
printf ',"need_passwd_change":%s' "$([ -f /etc/ztjm/need-passwd-change ] && echo true || echo false)"
printf ',"need_wifi_passwd_change":%s' "$([ -f /etc/ztjm/need-wifi-passwd-change ] && echo true || echo false)"
printf ',"need_wds_passwd_change":%s' "$([ -f /etc/ztjm/need-wds-passwd-change ] && echo true || echo false)"
# R373：会话真值由服务端判（HTTP_COOKIE 能读 HttpOnly 的 sysauth_http），随同一次
#   批量响应下发，不新增请求/定时器/常驻；前端不再靠 document.cookie 猜登录态。
case "${HTTP_COOKIE:-}" in
	*sysauth=*|*sysauth_http=*) printf ',"authed":true' ;;
	*)                          printf ',"authed":false' ;;
esac
printf '},'
# --- network：网口只报网口速率 ---
printf '"network":{'
printf '"ports":['
first=1
# R304 / R372：只列"实际内网物理网口"真值，绝不按名字猜口。
#   ① 首选 br-lan 的桥成员（/sys/class/net/br-lan/brif/*）——DSA 下正好是 lan1..lan4
#      四个用户口；eth1 是 DSA conduit（lan*@eth1）、wan 不在桥内，天然不出现。
#   ② 无桥成员时退到 lan[0-9]* 物理口；再退到 eth[0-9]* 但排除 DSA master。
#   ③ 只报真实网口数量：不补假口、不显示虚拟桥、不显示非内网 WAN 口。
#   ④ speed 取不到 / 为 -1（接口 down 时 sysfs 常见）/ <=0 / 非数字一律 null→页面 --，
#      绝不把 -1 渲染成 "-1M 全双工" 这种假值。
port_list() {
  local p d
  for d in /sys/class/net/br-lan/brif/*; do
    [ -e "$d" ] || continue
    p="$(basename "$d")"
    case "$p" in br-*|wlan*|wifi*|ath*|gre*|gretap*|erspan*) continue ;; esac
    printf '%s\n' "$p"
  done | grep -v '^br-'
}
# R428：5.4 QSDK（qca-ssdk / ess-switch）单 netdev 形态的兼容真值源。
#   该形态 br-lan/brif 只有 eth1（CPU conduit），四个用户口在交换芯片里、
#   不暴露 netdev → 旧 port_list 只能报 1 个口（AP 页看起来"只剩插线那个口"）。
#   主题仓铁律：不按机型常量补假口、不猜端口名、不编造 link 状态。
#   改为只读固件仓按机型真值固化并刷新的 /etc/ztjm/switch-ports.status，
#   每行 name|operstate|speed_mbps|mac；取不到/非法一律跳过，最多 8 行。
#   无该真值源时保持原口径：如实只报桥成员那 1 个口，不补假口。
#   只在「桥成员 <=1 且是 eth* conduit」时启用；6.18 DSA 四口形态完全不碰此分支。
switch_ports_rows() {
  [ -r /etc/ztjm/switch-ports.status ] || return 0
  awk -F'|' '
    /^[[:space:]]*#/ || NF<2 { next }
    {
      n=$1; op=$2; sp=$3; ma=$4
      if (n !~ /^[A-Za-z0-9_.@-]+$/) next
      if (op != "up" && op != "down") op="unknown"
      if (sp !~ /^[0-9]+$/ || sp+0 <= 0) sp="null"; else sp=sp+0
      gsub(/[^A-Fa-f0-9:]/,"",ma)
      if (o!="") o=o ","
      o=o "{\"name\":\"" n "\",\"speed_mbps\":" sp ",\"operstate\":\"" op "\",\"mac\":\"" ma "\"}"
      if (++c>=8) exit
    }
    END { printf "%s", o }
  ' /etc/ztjm/switch-ports.status 2>/dev/null
}
PL="$(port_list | sort -u | head -8)"
[ -z "$PL" ] && PL="$(ls /sys/class/net 2>/dev/null | grep -E '^lan[0-9]+$' | sort -u | head -8)"
[ -z "$PL" ] && PL="$(ls /sys/class/net 2>/dev/null | grep -E '^eth[0-9]+$' | sort -u | head -4)"
PL_N="$(printf '%s\n' "$PL" | grep -c '[^[:space:]]')"
PL_ONE="$(printf '%s\n' "$PL" | head -1)"
SW_ROWS=""
if [ "$PL_N" -le 1 ]; then
  case "$PL_ONE" in ''|eth[0-9]*) SW_ROWS="$(switch_ports_rows)" ;; esac
fi
if [ -n "$SW_ROWS" ]; then
  printf '%s' "$SW_ROWS"
else
for p in $PL; do
  [ -d "/sys/class/net/$p" ] || continue
  sp="$(cat /sys/class/net/$p/speed 2>/dev/null)"
  op="$(cat /sys/class/net/$p/operstate 2>/dev/null)"
  ma="$(cat /sys/class/net/$p/address 2>/dev/null)"
  case "$sp" in ''|*[!0-9.\-]*) sp=null ;; esac
  case "$sp" in null|''|-*|0|0.*) sp=null ;; esac
  [ -z "$sp" ] && sp=null
  [ "$first" = 0 ] && printf ','
  printf '{"name":"%s","speed_mbps":%s,"operstate":"%s","mac":"%s"}' \
    "$(jstr "$p")" "$sp" "$(jstr "${op:-unknown}")" "$(jstr "$ma")"
  first=0
done
fi
printf '],'
printf '%s,' "$(kv_s uplink_dev "$V_updev")"
printf '%s' "$(kv_s uplink_ip "$V_upip")"
printf '},'
# --- time：设备时间权威 ---
printf '"time":{"epoch":%s,"uptime_s":%s},' "$(num_or_null "$V_epoch")" "$(num_or_null "$V_uptime")"
# --- 列表：无数据给空数组，页面显示 -- ---
printf '"links":'
station_links
printf ',"interfaces":[],"routes":[],"leases":'
station_leases
printf ',"log":[]'
printf '}\n'

# ---------- 输出并落缓存（原子 mv，读端永远看到完整 JSON） ----------
exec 1>&3
cat "$TMP" 2>/dev/null
mv -f "$TMP" "$CACHE" 2>/dev/null
[ "$NOW" -gt 0 ] && echo "$NOW" > "$CACHE_TS" 2>/dev/null
rm -rf "$LOCK" "$TMP" 2>/dev/null
trap - EXIT
exit 0
