#!/bin/sh
# R382 护栏：信任锚必须让安装路径上的 apk add 零参数（不再靠 --allow-untrusted），
# 且仅在 detached 形态显式降级、绝不静默。用假 apk 桩真跑安装器三形态。
set -u
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
mkdir -p "$W/bin" "$W/keys" "$W/work"
FAIL=0
ck(){ if [ "$1" = 0 ]; then echo "  PASS $2"; else echo "  FAIL $2"; FAIL=$((FAIL+1)); fi; }
cat > "$W/bin/apk" <<'STUB'
#!/bin/sh
echo "$*" >> "$ZTJM_STUB_LOG"
for a in "$@"; do [ "$a" = --allow-untrusted ] && exit 0; done
[ -s "$ZTJM_STUB_KEYS/ztjm-release.rsa.pub" ] && exit 0
echo "ERROR: UNTRUSTED signature" >&2; exit 1
STUB
chmod +x "$W/bin/apk"
: > "$W/apk.log"; printf 'PKG-STUB\n' > "$W/ztjm-theme-ap-1.0.1-r1.apk"; : > "$W/repos"
printf 'PUBKEY-STUB\n' > "$W/ztjm-release.rsa.pub"
run_installer(){
  ZTJM_INSTALL_PATH="$W/bin:/usr/sbin:/usr/bin:/sbin:/bin" \
  ZTJM_STUB_LOG="$W/apk.log" ZTJM_STUB_KEYS="$W/keys" \
  ZTJM_APK_KEYS="$W/keys" ZTJM_APK_REPOS="$W/repos" ZTJM_APK_REPOSD="$W/reposd" \
  ZTJM_APK_REPOS_BAK="$W/repos.bak" ZTJM_INSTALL_WORK="$W/work" \
  ZTJM_POSTINST="$W/no-postinst" \
  sh "$ROOT/scripts/ztjm-install-offline.sh" "$W/ztjm-theme-ap-1.0.1-r1.apk" > "$W/out" 2>&1
}
# 形态 1：原生签名，公钥随包 → 安装器首步预置，apk add 零参数
: > "$W/apk.log"; run_installer; R1=$?
grep -q '信任形态=native' "$W/out"; ck $? '形态1 原生签名→信任形态=native'
grep -q -- '--allow-untrusted' "$W/apk.log"; ck $([ $? -eq 0 ] && echo 1 || echo 0) '形态1 apk add 零参数'
[ "$R1" = 0 ]; ck $? '形态1 退出 0'
# 形态 2：仅 detached，无随包公钥 → 显式降级、成功、不静默
rm -f "$W/ztjm-release.rsa.pub" "$W/keys/ztjm-release.rsa.pub"
: > "$W/apk.log"; run_installer; R2=$?
grep -q '信任形态=detached' "$W/out"; ck $? '形态2 降级形态留痕'
grep -q '降级 --allow-untrusted' "$W/out"; ck $? '形态2 降级显式打印'
[ "$R2" = 0 ]; ck $? '形态2 降级仍成功'
# 形态 3：公钥在但零参数被拒（签名不匹配）→ 带参数重试，不静默吞掉
printf 'PUBKEY-STUB\n' > "$W/ztjm-release.rsa.pub"
cat > "$W/bin/apk" <<'STUB'
#!/bin/sh
echo "$*" >> "$ZTJM_STUB_LOG"
for a in "$@"; do [ "$a" = --allow-untrusted ] && exit 0; done
exit 1
STUB
chmod +x "$W/bin/apk"; : > "$W/apk.log"; run_installer; R3=$?
grep -q -- '--allow-untrusted' "$W/apk.log"; ck $? '形态3 零参数被拒后带参数重试'
grep -q '信任形态=detached' "$W/out"; ck $? '形态3 重试仍留痕'
[ "$R3" = 0 ]; ck $? '形态3 不静默失败'
# 文档与清单收敛
grep -q '唯一照抄命令' scripts/gen-release-notes.sh; ck $? '发版说明唯一照抄命令'
grep -q '反例：裸敲' scripts/gen-release-notes.sh; ck $? '发版说明标红裸 apk 反例'
grep -q "'trust':signing.get" .github/workflows/release.yml; ck $? '清单带 trust 真值'
grep -q 'zero_arg_apk_add' scripts/sign-release.sh; ck $? '签名状态写 zero_arg_apk_add'
grep -q '信任锚（R382' README.md; ck $? 'README 信任锚口径'
[ "$FAIL" = 0 ] && echo 'R382 护栏 OK（13 项）' || echo "R382 护栏 FAIL=$FAIL"
exit "$FAIL"
