#!/bin/sh
# ============================================================
# R433 · 5.4 QSDK 单 netdev 形态：4 个真实网口真值源
# ------------------------------------------------------------
# 背景（R428 定案）：5.4 QSDK 11.5（qca-ssdk / ess-switch）的 br-lan/brif
#   只有 eth1 一条 CPU conduit，四个用户口在交换芯片里、不暴露 netdev；
#   主题仓 ztjm-data 的 port_list() 只能报 1 个口，AP/WDS 界面就"只显示插线那个口"。
#   主题仓 CGI 已有 switch_ports_rows() 只读 /etc/ztjm/switch-ports.status，
#   每行 name|operstate|speed_mbps|mac；本脚本负责在【固件仓侧】把这份真值落地。
#
# 两种模式：
#   --stage <FILES>   编译期接线：固化初始 4 行 + 安装设备端刷新脚本/开机与热插拔触发点
#   --refresh         设备端：用 swconfig（或 ssdk_sh）真值刷新状态文件；绝不编造
#
# 铁律：不写 uci、不改 .config、不启常驻/定时器、不猜机型、不补假口、
#   不编造 link 状态与速率；读不到就保持固化行（down / -1），由页面显示"未连接 / --"。
#   6.18 DSA 形态（brif 成员 >1）直接退出，不写状态文件（CGI 也不读该分支）。
# ============================================================
set -u
PATH=/usr/sbin:/usr/bin:/sbin:/bin; export PATH
STATUS="${ZTJM_STATUS:-/etc/ztjm/switch-ports.status}"   # 仅桩测可覆盖；设备端恒为 /etc/ztjm/
PORTS='lan1 lan2 lan3 lan4'
DEV="${ZTJM_SW_DEV:-switch0}"
BASE="${ZTJM_SW_PORT_BASE:-1}"   # swconfig port:N → lan(N-BASE+1)；按实机贴回可校准

say(){ echo "[ztjm-switch-ports] $*"; }

# ---- DSA 形态：不写状态文件（brif 成员 >1 即真 DSA，主题仓 CGI 走 brif 真值）----
dsa_shape(){
  n=$(ls /sys/class/net/br-lan/brif 2>/dev/null | grep -c '[^[:space:]]')
  [ "${n:-0}" -gt 1 ]
}

# ---- 设备端刷新：只把 swconfig 真值写进已固化的 4 行 ----
sw_link_lines(){
  # ZTJM_SWCONFIG_BIN 仅给 CI 桩注入假 swconfig 输出；设备端恒走 PATH 里的真 swconfig。
  if [ -n "${ZTJM_SWCONFIG_BIN:-}" ] && [ -x "$ZTJM_SWCONFIG_BIN" ]; then
    SW="$ZTJM_SWCONFIG_BIN"
  elif command -v swconfig >/dev/null 2>&1; then
    SW=swconfig
  else return 0; fi
  "$SW" dev "$DEV" show 2>/dev/null | grep -E 'link:[[:space:]]*port:[0-9]+' || true
}

refresh(){
  dsa_shape && { say "DSA 形态（brif >1）：保持真值，不写状态文件"; return 0; }
  [ -r "$STATUS" ] || return 0
  L="$(sw_link_lines)"
  [ -n "$L" ] || { say "swconfig 无 link 真值：保持固化行，不编造状态"; return 0; }
  TMP="$STATUS.tmp.$$"
  awk -v b="$BASE" -v lines="$L" '
    BEGIN {
      n=split(lines,a,"\n")
      for(i=1;i<=n;i++){
        if(a[i] ~ /port:[0-9]+/){
          match(a[i],/port:[0-9]+/); p=substr(a[i],RSTART+5,RLENGTH-5)+0
          idx=p-b+1
          if(idx>=1 && idx<=4){
            op=(a[i] ~ /link:up/) ? "up" : "down"
            sp=-1
            if(a[i] ~ /speed:[0-9]+base[TtXx]/){
              match(a[i],/speed:[0-9]+base/); s=substr(a[i],RSTART+6,RLENGTH-6); gsub(/base/,"",s); sp=s+0
            }
            st[idx]=op; speed[idx]=sp
          }
        }
      }
    }
    {
      split($0,f,"|"); nm=f[1]
      for(k=1;k<=4;k++) if(nm=="lan" k){
        op=(st[k]=="up")?"up":"down"; sp=(st[k]=="up"&&speed[k]>0)?speed[k]:-1
        printf "%s|%s|%s|%s\n",nm,op,sp,(f[4]==""?"":f[4])
        next
      }
      print
    }
  ' "$STATUS" > "$TMP" 2>/dev/null || { rm -f "$TMP"; return 0; }
  # 原子替换：读端永远看到完整 4 行
  [ "$(grep -c '[^[:space:]]' "$TMP" 2>/dev/null)" -eq 4 ] || { rm -f "$TMP"; return 0; }
  mv -f "$TMP" "$STATUS" 2>/dev/null || rm -f "$TMP"
  say "已按 swconfig 真值刷新 4 行"
}

# ---- 编译期接线：固化 4 行 + 安装设备端脚本与触发点 ----
stage(){
  F="${1:-}"
  [ -n "$F" ] || { say "--stage 缺 FILES 目录"; return 1; }
  mkdir -p "$F/etc/ztjm" "$F/usr/sbin" "$F/etc/init.d" "$F/etc/hotplug.d/iface" || return 1
  # 初始真值：4 个用户口全未插线、速率未知（不编造 up / 不猜速率）
  ST="$F/etc/ztjm/switch-ports.status"
  : > "$ST"
  for p in $PORTS; do printf '%s|down|-1|\n' "$p" >> "$ST"; done
  # 设备端刷新脚本（本文件自身，--refresh 模式）
  cp -f "$0" "$F/usr/sbin/ztjm-switch-ports" 2>/dev/null || return 1
  chmod 755 "$F/usr/sbin/ztjm-switch-ports"
  cat > "$F/etc/init.d/ztjm-switch-ports" <<'EOF'
#!/bin/sh /etc/rc.common
# R433：开机按交换芯片真值刷新一次 4 口状态（不启常驻、不新增定时器）
START=96
start(){ /usr/sbin/ztjm-switch-ports --refresh; }
boot(){ start; }
EOF
  chmod 755 "$F/etc/init.d/ztjm-switch-ports"
  cat > "$F/etc/hotplug.d/iface/99-ztjm-switch-ports" <<'EOF'
#!/bin/sh
# R433：链路事件触发一次真值刷新（事件驱动，零轮询零常驻）
[ -x /usr/sbin/ztjm-switch-ports ] && /usr/sbin/ztjm-switch-ports --refresh
EOF
  chmod 755 "$F/etc/hotplug.d/iface/99-ztjm-switch-ports"
  say "编译期固化完成：$ST（4 行 down/-1）+ 设备端刷新链"
  cat "$ST"
}

case "${1:-}" in
  --stage)   stage "${2:-}" ;;
  --refresh) refresh ;;
  *) echo "用法: $0 --stage <FILES> | --refresh"; exit 1 ;;
esac
exit 0
