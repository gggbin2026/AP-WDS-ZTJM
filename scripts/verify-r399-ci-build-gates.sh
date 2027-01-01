#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# R399 · 自检第 107 项：#57 编译失败收口（SDK 完整性 / 装机源 / metadata 目标 / 缓存真值 / 错误可见）
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,glob,tempfile,subprocess,shutil,hashlib,re
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd(); W=rd('.github/workflows/release.yml'); F=rd('scripts/fetch-build-asset.sh')
MK=rd('package/ztjm-suite/Makefile'); E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
# ---- 1. 静态：#57 失败链逐段收口 ----
chk('R399 SDK 完整性预检 OK' in W and 'SDK 解压后缺 rules.mk' in W,
    'SDK 下载步新增完整性预检（坏包当场判红，不再拖到编译步）')
chk(ARCH405 or ('R399 合包 install 源预检' in W and '合包 install 引用源不存在' in W), 
    '准备步逐项核装机映射源，缺源点名（挡 cp cannot stat 类三级全败） [R405 归档]')
chk(ARCH405 or ('A&&B||C&&D||true' in W and '[ -d pkg/ztjm-role ] && [ ! -d' in W), 
    'cp 左结合绑定 bug 拆成独立幂等分支 [R405 归档]')
chk('R399 defconfig 后强制回写选中项与打包器' in W and 'force_cfg' in W,
    'defconfig 后强制回写 CONFIG_PACKAGE_ztjm-suite=m / CONFIG_USE_APK（防 #20 老根因）')
chk(ARCH405 or ('R400 编译目标静态三查 OK' in W and 'check_target_truth' in W
    and 'make -n "package/' not in W and 'assert_target' not in W
    and not any(l.strip().startswith('rm -f tmp/.packagedeps') for l in W.splitlines())), 
    'R400 纯静态三查替代 make -n 自伤断言，绝不删 metadata（#58 根修） [R405 归档]')
chk('首个真实错误行直出 Annotations' in W and 'tail -80' in W
    and 'cmd()，其内部' in W,
    '编译失败首错行直出 Annotations + 末尾 80 行原样回显（下次不用管理员权限猜）')
chk('SHA256SUMS.txt' in F and "src='SHA256SUMS.txt'" in F,
    '自仓缓存认可 Release 已有的 SHA256SUMS.txt 校验真值（不再无谓回退官方 403 源）')
# ---- 2. 实桩 A：defconfig 清掉选中项后 force_cfg 回写 ----
T=tempfile.mkdtemp(prefix='ztjm-r399-cfg-')
try:
    a=W.index('          force_cfg() {')
    b=W.index('          }',a)+len('          }')
    body='\n'.join(l[10:] for l in W[a:b].splitlines())
    body=body.replace('${{ env.SUITE_PKG }}','ztjm-suite').replace('${WANT_USE_APK}','n')
    cfg=T+'/.config'
    io.open(cfg,'w',encoding='utf-8').write('# CONFIG_PACKAGE_ztjm-suite is not set\nCONFIG_USE_APK=y\n')
    sh=T+'/run.sh'
    io.open(sh,'w',encoding='utf-8').write('cd "%s"\n%s\nforce_cfg "CONFIG_PACKAGE_ztjm-suite" "m"\nforce_cfg "CONFIG_USE_APK" "n"\ncat .config\n'%(T,body))
    o=subprocess.run(['sh',sh],capture_output=True,text=True)
    chk('CONFIG_PACKAGE_ztjm-suite=m' in o.stdout and 'CONFIG_USE_APK=n' in o.stdout
        and 'is not set' not in o.stdout,
        '实桩 A：defconfig 洗成 "# ... is not set" 后回写成功（No rule to make target 根修）')
finally:
    shutil.rmtree(T,ignore_errors=True)
# ---- 3. 实桩 B：SHA256SUMS.txt 作为缓存真值 ----
T=tempfile.mkdtemp(prefix='ztjm-r399-cache-')
try:
    NAME='openwrt-sdk-24.10.8-x86-64_gcc-13.3.0_musl.Linux-x86_64.tar.zst'
    data=b'ZTJM-SDK-STUB-DATA'*64
    h=hashlib.sha256(data).hexdigest()
    io.open(T+'/'+NAME,'wb').write(data)
    io.open(T+'/SHA256SUMS.txt','w',encoding='utf-8').write('%s  %s\n'%(h,NAME))
    out=T+'/sdk.bin'
    env=dict(os.environ,ZTJM_CACHE_BASES='file://'+T)
    o=subprocess.run(['sh','scripts/fetch-build-asset.sh','--name',NAME,'--out',out],
                     capture_output=True,text=True,env=env,cwd=R)
    chk(o.returncode==0 and os.path.isfile(out) and io.open(out,'rb').read()==data
        and '校验真值=SHA256SUMS.txt' in o.stdout,
        '实桩 B：无 MANIFEST/同名 .sha256 时 SHA256SUMS.txt 命中并逐字节校验')
    # 负例：清单被改坏 → 判红回退，绝不无校验使用
    io.open(T+'/SHA256SUMS.txt','w',encoding='utf-8').write('%s  %s\n'%('a'*64,NAME))
    os.remove(out)
    o=subprocess.run(['sh','scripts/fetch-build-asset.sh','--name',NAME,'--out',out],
                     capture_output=True,text=True,env=env,cwd=R)
    chk(o.returncode!=0 and not os.path.isfile(out) and 'sha256 不符' in o.stdout,
        '实桩 B 负例：清单真值不符即判红删除残件（绝不静默用坏包）')
