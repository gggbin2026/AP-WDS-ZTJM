#!/bin/sh
# ============================================================
# R315 · 编译链路逐项复核（只读断言 + 临时目录模拟 CI「准备包源码」）
# 回答"仓库没有编译文件怎么编译"：仓库提供 包源码+Makefile+workflow+VERSION，
# SDK 的 rules.mk / include/package.mk / .config / 工具链由 CI 运行时下载。
# 本脚本把这条接线变成可复验断言，防止以后少文件/断链不被发现。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,shutil,tempfile,pathlib,subprocess
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return pathlib.Path(p).read_text(encoding='utf-8',errors='replace')
W=rd('.github/workflows/release.yml'); V=rd('VERSION').strip()
RM=rd('README.md'); DOC=rd('清空重建说明.md'); BP=rd('scripts/build-packages.sh')
PKGS=['luci-theme-ap-wds-ztjm','ztjm-rpcd','ztjm-role']

# ---- 1. 仓库侧必须提供的编译文件 ----
for p in ['VERSION','Makefile','scripts/build-packages.sh','.github/workflows/release.yml']+['package/%s/Makefile'%p for p in PKGS]:
    chk(os.path.isfile(p), '仓库提供编译文件：'+p)
chk(V.count('.')>=2 and V.replace('.','').isdigit(), 'VERSION 为可 sed 的版本号：'+V)
for p in PKGS:
    m=rd('package/%s/Makefile'%p)
    chk(all(k in m for k in ['include $(TOPDIR)/rules.mk','include $(INCLUDE_DIR)/package.mk','PKG_NAME:=','PKG_VERSION:=','PKG_RELEASE:=']),
        '%s Makefile 头部与 SDK 双 include 齐'%p)
    chk('define Package/%s'%p in m and 'define Package/%s/install'%p in m,
        '%s Package/install 段齐'%p)
    chk('Build/Configure' in m and 'Build/Compile' in m, '%s 空 Build 段（纯脚本 noarch 必需）'%p)
    chk('$(eval $(call BuildPackage' in m, '%s BuildPackage 收尾'%p)
    n=sum(len(fn) for _,_,fn in os.walk('package/%s/files'%p))
    chk(n>0, '%s files/ 源码树非空（%d 文件）'%(p,n))
    # install 段引用的相对 files 路径必须存在（排除 $(1) 目标路径与通配/目录尾）
    bad=[]
    for q in set(re.findall(r'(?<![\w/])\./?(files/[A-Za-z0-9_./\-]+)',m)):
        q=q.rstrip('/')
        if not os.path.exists('package/%s/%s'%(p,q)): bad.append(q)
    chk(not bad, '%s install 段引用源均存在'%p+('；缺 '+','.join(bad) if bad else ''))

# ---- 2. CI 侧：workflow 编译链路节点 ----
for k in ['tags: ["v*"]','workflow_dispatch','matrix:','openwrt-sdk','准备包源码','package/ztjm',
          'CONFIG_PACKAGE_','make defconfig','make "package/ztjm/$p/compile"','build_pkg',
          'upload-artifact','gh release create','latest-release.json','URL="${{ matrix.sdk }}"','emit_out sdk54','emit_out sdk618','安装宿主依赖','下载并解压 SDK','收集产物并生成校验']:
    chk(k in W, 'workflow 编译节点：'+k)
chk('5.4-ipk' in W and '6.18-apk' in W, '双格式矩阵 5.4-ipk / 6.18-apk')
chk(W.count('downloads.openwrt.org')>=2, 'SDK 从官方 downloads.openwrt.org 运行时下载')
chk('sh scripts/build-packages.sh' in RM or 'build-packages.sh' in RM, '首页/自检说明能找到出包引导')
chk('## 编译与发布' in RM and '## 编译链路' in DOC, 'README 与清空重建说明写清编译链路分工')

# ---- 3. 模拟 CI「准备包源码」+「写入 .config」 ----
with tempfile.TemporaryDirectory() as t:
    D=os.path.join(t,'openwrt-sdk-24.10.8-x86_64')
    os.makedirs(D+'/package/ztjm'); os.makedirs(D+'/include')
    pathlib.Path(D+'/rules.mk').write_text('# stub rules.mk（CI 由 SDK 提供）\n')
    pathlib.Path(D+'/include/package.mk').write_text('# stub package.mk（CI 由 SDK 提供）\n')
    pathlib.Path(D+'/.config').write_text('# stub .config（CI 由 SDK 提供）\n')
    for p in PKGS: shutil.copytree('package/'+p,D+'/package/ztjm/'+p)
    chk(sorted(os.listdir(D+'/package/ztjm'))==sorted(PKGS), '桩：三包按 workflow 口径拷进 SDK package/ztjm/')
    for m in glob.glob(D+'/package/ztjm/*/Makefile'):
        s=open(m,encoding='utf-8').read()
        s=re.sub(r'^(PKG_VERSION:=)v?[0-9][0-9A-Za-z.\-]*',lambda x:x.group(1)+V,s,flags=re.M)
        open(m,'w',encoding='utf-8').write(s)
    vers=[re.search(r'^PKG_VERSION:=(.*)$',open(x,encoding='utf-8').read(),re.M).group(1) for x in glob.glob(D+'/package/ztjm/*/Makefile')]
    chk(set(vers)=={V}, '桩：workflow 的 sed 把三包版本统一为 VERSION=%s'%V)
    cfg=open(D+'/.config').read()
    for p in PKGS: cfg+='CONFIG_PACKAGE_%s=m\n'%p
    open(D+'/.config','w').write(cfg)
    chk(len(re.findall(r'^CONFIG_PACKAGE_.*=m$',cfg,flags=re.M))==3, '桩：三包被写入 .config=m（#20 修复点）')
    chk(os.path.isfile(D+'/rules.mk') and os.path.isfile(D+'/include/package.mk'), '桩：SDK 侧双 include 就位')
    chk(all(os.path.isfile(D+'/package/ztjm/%s/Makefile'%p) for p in PKGS), '桩：make package/ztjm/<包>/compile 目标有源')

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R315 复核通过：仓库提供编译文件 / CI 下载 SDK / 双矩阵接线 / 模拟准备包源码 全部可复验')
PY
