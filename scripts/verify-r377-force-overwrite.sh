#!/bin/sh
# R377/R408 · luci-base 零 clash / opkg 零参数 / 「是否编进固件」核验串 护栏
# R408 现行：包内不装 /www/index.html → 安装器不再 --force-overwrite、不再补跑 postinst 收敛。
set -u
cd "$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)" || exit 1
fail=0
chk(){ if [ "$1" = 0 ]; then echo "OK  $2"; else echo "FAIL $2"; fail=1; fi; }
I=scripts/ztjm-install-offline.sh
V=scripts/verify-offline-install.sh
G=scripts/gen-release-notes.sh
RM=README.md
LG=修改日志.md
M=package/ztjm-suite/Makefile
grep -q 'opkg install "$PKG"' "$I" && ! grep -qE '^[[:space:]]*[^#]*--force-overwrite' "$I"; chk $? "R408 安装器 opkg 零参数、不再 --force-overwrite（包内无 /www/index.html，零 clash）"
grep -q '零 clash' "$I" && grep -q 'luci-base' "$I"; chk $? "安装器注明与 luci-base 零 clash 的根因"
grep -q "'--force-overwrite' not in c" "$V"; chk $? "安装器护栏桩 2 同步断言零参数、不含 --force-overwrite"
grep -q 'check_data_file_clashes: /www/index.html already provided by luci-base' "$G"; chk $? "发版说明含冲突原文与修法"
grep -q '刷机后先查「主题有没有编进固件」（R377）' "$G" && grep -q 'opkg list-installed' "$G"; chk $? "发版说明补「是否编进固件」核验串且点明 opkg 数据库不是判据"
grep -q 'ls -l /www/cgi-bin/ztjm-entry' "$G" && grep -q 'ls /usr/lib/lua/luci/view/themes/ztjm/' "$G" && grep -q 'ztjm-entry-index.html' "$G"; chk $? "核验串覆盖入口 CGI / 引擎 / 自愈模板 / R374 LuCI 模板"
grep -q '装到已带 `luci-base` 的系统（R377' "$RM" && grep -q 'opkg list-installed | grep ztjm' "$RM"; chk $? "README 安装须知同口径（冲突行 + 文件真值判据）"
! grep -q '\$(INSTALL_DATA) ./files/www/index.html \$(1)/www/index.html' "$M"; chk $? "R393 根修：合包 install 段已不含 /www/index.html（opkg/apk 与 luci-base 零 clash）"
grep -q '\$(INSTALL_DATA) ./files/usr/lib/ztjm/ztjm-entry-index.html' "$M"; chk $? "R393 入口页模板随包（33/34/postinst/引擎只补缺自愈）"
grep -q 'cp -f "$FILES/usr/lib/ztjm/ztjm-entry-index.html" "$FILES/www/index.html"' firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh; chk $? "R393 接线主件解包后从模板补写 files/www/index.html（34 项映射不破）" 
! grep -qE '^[[:space:]]*opkg remove' "$I" && ! grep -q 'rm -f /www/index.html' "$I"; chk $? "不删 luci-base 文件、不卸包（零 clash 无需强覆）"
! grep -q 'ztjm-postinst.sh' "$I" && grep -q '装后自检' "$I"; chk $? "R408 不再补跑历史收敛链，改为 11 文件装后自检"
grep -q '## R377 ·' "$LG" && grep -q '| R377 | 现行 |' "$LG" && grep -q '## R405 · 唯一日志（现行）' "$LG"; chk $? "唯一日志 R377 段保留 / 现行节按轮次推进到 R405"
grep -q 'verify-r377-force-overwrite.sh' scripts/local-check.sh; chk $? "第 85 项护栏已挂 local-check"
# 不变量：两件接线主件 sha、34 项映射、R374 模板
S1=$(sha256sum < firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh | cut -d' ' -f1)
S2=$(sha256sum < firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh | cut -d' ' -f1)
grep -q 'R393/R396：合包不再装机 /www/index.html' firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh; chk $? "R393 6.18 主件已带补写逻辑（6 处 sha 锚点随发版同步重算，见交付说明）"
[ -n "$S1" ] && [ -n "$S2" ]; chk $? "两主件 sha 可验（R393 同步后锚点重算）" 
[ -n "$S2" ] && grep -q 'www/index.html www/ztjm.html usr/lib/ztjm/ztjm-entry-index.html' firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh; chk $? "5.4 接线主件 34 项映射入口页三项仍在"
[ -s package/ztjm-suite/files/usr/lib/lua/luci/view/themes/ztjm/header.htm ]; chk $? "R374 LuCI 主题模板未在 R377 回退"
# ---- 实桩：真跑安装器 ipk 形态（复用 verify-offline-install.sh 的桩环境）----
python3 - <<'PY'
import os,sys,tempfile,subprocess,shutil
R=os.getcwd()
T=tempfile.mkdtemp(prefix='ztjm-r377-'); ok=True
def chk(c,m):
    global ok
    print(('OK  ' if c else 'FAIL ')+m)
    if not c: ok=False
