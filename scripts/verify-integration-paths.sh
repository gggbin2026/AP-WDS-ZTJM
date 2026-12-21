#!/bin/sh
# ============================================================
# R349 · 自检第 61 项：两固件仓接线补丁路径硬护栏
#   ① 线上两仓 CHECKSUMS.sha256 实读固化的路径真值（5.4 已推倒重建 / 6.18 未变）
#   ② 接线补丁文件清单以 firmware-integration/README.md「唯一真值」段为准
#   ③ 包内每个脚本去顶层仓前缀后必须命中对应仓线上路径；5.4 侧零脚本覆盖
#   ④ 6.18 主件 = 主题仓 R348 现行版；ci-gate 6 处 sha 锚点与 CHECKSUMS 同步命令在案
#   ⑤ 防回归：以后再按 5.4/nwrt/scripts/ci/ 旧位置出补丁，自检当场判红
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,hashlib,subprocess
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r348'
# 线上 CHECKSUMS.sha256 实读固化（2026-12-21，5.4@main / 6.18@h3c-magic 214d05a）
P54=set(['.github/workflows/build.yml', 'assets/boards/cmcc_mr3000d-ci/5.4-line/IPQ5018/hw1.0/board-2.bin', 'assets/boards/cmcc_mr3000d-ci/5.4-line/QCN6122/hw1.0/board-2.bin', 'assets/boards/cmcc_mr3000d-ci/5.4-line/README.md', 'assets/boards/cmcc_rax3000q/5.4-line/IPQ5018/hw1.0/board-2.bin', 'assets/boards/cmcc_rax3000q/5.4-line/QCN6122/hw1.0/board-2.bin', 'assets/boards/cmcc_rax3000q/5.4-line/README.md', 'assets/boards/cucc_vs010/5.4-line/cucc_vs010-VS010实机满格档-5.4.164专用/IPQ5018/hw1.0/board-2.bin', 'assets/boards/cucc_vs010/5.4-line/cucc_vs010-VS010实机满格档-5.4.164专用/IPQ5018/hw1.0/board-2.bin.meta', 'assets/boards/cucc_vs010/5.4-line/cucc_vs010-VS010实机满格档-5.4.164专用/QCN6122/hw1.0/board-2.bin', 'assets/boards/cucc_vs010/5.4-line/cucc_vs010-VS010实机满格档-5.4.164专用/QCN6122/hw1.0/board-2.bin.meta', 'assets/boards/cucc_vs010/5.4-line/cucc_vs010-VS010实机满格档-5.4.164专用/README.md', 'assets/boards/cucc_vs010/5.4-line/cucc_vs010-VS010实机满格档-5.4.164专用/check-verified-bdf.py', 'assets/boards/cucc_vs010/5.4-line/cucc_vs010-VS010实机满格档-5.4.164专用/档位对照表.md', 'assets/dl/MANIFEST.sha256', 'assets/dl/README.md', 'assets/dl/backports-20210222-5.4-qsdk-11.5.0.5.tar.xz', 'assets/dts/ipq5000-mr3000d-ci.dts', 'assets/dts/ipq5000-rax3000q.dts', 'assets/dts/ipq5000-vs010.dts', 'assets/dts/optional/README.md', 'assets/dts/optional/ipq5000-mr3000d-ci-oem.dts', 'config/.config.3000d-ci', 'config/.config.rax3000q', 'config/.config.vs010', 'tools/apply-led-dts-mode.py', 'tools/check-no-protocols.py', 'tools/check-theme-r322-align.sh', 'tools/ensure-deps.sh', 'tools/ensure-fullspeed.sh', 'tools/fetch-ztjm-clean.sh', 'tools/make-download-page.py', 'tools/minimal-defaults.sh', 'tools/pin-backports-offline.py', 'tools/rename-uboot-sys.sh', 'tools/slim-config.sh', 'tools/stage-local-board-assets.py', 'tools/stage-vendor-dl.sh', 'tools/strip-upstream-basefiles.py', 'tools/test-download-page.py', 'tools/test-fetch-unpack.py', 'tools/test-local-board-assets.py', 'tools/upstream-first.py'])
P618=set(['.github/workflows/build.yml', 'ci-gate.sh', 'nwrt/config/ztjm.feed.snippet', 'nwrt/files/etc/config/ztjm', 'nwrt/files/etc/init.d/ztjm-role', 'nwrt/files/etc/uci-defaults/30_ztjm-role', 'nwrt/files/etc/uci-defaults/30_ztjm-rpcd', 'nwrt/files/etc/uci-defaults/31_ztjm-plugin-policy', 'nwrt/files/etc/uci-defaults/32_ztjm-version-adapt', 'nwrt/files/etc/ztjm/i18n/zh-cn.json', 'nwrt/files/etc/ztjm/plugin-policy-6.18.conf', 'nwrt/files/etc/ztjm/version-adapt-matrix.conf', 'nwrt/files/lib/upgrade/keep.d/ztjm', 'nwrt/files/usr/lib/rpcd/acl.d/ztjm.json', 'nwrt/files/usr/lib/ztjm/policy/plugin-policy-6.18.conf', 'nwrt/files/usr/lib/ztjm/ztjm-role.js', 'nwrt/files/usr/libexec/rpcd/ztjm', 'nwrt/files/usr/sbin/ztjm-role', 'nwrt/files/usr/sbin/ztjm-update', 'nwrt/files/usr/share/luci/menu.d/ztjm-role.json', 'nwrt/files/usr/share/luci/menu.d/ztjm-zh-cn.json', 'nwrt/files/www/cgi-bin/ztjm-data', 'nwrt/files/www/cgi-bin/ztjm-role', 'nwrt/files/www/luci-static/ztjm/css/cascade.css', 'nwrt/files/www/luci-static/ztjm/js/ztjm.js', 'nwrt/files/www/www/cgi-bin/ztjm-data', 'nwrt/files/www/ztjm.html', 'nwrt/files/www/ztjm/admin.htm', 'nwrt/files/www/ztjm/ap.htm', 'nwrt/files/www/ztjm/wds.htm', 'nwrt/scripts/40_ztjm_theme_feed.sh', 'nwrt/scripts/README-覆盖说明.md', 'nwrt/scripts/README.md', 'nwrt/scripts/apply-nand-patch.sh', 'nwrt/scripts/board-check.py', 'nwrt/scripts/board-check.sh', 'nwrt/scripts/board-fallback.sh', 'nwrt/scripts/board-inject.sh', 'nwrt/scripts/board-sync.py', 'nwrt/scripts/check-bdf.py', 'nwrt/scripts/check-luci-controller.py', 'nwrt/scripts/check-principles.py', 'nwrt/scripts/check-upstream-fixes.py', 'nwrt/scripts/check-upstream.sh', 'nwrt/scripts/check-watchdog-residue.py', 'nwrt/scripts/check-workflow-expr-len.py', 'nwrt/scripts/check-workflow-paths.py', 'nwrt/scripts/check-workflow-vars.py', 'nwrt/scripts/ci-gate-㉝-主题链路.snippet.sh', 'nwrt/scripts/ci-gate.sh', 'nwrt/scripts/ci/assemble-config.sh', 'nwrt/scripts/ci/inject-bdf.sh', 'nwrt/scripts/ci/inject-dts.sh', 'nwrt/scripts/ci/inject-led-wifi.sh', 'nwrt/scripts/ci/inject-pinned-upstream.sh', 'nwrt/scripts/ci/inject-rootfs.sh', 'nwrt/scripts/ci/inject-ui-profile.py', 'nwrt/scripts/ci/keep-five.sh', 'nwrt/scripts/ci/led-wifi.hotplug', 'nwrt/scripts/ci/led-wifi.initd', 'nwrt/scripts/ci/make-vendor-dl-manifest.sh', 'nwrt/scripts/ci/nwrt-sync-ztjm-theme.sh', 'nwrt/scripts/ci/stage-vendor-dl.sh', 'nwrt/scripts/ci/verify-rootfs-主题回读.snippet.py', 'nwrt/scripts/ci/verify-rootfs.py', 'nwrt/scripts/ci/verify-runtime-contract.sh', 'nwrt/scripts/ci/ztjm-apk-extract-shim.py', 'nwrt/scripts/ci/ztjm-entry.sh', 'nwrt/scripts/ci/ztjm-fetch-apk.sh', 'nwrt/scripts/ci/ztjm-fetch-by-kernel.sh', 'nwrt/scripts/ci/ztjm-fill-vendor.sh', 'nwrt/scripts/ci/ztjm-install-suite.sh', 'nwrt/scripts/ci/ztjm-prefetch-api.py', 'nwrt/scripts/ci/ztjm-preflight.sh', 'nwrt/scripts/ci/ztjm-theme-contract.sh', 'nwrt/scripts/clean-logs.sh', 'nwrt/scripts/clean-runs.sh', 'nwrt/scripts/cleanup-all.sh', 'nwrt/scripts/compact-repo.sh', 'nwrt/scripts/consolidate-logs.py', 'nwrt/scripts/dts-refs-check.py', 'nwrt/scripts/dts-refs-check.sh', 'nwrt/scripts/health-fix', 'nwrt/scripts/inject-02network.py', 'nwrt/scripts/luacheck.py', 'nwrt/scripts/make-build-meta.py', 'nwrt/scripts/make-download-page.py', 'nwrt/scripts/mock-step12.py', 'nwrt/scripts/oem-stack-check', 'nwrt/scripts/offline-check.sh', 'nwrt/scripts/prepare.sh', 'nwrt/scripts/prune-runs.sh', 'nwrt/scripts/prune-unrelated.sh', 'nwrt/scripts/prune-workflows.sh', 'nwrt/scripts/render-preview.py', 'nwrt/scripts/rescue-release.sh', 'nwrt/scripts/resolve-baseline.sh', 'nwrt/scripts/slim-to-custom-layer.sh', 'nwrt/scripts/sync-files.py', 'nwrt/scripts/sync-upstream.sh', 'nwrt/scripts/test-download-page.py', 'nwrt/scripts/upstream-preflight.sh', 'nwrt/scripts/vendor-upstream.sh', 'nwrt/scripts/verify-bootchain.py', 'nwrt/scripts/verify-inject-once.py', 'nwrt/scripts/verify-rootfs-map.sh', 'nwrt/scripts/wifi-fullspeed', 'nwrt/vendor/ztjm-theme/resources-5.4/KERNEL.txt', 'nwrt/vendor/ztjm-theme/resources-5.4/MANIFEST.json', 'nwrt/vendor/ztjm-theme/resources-5.4/admin.htm', 'nwrt/vendor/ztjm-theme/resources-5.4/ap.htm', 'nwrt/vendor/ztjm-theme/resources-5.4/cascade.css', 'nwrt/vendor/ztjm-theme/resources-5.4/login.htm', 'nwrt/vendor/ztjm-theme/resources-5.4/nwrt-hw.css', 'nwrt/vendor/ztjm-theme/resources-5.4/nwrt-hw.js', 'nwrt/vendor/ztjm-theme/resources-5.4/nwrt-page.css', 'nwrt/vendor/ztjm-theme/resources-5.4/nwrt-page.js', 'nwrt/vendor/ztjm-theme/resources-5.4/wds.htm', 'nwrt/vendor/ztjm-theme/resources-5.4/ztjm.js', 'nwrt/vendor/ztjm-theme/resources-6.18/KERNEL.txt', 'nwrt/vendor/ztjm-theme/resources-6.18/MANIFEST.json', 'nwrt/vendor/ztjm-theme/resources-6.18/ZTJM_TAG', 'nwrt/vendor/ztjm-theme/resources-6.18/admin.ut', 'nwrt/vendor/ztjm-theme/resources-6.18/ap.ut', 'nwrt/vendor/ztjm-theme/resources-6.18/cascade.css', 'nwrt/vendor/ztjm-theme/resources-6.18/login.htm', 'nwrt/vendor/ztjm-theme/resources-6.18/nwrt-hw.css', 'nwrt/vendor/ztjm-theme/resources-6.18/nwrt-hw.js', 'nwrt/vendor/ztjm-theme/resources-6.18/nwrt-page.css', 'nwrt/vendor/ztjm-theme/resources-6.18/nwrt-page.js', 'nwrt/vendor/ztjm-theme/resources-6.18/wds.ut', 'nwrt/vendor/ztjm-theme/resources-6.18/ztjm.js', 'theme-ztjm.fragment'])

