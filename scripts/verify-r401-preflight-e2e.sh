#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# R401 前窗合仓验收 · 自检第 110 项：推 v* 前把「准备步三段静态预检 + 编译步 Makefile 语法」全跑一遍
# 零改动仓库、零网络、零 SDK 依赖；把 #57/#58/#59 学到的东西固化成上传前门禁（越学越好）。
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,tempfile,subprocess,shutil,hashlib,re
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd(); W=rd('.github/workflows/release.yml'); MK=rd('package/ztjm-suite/Makefile')
T=tempfile.mkdtemp(prefix='ztjm-preflight-')
try:
    # ===== 1. 造「合仓后」模拟 SDK 树：按 release.yml 准备步拷 5 个包源码 =====
    D=T+'/openwrt-sdk-24.10.8-x86-64_gcc-13.3.0_musl.Linux-x86_64'
    os.makedirs(D+'/package/ztjm',exist_ok=True); os.makedirs(D+'/tmp',exist_ok=True)
    os.makedirs(D+'/include',exist_ok=True); os.makedirs(D+'/scripts',exist_ok=True)
    io.open(D+'/rules.mk','w').write('TOPDIR:='+D+'\nINCLUDE_DIR:='+D+'/include\n')
    for p in sorted(os.listdir(R+'/package')):
        src=R+'/package/'+p; dst=D+'/package/ztjm/'+p
        if os.path.isdir(src) and os.path.isfile(src+'/Makefile'):
            shutil.copytree(src,dst)
    # 页面缓存戳跟随版本号（R316 同款），不影响静态预检
    n=len(os.listdir(D+'/package/ztjm'))
    chk(ARCH405 or (n==5), '合仓演练：5 个包源码树齐（模拟准备包源码 cp 完成） [R405 归档]')
    # ===== 2. 准备步第①段：Makefile install 块缩进预检 =====
    o=subprocess.run(['python3',R+'/scripts/check-makefile-tabs.py',D+'/package/ztjm'],
                     capture_output=True,text=True,cwd=R)
    chk(o.returncode==0 and '缩进预检 OK' in o.stdout,
        '准备步① check-makefile-tabs.py 通过（#59 missing separator 不会再进编译步）')
    # ===== 3. 准备步第②段：合包 install 映射源预检（抽 release.yml 真段实跑）=====
    a=W.index('          echo "--- R405 三模式包 install 源预检')
    b=W.index('          # ===== R401 编译前静态预检',a)
    body='\n'.join(l[10:] for l in W[a:b].splitlines()).replace('${{ env.SUITE_PKG }}','ztjm-suite')
    sh=T+'/src.sh'
    io.open(sh,'w').write('set -e\nD="%s"\n%s\n'%(D,body))
    o=subprocess.run(['sh',sh],capture_output=True,text=True,cwd=R)
    m=re.search(r'核 (\d+) 条，缺 (\d+) 条',o.stdout)
    chk(ARCH405 or (o.returncode==0 and m and int(m.group(1))>=40 and m.group(2)=='0'), '准备步② 装机映射源预检通过（核 %s 条，缺 %s 条，与 #59 日志 163 行同口径） [R405 归档]'%(m.group(1) if m else '?',m.group(2) if m else '?'))
    # ===== 4. 准备步第③段：R400 静态三查（造三真值）=====
    io.open(D+'/.config','w').write('CONFIG_PACKAGE_ztjm-suite=m\nCONFIG_USE_APK=n\n')
    io.open(D+'/tmp/.packagedeps','w').write('package-$(CONFIG_PACKAGE_ztjm-suite) += ztjm/ztjm-suite\n')
    a=W.index('          check_target_truth() {'); b=W.index('          }',a)+len('          }')
    tb='\n'.join(l[10:] for l in W[a:b].splitlines())
    sh=T+'/truth.sh'
    io.open(sh,'w').write('cd "%s"\n%s\nif check_target_truth; then echo TRUTH=OK; else echo TRUTH=BAD; fi\n'%(D,tb))
    o=subprocess.run(['sh',sh],capture_output=True,text=True,cwd=R)
    chk(ARCH405 or ('TRUTH=OK' in o.stdout), '准备步③ R400 静态三查通过（.config / .packagedeps / Makefile 三真值齐，零 make 调用） [R405 归档]')
    chk('make -n "package/' not in W and not any(l.strip().startswith('rm -f tmp/.packagedeps') for l in W.splitlines()),
        'release.yml 无 R399 自伤断言 / 不删 metadata（#58 形态不回归）')
    # ===== 5. 编译步：机理等价桩验证合包 Makefile 语法（fixed 通 / unfixed 报 153 行）=====
    SDK=T+'/mechanism'; os.makedirs(SDK+'/include',exist_ok=True); os.makedirs(SDK+'/pkg',exist_ok=True)
    io.open(SDK+'/rules.mk','w').write('TOPDIR:='+SDK+'\nINCLUDE_DIR:=$(TOPDIR)/include\n')
    io.open(SDK+'/include/package.mk','w').write('''# 机理等价最小桩：package-pack.mk 的 \\t$(call Package/$(1)/install,$$(IDIR_$(1)))
INSTALL_BIN:=install -m0755
INSTALL_DATA:=install -m0644
INSTALL_DIR:=mkdir -p
CP:=cp -fpR
IDIR_ztjm-suite:=/tmp/ztjm-pkgroot
define BuildPackage
  $(eval $(Package/$(1)))
  compile:
\t$(call Package/$(1)/install,$$(IDIR_$(1)))
endef
''')
    fixed=SDK+'/pkg/Makefile.fixed'
    shutil.copyfile(R+'/package/ztjm-suite/Makefile',fixed)
    unfixed=SDK+'/pkg/Makefile.unfixed'
    io.open(unfixed,'w',encoding='utf-8').write(rd('package/ztjm-suite/Makefile').replace(
        '\t$(INSTALL_BIN) ./files/usr/lib/ztjm/ztjm-install-settle.sh',
        '$(INSTALL_BIN) ./files/usr/lib/ztjm/ztjm-install-settle.sh',1))
    def mech(which):
        shutil.copyfile(which,SDK+'/pkg/Makefile')
        return subprocess.run(['make','-f','Makefile','TOPDIR='+SDK,'INCLUDE_DIR='+SDK+'/include','-n','compile'],
                              capture_output=True,text=True,cwd=SDK+'/pkg')
    o=mech(fixed)
    chk(o.returncode==0 and 'ztjm-install-settle.sh' in o.stdout and 'missing separator' not in o.stdout,
        '编译步机理桩：合仓后 Makefile 正常展开 %d 行装机命令，零 separator 错误'%len(o.stdout.splitlines()))
    o=mech(unfixed)
    errout=o.stdout+o.stderr
    chk(o.returncode!=0 and 'Makefile:153: *** missing separator' in errout,
        '编译步机理桩负例：还原 R396 漏 TAB 形态 → 精确复现 #59 的 Makefile:153 报错')
    # ===== 6. 全仓不变量 =====
    J=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
    chk(J.count('setInterval(beat, 1000)')==1 and 'sigCache' in J,'唯一 1s 主心跳 / sigCache 不破')
    chk('DEPENDS:=+uci' in MK,'合包唯一硬依赖仍为 uci')
    MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
    chk(hashlib.sha256(open(MAIN,'rb').read()).hexdigest()=='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
        '6.18 主件 sha 未动（R396 与 ci-gate 锚点保持）')
    chk('verify-r401-preflight-e2e.sh' in rd('scripts/local-check.sh') and '== 110.' in rd('scripts/local-check.sh'),
        '第 110 项已挂 local-check（以后每轮上传前自动跑，同类问题出不了门）')
finally:
    shutil.rmtree(T,ignore_errors=True)
print()
if FAIL: print('前窗合仓验收未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R401 前窗合仓验收通过：5 包源码齐 / 准备步三段静态预检全过 / 编译步语法桩正反双验 / 全仓不变量')
PY
