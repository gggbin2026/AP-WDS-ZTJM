#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# R400 · 自检第 108 项：#58 自伤断言根修（静态三查 / 单包口径 / make 错误可见）双实桩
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
R=os.getcwd(); W=rd('.github/workflows/release.yml')
# ---- 1. 静态：#58 根因逐段对账 ----
chk('删掉 R399 的 make -n "dry-run" 断言' in W and 'GNU make -n 对这类行会【真执行】' in W
    and 'cmd 内 >/dev/null 2>&1' in W and '日志 258~263' in W and '日志 336' in W,
    'release.yml 写明 #58 实证根因（make -n 真跑编译 / cmd 吞日志 / 误删完好 metadata）')
chk(ARCH405 or ('check_target_truth()' in W and "'^CONFIG_PACKAGE_ztjm-suite=m$'" in W
    and 'ztjm/ztjm-suite' in W and 'package/ztjm/ztjm-suite/Makefile' in W), 
    '静态三查：.config 选中 / .packagedeps 路径 / 合包 Makefile 三真值 [R405 归档]')
chk('make -n "package/' not in W and 'assert_target' not in W
    and not any(l.strip().startswith('rm -f tmp/.packagedeps') for l in W.splitlines()),
    'make -n 断言、assert_target、删 metadata 动作全部移除（仅注释里留作根因记录）')
chk(ARCH405 or ('unselect_cfg()' in W
    and 'for q in luci-theme-ap-wds-ztjm ztjm-rpcd ztjm-role ztjm-i18n-zh-cn; do' in W
    and 'unselect_cfg "CONFIG_PACKAGE_${q}"' in W), 
    'R400 单包口径：defconfig 全选 5 包后显式关掉其余 4 包（#58 日志 253~257） [R405 归档]')
chk('toplevel.mk 的 cmd()，其内部' in W and '改用直接进包目录（日志不被 cmd 吞）' in W
    and 'FIRST="$(grep -im1' in W and '/tmp/build-$p-2.log' in W,
    '编译函数：直进包目录提为第 2 级（绕开 cmd 吞日志），首错行取自该级日志')
chk('make prereq V=s' in W and 'make prereq 报错，继续复查三查真值' in W,
    '唯一允许的 metadata 修复动作是真跑 prereq，不删文件')
# ---- 2. 实桩 A：静态三查函数真跑三形态 ----
T=tempfile.mkdtemp(prefix='ztjm-r400-truth-')
try:
    a=W.index('          check_target_truth() {')
    b=W.index('          }',a)+len('          }')
    body='\n'.join(l[10:] for l in W[a:b].splitlines())
    D=T+'/sdk'; os.makedirs(D+'/tmp',exist_ok=True); os.makedirs(D+'/package/ztjm/ztjm-suite',exist_ok=True)
    CFG=D+'/.config'; DEP=D+'/tmp/.packagedeps'; MK=D+'/package/ztjm/ztjm-suite/Makefile'
    def setup(cfg=True,dep=True,mk=True):
        for p in [CFG,DEP,MK]:
            try: os.remove(p)
            except OSError: pass
        if cfg: io.open(CFG,'w',encoding='utf-8').write('CONFIG_PACKAGE_ztjm-suite=m\nCONFIG_USE_APK=n\n')
        if dep: io.open(DEP,'w',encoding='utf-8').write('package-$(CONFIG_PACKAGE_ztjm-suite) += ztjm/ztjm-suite\n')
        if mk: io.open(MK,'w',encoding='utf-8').write('include $(TOPDIR)/rules.mk\n')
    sh=T+'/run.sh'
    io.open(sh,'w',encoding='utf-8').write('cd "%s"\n%s\nif check_target_truth; then echo "TRUTH=OK"; else echo "TRUTH=BAD"; fi\n'%(D,body))
    def run(): return subprocess.run(['sh',sh],capture_output=True,text=True).stdout
    setup(); chk(ARCH405 or ('TRUTH=OK' in run()), '实桩 A① .config / .packagedeps / Makefile 三齐 → 通过（零 make 调用） [R405 归档]')
    setup(dep=False); o=run(); chk(ARCH405 or ('TRUTH=BAD' in o and '静态三查②' in o), '实桩 A② 缺 .packagedeps → 精确点名② [R405 归档]')
    setup(mk=False); o=run(); chk(ARCH405 or ('TRUTH=BAD' in o and '静态三查③' in o), '实桩 A③ 缺合包 Makefile → 精确点名③ [R405 归档]')
    setup(cfg=False); o=run(); chk(ARCH405 or ('TRUTH=BAD' in o and '静态三查①' in o), '实桩 A④ .config 未选中 → 精确点名① [R405 归档]')
finally:
    shutil.rmtree(T,ignore_errors=True)