RM=rd('firmware-integration/README.md'); LC=rd('scripts/local-check.sh')
# ---- 1. 接线补丁文件清单唯一真值 ----
m=re.search(r'## 接线补丁文件清单（唯一真值 · R349）.*?```text\n(.*?)\n```',RM,re.S)
ALLOWED=[x.strip() for x in m.group(1).splitlines() if x.strip()] if m else []
chk(len(ALLOWED)==5 and len(set(ALLOWED))==5,
    'R349 接线补丁文件清单唯一真值段可解析且恰好 5 行：%s'%ALLOWED)
chk(not any(x.startswith('5.4/') for x in ALLOWED),
    'R349 补丁内无任何 5.4/ 路径（5.4 仓零脚本覆盖，旧 nwrt/scripts/ci 全部撤回）')
chk('仅作**仓内装配树实桩/历史归档**保留，不进接线补丁' in RM,
    'R349 主题仓内 5.4 归档主件标明不进补丁，不再误导覆盖')
# ---- 2. 6.18 侧路径逐条命中线上真值 ----
scripts=[x for x in ALLOWED if x.endswith('.sh')]
chk(len(scripts)==2 and all(x.startswith('6.18/') for x in scripts),
    'R349 补丁内脚本恰好 2 份且都属 6.18：%s'%scripts)
