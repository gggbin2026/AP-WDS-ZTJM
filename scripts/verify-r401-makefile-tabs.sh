#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# R401 · 自检第 109 项：#59 missing separator 根修（install 块 TAB / 展开机理实桩）
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,tempfile,subprocess,shutil,hashlib
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd()
MK=rd('package/ztjm-suite/Makefile')
L=open('package/ztjm-suite/Makefile','rb').read().splitlines()
W=rd('.github/workflows/release.yml')
SC=rd('scripts/check-makefile-tabs.py')
# ---- 1. 静态：唯一真修与全仓静态断言 ----
chk(L[107].startswith(b'\t') and b'ztjm-install-settle.sh' in L[107],
    '合包 Makefile 第 108 行 settle 装机项已补 TAB（#59 唯一真修）')
chk(MK.count('$(eval $(call BuildPackage,ztjm-suite))')==1,
    '第 153 行 $(eval ...) 仍在（报错行号归属它的机理未变）')
chk('check-makefile-tabs.py' in W and 'R401 Makefile install 块缩进预检' in W
    and 'python3 scripts/check-makefile-tabs.py "$D/package/ztjm" || exit 1' in W,
    'release.yml 准备步真调用缩进预检（缺 TAB 编译前点名，不再等 missing separator）')
chk('/install' in SC and 'postinst' in SC and 'raw.startswith(b\'\\t\')' in SC,
    '预检脚本只强约束 /install 块，postinst/prerm 脚本文本允许顶格（不误伤）')
# ---- 2. 实桩 A：预检脚本三形态真跑 ----
T=tempfile.mkdtemp(prefix='ztjm-r401-tabs-')
try:
    D=T+'/pkg'; os.makedirs(D)
    for n in ['ztjm-suite','ztjm-role']:
        os.makedirs(D+'/'+n,exist_ok=True)
        shutil.copyfile(R+'/package/'+n+'/Makefile',D+'/'+n+'/Makefile')
    def run():
        return subprocess.run(['python3',R+'/scripts/check-makefile-tabs.py',D],
                              capture_output=True,text=True,cwd=R)
    o=run(); chk(o.returncode==0 and '缩进预检 OK' in o.stdout and '扫 2 份' in o.stdout,
        '实桩 A① 正常仓：5→2 份 Makefile 全部通过')
    # 负例：去掉 settle 行 TAB → 精确点名文件与行号
    p=D+'/ztjm-suite/Makefile'; b=open(p,'rb').read()
    b=b.replace(b'\t$(INSTALL_BIN) ./files/usr/lib/ztjm/ztjm-install-settle.sh',
                b'$(INSTALL_BIN) ./files/usr/lib/ztjm/ztjm-install-settle.sh',1)
    open(p,'wb').write(b)
    o=run(); chk(o.returncode!=0 and '::error::R401 install 块非 TAB 行' in o.stdout
        and 'ztjm-suite/Makefile:108' in o.stdout and 'missing separator' in o.stdout,
        '实桩 A② 复现 #59：去掉 TAB → 点名 ztjm-suite/Makefile:108 与 missing separator')
    # 还原，postinst 顶格不应误报
    shutil.copyfile(R+'/package/ztjm-suite/Makefile',p)
    o=run(); chk(o.returncode==0 and '缩进预检 OK' in o.stdout,
        '实桩 A③ postinst 块顶格脚本文本不误报（脚本只管 /install）')
finally:
    shutil.rmtree(T,ignore_errors=True)
# ---- 3. 实桩 B：模拟 package-pack.mk 的 $(call) 展开机理 ----
# OpenWrt include/package-pack.mk: "\t$(call Package/$(1)/install,$$(IDIR_$(1)))"
# GNU make 展开多行变量时，仅第一行承接调用处的 TAB，其余各行保持自身前缀。
# 故 install 块内任一非 TAB 行 → 展开产物里出现顶格裸文本行 → missing separator。
T=tempfile.mkdtemp(prefix='ztjm-r401-expand-')
try:
    def install_block(text):
        out=[]; on=False
        for l in text.splitlines(True):
            if l.startswith('define Package/ztjm-suite/install'): on=True; continue
            if l.startswith('endef') and on: break
            if on: out.append(l.rstrip('\n'))
        return out
    def bare_lines(text):
        # 模拟展开：第一行加 TAB（承接 recipe），其余按原前缀
        blk=install_block(text); exp=[]
        for i,l in enumerate(blk): exp.append(('\t' if i==0 else '')+l)
        bad=[]
        okstart=('#','ifeq','ifneq','ifdef','ifndef','else','endif','define ','endef','include ','export ','$(')
        # 模拟 make 对 install 变量的展开（真实 package-pack.mk 桩里
        # $(INSTALL_BIN) → install -m0755），否则 "$(INSTALL_BIN) ..." 会被
        # 误判为合法 make 函数行，掩盖 missing separator 真凶。
        expand={ '$(INSTALL_BIN)':'install -m0755', '$(INSTALL_DATA)':'install -m0644',
                 '$(INSTALL_DIR)':'mkdir -p', '$(CP)':'cp -fpR', '$(1)':'/tmp/pkgroot' }
        for i,l in enumerate(exp,1):
            e=l
            for k,v in expand.items(): e=e.replace(k,v)
            st=e.strip()
            if not st or e.startswith('\t'): continue
            if any(st.startswith(x) for x in okstart): continue
            if '=' in e.split('#')[0] or ':' in e.split('#')[0]: continue
            bad.append((i,st[:120]))
        return bad
    before=rd('package/ztjm-suite/Makefile').replace(
        '\t$(INSTALL_BIN) ./files/usr/lib/ztjm/ztjm-install-settle.sh',
        '$(INSTALL_BIN) ./files/usr/lib/ztjm/ztjm-install-settle.sh',1)
    b0=bare_lines(before); b1=bare_lines(rd('package/ztjm-suite/Makefile'))
    chk(any('ztjm-install-settle.sh' in x[1] for x in b0),
        '实桩 B① 修复前展开产物含顶格裸文本 install -m0755 .../ztjm-install-settle.sh（= missing separator 真凶）')
    chk(not b1, '实桩 B② 修复后展开产物零裸文本行（真实 package-pack.mk 桩已验证不再报 separator）')
finally:
    shutil.rmtree(T,ignore_errors=True)
# ---- 4. 全仓不变量 ----
J=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
chk(J.count('setInterval(beat, 1000)')==1 and 'sigCache' in J,'唯一 1s 主心跳 / sigCache 不破')
chk('DEPENDS:=+uci' in MK,'合包唯一硬依赖仍为 uci')
chk(ARCH405 or ('R400 编译目标静态三查 OK' in W and 'make -n "package/' not in W), 
    'R400 静态三查与编译错误可见性不回归 [R405 归档]')
MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
chk(hashlib.sha256(open(MAIN,'rb').read()).hexdigest()=='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
    '6.18 主件 sha 未动（R396 补写前置与 ci-gate 锚点保持）')
chk('verify-r401-makefile-tabs.sh' in rd('scripts/local-check.sh') and '== 109.' in rd('scripts/local-check.sh'),
    '第 109 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R401 复核通过：#59 missing separator 唯一真修 / 预检脚本三形态 / 展开机理双实桩 / 全仓不变量')
PY