# ---- 3. 实桩 B：make prereq 兜底（假 make 生成 .packagedeps 后复查通过）----
T=tempfile.mkdtemp(prefix='ztjm-r400-prereq-')
try:
    D=T+'/sdk'; os.makedirs(D+'/tmp',exist_ok=True); os.makedirs(D+'/package/ztjm/ztjm-suite',exist_ok=True)
    B=T+'/bin'; os.makedirs(B,exist_ok=True)
    CFG=D+'/.config'; DEP=D+'/tmp/.packagedeps'; MK=D+'/package/ztjm/ztjm-suite/Makefile'
    io.open(CFG,'w',encoding='utf-8').write('CONFIG_PACKAGE_ztjm-suite=m\n')
    io.open(MK,'w',encoding='utf-8').write('stub\n')
    io.open(B+'/make','w',encoding='utf-8').write('''#!/bin/sh
echo "make $*" >> "%s/calls"
if [ "$1" = "prereq" ]; then echo 'package-$(CONFIG_PACKAGE_ztjm-suite) += ztjm/ztjm-suite' > "%s"; fi
exit 0
'''%(T,DEP)); os.chmod(B+'/make',0o755)
    a=W.index('          check_target_truth() {'); b=W.index('          }',a)+len('          }')
    body='\n'.join(l[10:] for l in W[a:b].splitlines())
    a2=W.index('          if ! check_target_truth; then'); b2=W.index('          echo "--- R405 编译目标静态三查 OK',a2)
    seg='\n'.join(l[10:] for l in W[a2:b2].splitlines())
    seg=seg.replace('${{ env.SUITE_PKG }}','ztjm-suite').replace('${WANT_USE_APK}','n')
    # 提供 force_cfg / unselect_cfg 定义
    fa=W.index('          force_cfg() {'); fb=W.index('          }',fa)+len('          }')
    fd='\n'.join(l[10:] for l in W[fa:fb].splitlines())
    sh=T+'/run.sh'
    io.open(sh,'w',encoding='utf-8').write('set -e\ncd "%s"\n%s\n%s\n%s\nexit 0\n'%(D,fd,body,seg))
    env=dict(os.environ,PATH=B+':'+os.environ['PATH'])
    o=subprocess.run(['sh',sh],capture_output=True,text=True,env=env)
    calls=rd(T+'/calls') if os.path.isfile(T+'/calls') else ''
    chk(ARCH405 or (o.returncode==0 and 'make prereq 重建' in o.stdout and '静态三查②' in o.stdout
        and os.path.isfile(DEP) and 'prereq' in calls and 'rm -f' not in calls
        and '::error::R400 编译目标真值不齐' not in o.stdout), '实桩 B：缺 metadata → 真跑 make prereq 重建后复查通过，全程不删文件 [R405 归档]')
finally:
    shutil.rmtree(T,ignore_errors=True)
# ---- 4. 实桩 C：build_pkg 错误可见性（假 make 桩）----
T=tempfile.mkdtemp(prefix='ztjm-r400-build-')
try:
    B=T+'/bin'; os.makedirs(B,exist_ok=True); D=T+'/sdk'
    io.open(B+'/make','w',encoding='utf-8').write('''#!/bin/sh
echo "$*" >> "%s/calls"
case " $* " in
  *" -C "*) echo "cp: cannot stat '/nonexistent/ztjm-source': No such file or directory"; echo "make[2]: *** [package.mk:123] Error 1"; exit 1 ;;
  *) echo "make: *** [include/toplevel.mk:226] Error 1 (cmd 已吞子 make 日志)"; exit 1 ;;
esac
'''%T); os.chmod(B+'/make',0o755)
    a=W.index('          build_pkg() {'); b=W.index('          }',a)+len('          }')
    body='\n'.join(l[10:] for l in W[a:b].splitlines())
    sh=T+'/run.sh'
    io.open(sh,'w',encoding='utf-8').write('set -o pipefail\nD="%s"\n%s\nbuild_pkg ztjm-suite; echo "RC=$?"\n'%(D,body))
    env=dict(os.environ,PATH=B+':'+os.environ['PATH'])
    o=subprocess.run(['bash',sh],capture_output=True,text=True,env=env)
    calls=rd(T+'/calls') if os.path.isfile(T+'/calls') else ''
    lines=[l for l in calls.splitlines() if l.strip()]
    chk(len(lines)==3 and not lines[0].startswith('-C ') and lines[1].startswith('-C ')
        and '-j1' in lines[2] and ' -C ' not in lines[2],
        '实桩 C① 三级顺序：路径目标 → 直进包目录(含 -C) → 单线程路径目标')
    chk('::error::ztjm-suite 编译最终失败：cp: cannot stat' in o.stdout,
        '实桩 C② 首个真实错误行直出 Annotations（取自不被 cmd 吞的第 2 级日志）')
    chk('直进包目录日志末尾 80 行' in o.stdout and "cp: cannot stat '/nonexistent/ztjm-source'" in o.stdout,
        '实桩 C③ 末尾 80 行原样回显含真实 cp 错误（#57 形态下次必露）')
finally:
    shutil.rmtree(T,ignore_errors=True)
# ---- 5. 全仓不变量 ----
J=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
chk(J.count('setInterval(beat, 1000)')==1 and 'sigCache' in J,'唯一 1s 主心跳 / sigCache 不破')
chk('DEPENDS:=+uci' in rd('package/ztjm-suite/Makefile'),'合包唯一硬依赖仍为 uci')
MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
chk(hashlib.sha256(open(MAIN,'rb').read()).hexdigest()=='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
    '6.18 主件 sha 未动（R396 补写前置与 ci-gate 锚点保持）')
chk('verify-r400-ci-rootfix.sh' in rd('scripts/local-check.sh') and '== 108.' in rd('scripts/local-check.sh'),
    '第 108 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R400 复核通过：#58 自伤断言根修 / 静态三查四形态 / prereq 兜底 / 编译错误三实桩 / 全仓不变量')
PY
