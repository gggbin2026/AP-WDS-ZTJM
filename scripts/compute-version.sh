#!/bin/sh
# ============================================================
# R316 · 自动版本号计算（CI 与本仓护栏同源，唯一口径）
# ------------------------------------------------------------
# 用法：
#   sh scripts/compute-version.sh <run_number> [显式覆盖版本]
#   sh scripts/compute-version.sh 42            → 1.0.42
#   sh scripts/compute-version.sh 42 2.1.0      → 2.1.0
#
# 规则：
#  ① 读 VERSION 取「主.次」基线（VERSION=1.0.1 → 1.0），PATCH 位用
#     GitHub Actions 的 github.run_number：每次运行必然比上一次大，
#     所以每次产出的 tag / 包名 / Release 标题都不会重复，拉取者一眼能分清新旧。
#  ② 推 v* 标签只是「触发」，不再决定版本号（旧写法会把 tag 名当版本，
#     重复推同一个 tag 就永远发同一个版本）。
#  ③ 显式覆盖只给手动调试用（workflow_dispatch 的 pkgver），留空即自动。
#  ④ 输出必须是纯数字点分三段，供 apk/ipk 版本号与 sed 使用；非法即报错退出。
#  ⑤ 不写文件、不联网、不改 VERSION（仓库 VERSION 是主次基线，不是发布号）。
# ============================================================
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
N="${1:-}"
OVR="${2:-}"
[ -n "$N" ] || { echo "缺少 run_number" >&2; exit 1; }
case "$N" in (*[!0-9]*|'') echo "run_number 非法: $N" >&2; exit 1 ;; esac

BASE="$(tr -d '\r\n ' < "$ROOT/VERSION" 2>/dev/null || echo 1.0.0)"
[ -n "$BASE" ] || BASE="1.0.0"
MAJMIN="${BASE%.*}"

if [ -n "$OVR" ]; then
  V="${OVR#v}"
else
  V="${MAJMIN}.${N}"
fi

# 三段纯数字：apk 版本号不接受字母/日期戳/带前缀 v
printf '%s' "$V" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$' || {
  echo "版本号非法（需 主.次.修订 三段数字）: $V" >&2; exit 1; }
printf '%s\n' "$V"