for x in scripts:
    rel=x[len('6.18/'):]
    chk(rel in P618,'R349 包内 %s → 6.18 仓 %s 命中线上 CHECKSUMS 路径真值'%(x,rel))
    src='firmware-integration/'+x
    chk(os.path.isfile(src) and subprocess.run(['sh','-n',src],capture_output=True).returncode==0,
        'R349 包内脚本在主题仓存在且 sh -n 通过：'+src)
# ---- 3. 5.4 仓推倒重建实证：现行位置与禁用位置 ----
chk('.github/workflows/build.yml' in P54 and 'tools/fetch-ztjm-clean.sh' in P54
    and 'config/.config.vs010' in P54,
    'R349 5.4 现行结构实证：.github/workflows/build.yml + tools/fetch-ztjm-clean.sh + config/.config.vs010')
chk(not any(p.startswith('nwrt/') for p in P54),
    'R349 5.4 线上 CHECKSUMS 无任何 nwrt/ 路径（旧补丁 5.4/nwrt/scripts/ci 确实无落点）')
chk('tools/fetch-ztjm-clean.sh' in RM and '零脚本覆盖' in RM and '**没有 `nwrt/` 目录**' in RM,
    'R349 接线 README 写明 5.4 现行接入与零脚本覆盖结论')