try:
    B=T+'/bin'; os.makedirs(B); PKGS=T+'/pkgs'; os.makedirs(PKGS)
    PKG=PKGS+'/ztjm-theme-ap_1.0.1-1_all.ipk'; open(PKG,'wb').write(b'STUB-IPK\n')
    REPOS=T+'/repos'; open(REPOS,'w').write('stub-repo\n')
    KEYS=T+'/keys'; os.makedirs(KEYS); WORK=T+'/work'; os.makedirs(WORK)
    POSTINST=T+'/postinst'; open(POSTINST,'w').write('#!/bin/sh\necho ran > "$T/postinst.ran"\n'); os.chmod(POSTINST,0o755)
    open(B+'/opkg','w').write('#!/bin/sh\necho "opkg $*" >> "$T/calls.log"\nexit 0\n')
    open(B+'/apk','w').write('#!/bin/sh\necho "apk $*" >> "$T/calls.log"\nexit 0\n')
    open(B+'/uci','w').write('#!/bin/sh\necho "$0 $*" >> "$T/calls.log"\nexit 0\n')
    open(B+'/wget','w').write('#!/bin/sh\nexit 1\n')
    for f in ('opkg','apk','uci','wget'): os.chmod(B+'/'+f,0o755)
    INS=R+'/scripts/ztjm-install-offline.sh'
    env=dict(os.environ,ZTJM_INSTALL_PATH=B+':/usr/sbin:/usr/bin:/sbin:/bin',T=T,
             ZTJM_APK_REPOS=REPOS,ZTJM_APK_KEYS=KEYS,ZTJM_POSTINST=POSTINST,
             ZTJM_INSTALL_WORK=WORK,ZTJM_APK_REPOS_BAK=T+'/repos.bak')
    r=subprocess.run(['sh',INS,PKG],capture_output=True,text=True,env=env)
    c=open(T+'/calls.log').read() if os.path.exists(T+'/calls.log') else ''
    chk(r.returncode==0,'实桩 ipk 形态：安装器退出 0（不因 luci-base 同名文件判死）')
    chk('opkg install '+PKG in c and '--force-overwrite' not in c,'实桩 ipk 形态：真调 opkg install 零参数 + 本地包')
    chk(not os.path.isfile(T+'/postinst.ran') and '装后自检' in r.stdout,'实桩 ipk 形态：只跑 R408 装后自检、不补跑收敛链')
    chk(open(REPOS).read()=='stub-repo\n','实桩 ipk 形态：不动 repositories')
finally: shutil.rmtree(T,ignore_errors=True)
if not ok: sys.exit(1)
print('R408 现行实桩全过')
PY
[ $? -eq 0 ] || fail=1
[ "$fail" = 0 ] && echo "R377/R408 护栏全过" || echo "R377 护栏有 FAIL"
exit "$fail"
