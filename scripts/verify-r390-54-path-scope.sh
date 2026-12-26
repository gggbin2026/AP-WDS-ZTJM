#!/bin/sh
# R390 · 自检第 98 项：5.4 仓路径归属防回潮
#   用户指出"5.4 没有 nwrt/ 目录"；核 R349 第 61 项真值 + 现行文档无错误归属串
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,re,sys,glob
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
RM=rd('firmware-integration/README.md'); G61=rd('scripts/verify-integration-paths.sh')
MAIN=rd('README.md'); LG=rd('修改日志.md'); GEN=rd('scripts/gen-release-notes.sh')
LIST=rd('firmware-integration/最新配置与设置清单-R386.md'); LC=rd('scripts/local-check.sh')
# ---- 1. R349 第 61 项真值在位 ----
m=re.search(r'P54=set\((.*?)\)\n',G61,re.S)
chk(bool(m) and "not any(p.startswith('nwrt/') for p in P54)" in G61,
    '第 61 项护栏固化 5.4 线上 CHECKSUMS 路径集合，且硬断言 P54 无任何 nwrt/ 路径')
chk(all(k in G61 for k in ("not any(x.startswith('5.4/') for x in ALLOWED)",'5.4 仓零脚本覆盖','防回归：以后再按 5.4/nwrt/scripts/ci/ 旧位置出补丁')),
    '第 61 项：接线补丁 5 行无 5.4/ 路径 / 零脚本覆盖 / 防旧位置回归 三条都在')
chk('== 61.' in LC and 'verify-integration-paths.sh' in LC,'第 61 项仍挂在 local-check')
# ---- 2. README R349 段：现行树与归档用途 ----
chk('**没有 `nwrt/` 目录**' in RM and '零脚本覆盖' in RM and '仅作**仓内装配树实桩/历史归档**保留，不进接线补丁、不覆盖任何固件仓' in RM,
    '接线 README 写明 5.4 现行树无 nwrt/、零覆盖、归档副本不进补丁')
chk('sh "$GITHUB_WORKSPACE/tools/fetch-ztjm-clean.sh"' in RM and 'tools/fetch-ztjm-clean.sh' in RM,
    '现行接入点 = build.yml 第 125 行 tools/fetch-ztjm-clean.sh（5.4 仓自维护）')
chk('cp /tmp/ztjm-fi/6.18/nwrt/scripts/ci/ztjm-install-suite.sh  nwrt/scripts/ci/ztjm-install-suite.sh' in RM
    and 'sh nwrt/scripts/ci-gate.sh' in RM and 'xargs -0 sha256sum' in RM,
    '唯一同步主件命令归 6.18（主件 + 转发版 + ci-gate 锚点 + CHECKSUMS 重算）')
# ---- 3. 现行文档不得再出现错误归属串 ----
BAD=['5.4 仓需同步','5.4 仓同步包内','两仓各同步自己那份 1 个文件','两仓各同步 1 个主件脚本','两仓各同步自己仓里','**5.4 仓需同步这 1 个文件**']
CTX=('勘误','是错的','错在哪','回潮','错上加错','根本没')
for name,t in [('README 主页',MAIN),('修改日志现行要点/R390 节',LG[:16000]),('发版说明生成器',GEN),('最新清单 R390 附表',LIST)]:
    badlines=[(i,l) for i,l in enumerate(t.splitlines(),1)
              if any(x in l for x in BAD) and not any(c in l for c in CTX)]
    chk(not badlines,'%s 无"5.4 仓同步 nwrt 主件"错误归属（勘误语境引用除外）%s'%(name,[i for i,_ in badlines]))
# 例外：R390 勘误节本身要引用错误串做说明，只查现行要点区 + 主页 + 发版说明 + 清单
chk('R390 路径归属勘误' in LIST and '无 `nwrt/` 目录' in LIST and '5.4 仓零脚本覆盖' in LIST,
    '最新清单 R390 附表写明现行树/零覆盖/旧快照易混淆点')
chk('## 🟢 R390 本轮勘误' in MAIN and '唯一需要同步主件的是 6.18 仓' in MAIN,
    '主页 R390 勘误介绍在位且归属正确')
# ---- 4. 归档副本与红线快照不变量 ----
A='firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh'
M=rd(A)
chk(all(k in M for k in ("grep -qF 'TARGET=index.html'",'R389 对齐 R348')),
    '5.4 归档副本仍为 R389 对齐版（仅仓内实桩，不覆盖固件仓）')
chk('verify-r390-54-path-scope.sh' in LC and '== 98.' in LC,'第 98 项已挂 local-check')
E2E=rd('scripts/verify-r389-two-repo-e2e.py')
chk('R390 勘误' in E2E and '不进接线补丁、不覆盖任何固件仓' in E2E and '5.4 归档实桩已对齐' in E2E,
    '第 97 项同构实桩脚本文案已勘误：5.4 副本仅仓内实桩，真实主件只有 6.18')
# 红线快照 13 个 nwrt 文件是历史存档，未改
snap=[]
for dp,_,fn in os.walk('resources-5.4/firmware-config'):
    for f in fn:
        q=os.path.join(dp,f)
        if '/nwrt/' in q: snap.append(q)
chk(len(snap)==13,'resources-5.4/firmware-config/nwrt/ %d 文件为 R188 旧仓红线快照（含隐藏 .config，非现行树；逐字节未改由第 61 项保证）'%len(snap))
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R390 复核通过：第 61 项真值 / 5.4 现行树无 nwrt/ / 零脚本覆盖 / 唯一同步主件归 6.18 / 现行文档无错误归属串 / 归档用途标注 / 防回潮在位')
PY