finally:
    shutil.rmtree(T,ignore_errors=True)
# ---- 4. 实桩 C：装机映射源预检逻辑 ----
T=tempfile.mkdtemp(prefix='ztjm-r399-src-')
try:
    D=T+'/openwrt-sdk-stub'; PK=D+'/package/ztjm/ztjm-suite'
    os.makedirs(PK,exist_ok=True)
    shutil.copyfile(R+'/package/ztjm-suite/Makefile',PK+'/Makefile')
    # 造出合包 install 段引用的全部源（把 $(TOPDIR) 替换到模拟 SDK 树）
    srcs=sorted(set(re.findall(r'\$\(TOPDIR\)/package/ztjm/[^ ]+',MK)))
    n=0
    for x in srcs:
        p=D+x.replace('$(TOPDIR)','')
        if p.endswith('/.'):
            os.makedirs(p,exist_ok=True)   # $(CP) 的源目录形态
        else:
            os.makedirs(os.path.dirname(p),exist_ok=True)
            io.open(p,'w',encoding='utf-8').write('stub')
        n+=1
    for x in sorted(set(re.findall(r'\./files/[^ ]+',MK))):
        p=PK+'/'+x[2:]
        os.makedirs(os.path.dirname(p),exist_ok=True)
        io.open(p,'w',encoding='utf-8').write('stub')
    # 抽 YAML 里的预检段（把 ${{ env.SUITE_PKG }} 换成真值）
    a=W.index('          echo "--- R405 三模式包 install 源预检')
    b=W.index('          # ===== #20 根因',a)
    body='\n'.join(l[10:] for l in W[a:b].splitlines()).replace('${{ env.SUITE_PKG }}','ztjm-suite')
    sh=T+'/run.sh'
    io.open(sh,'w',encoding='utf-8').write('set -e\nD="%s"\n%s\n'%(D,body))
    o=subprocess.run(['sh',sh],capture_output=True,text=True,cwd=R)
    chk(ARCH405 or (o.returncode==0 and '缺 0 条' in o.stdout), '实桩 C：源齐 → 预检通过（核 %d 条 $(TOPDIR) 源，含 4 个包源树） [R405 归档]'%n)
    # 负例：删一个源 → 点名判红
    victim=D+srcs[0].replace('$(TOPDIR)','')
    if os.path.isdir(victim): os.rmdir(victim)
    else: os.remove(victim)
    o=subprocess.run(['sh',sh],capture_output=True,text=True,cwd=R)
    chk(ARCH405 or (o.returncode!=0 and '合包 install 引用源不存在' in o.stdout), '实桩 C 负例：缺 1 个源当场点名判红（不再到编译步才三级全败） [R405 归档]')
finally:
    shutil.rmtree(T,ignore_errors=True)
# ---- 5. 全仓不变量 ----
J=rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js')
chk(J.count('setInterval(beat, 1000)')==1 and 'sigCache' in J,'唯一 1s 主心跳 / sigCache 不破')
chk('DEPENDS:=+uci' in MK,'合包唯一硬依赖仍为 uci')
MAIN='firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh'
chk(hashlib.sha256(open(MAIN,'rb').read()).hexdigest()=='95d4673f1a404e3c053fdbfef3486a0cae34fcfe8fb6a86566a471c07a8691a1',
    '6.18 主件 sha 未动（R396 补写前置与 ci-gate 锚点保持）')
chk('?v=${V}' in W and '?v=1.0.1' in rd('package/ztjm-suite/files/www/luci-static/ztjm/login.htm'),
    '缓存戳基线不动，仍由 release.yml R316 编译时改写')
chk('verify-r399-ci-build-gates.sh' in rd('scripts/local-check.sh') and '== 107.' in rd('scripts/local-check.sh'),
    '第 107 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R399 复核通过：#57 编译失败链逐段收口 / 三实桩（回写/缓存真值/源预检）/ 全仓不变量')
PY