# ---- 4. 覆盖命令 / 锚点同步 / CHECKSUMS 重算 ----
chk('cp /tmp/ztjm-fi/6.18/nwrt/scripts/ci/ztjm-install-suite.sh' in RM
    and 'sed -i "s/6debb210c75889092f4514570e0084c2c28a4e98555174106312c30b52dd51ca/$NEW/g"' in RM
    and 'xargs -0 sha256sum' in RM and 'sh nwrt/scripts/ci-gate.sh' in RM,
    'R349 可照抄命令齐：覆盖 6.18 主件 + 同步 ci-gate 6 处 sha 锚点 + 重算 CHECKSUMS + 跑门禁')
# ---- 5. 主件版本真值与待同步状态 ----
MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
chk(h(MAIN)=='9f937a9f197ec1bae97308971c3d4fc3bcebb45865d352b25e1916cd5f70b410',
    'R349 6.18 主件 = 主题仓 R348 A/B/C 现行版（sha 9f937a9f…）')
chk(all(k in RM for k in ['8da5e495','9f937a9f','6debb210','6e82a22c','bbdb0b10']),
    'R349 三版主件 sha / 6 处锚点 / 转发版锚点 / 5.4 fetch 均登记在案（路径对了内容也要同步）')
# ---- 6. 自检接线与不变量 ----
chk('== 61.' in LC and 'verify-integration-paths.sh' in LC,'自检第 61 项调用本复核脚本')
chk(set(os.path.basename(x) for x in glob.glob(R+'/*.md'))
    =={'README.md','修改日志.md','清空重建说明.md','交付包命名约定.md'},
    'R349 根目录仍 4 份文档，唯一日志不变')
bad=[]
for d in ['resources-5.4/firmware-config','resources-6.18/firmware-config']:
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if h(p)!=h(OLD+'/'+d+'/'+rel): bad.append(d+'/'+rel)
chk(not bad,'两仓红线快照逐字节未改')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R349 复核通过：两仓线上路径实读固化 / 5.4 零脚本覆盖 / 6.18 两脚本路径命中 / 主件 R348 现行版 / 锚点同步与 CHECKSUMS 重算命令在案 / 防旧位置回归 全部可复验')
PY
