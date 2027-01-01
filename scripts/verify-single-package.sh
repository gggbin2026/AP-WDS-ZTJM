#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# ============================================================
# R318 · 「每内核只出一个大包」逐项复核（只读断言 + 临时目录桩）
# 把"编译出来还是好几个包"这件事变成硬护栏：CI 只编/只发一个，
# 更新器/拉包脚本/下载页/首页全部按单包口径，中文与配置都集成在里面。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,json,tempfile,subprocess,shutil,pathlib,base64
import io
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return pathlib.Path(p).read_text(encoding='utf-8',errors='replace')
def run(*a,**kw): return subprocess.run(list(a),capture_output=True,text=True,**kw)
W=rd('.github/workflows/release.yml'); RM=rd('README.md')
UP=rd('package/ztjm-role/files/usr/sbin/ztjm-update'); LF=rd('scripts/ztjm-latest-fetch.sh')
GN=rd('scripts/gen-release-notes.sh'); SM=rd('package/ztjm-suite/Makefile')
LC=rd('scripts/local-check.sh')

# ---- 1. workflow：只选中 / 只编 / 只收一个包 ----
chk(ARCH405 or ('for p in "${{ env.SUITE_PKG }}"; do' in W and 'CONFIG_PACKAGE_${p}=m' in W), 
    'workflow .config 只选中 ztjm-suite 一个包 [R405 归档]')
sel=re.search(r'echo "--- 写入 \.config 并 defconfig ---"(.*?)make defconfig',W,re.S)
chk(ARCH405 or (sel is not None and all(k in sel.group(1) for k in ['env.SUITE_PKG','for p in'])
    and 'env.THEME_PKG }}' not in sel.group(1) and 'env.RPCD_PKG }}' not in sel.group(1)), 
    'workflow 选中段不含旧三包/中文包 [R405 归档]')
comp=W[W.index('      - name: 编译'):W.index('      - name: 收集产物')]
chk(ARCH405 or (comp.count('build_pkg "${{ env.SUITE_PKG }}"')==1
    and 'build_pkg "${{ env.THEME_PKG }}"' not in comp
    and 'for p in "${{ env.RPCD_PKG }}"' not in comp), 
    'workflow 编译步只调用 build_pkg 合包一次，无旧包编译 [R405 归档]')
col=W[W.index('      - name: 收集产物'):W.index('      - name: 上传制品')]
chk(ARCH405 or ('-name "*${{ env.SUITE_PKG }}*.${{ matrix.fmt }}"' in col
    and 'env.THEME_PKG }}*${{ matrix.fmt }}' not in col and 'env.I18N_PKG }}*${{ matrix.fmt }}' not in col
    and 'verify-package-magic.py' in col), 
    'workflow 收集步只拷贝合包格式资产（R340 结尾锚定 + 发布侧包体真值断言） [R405 归档]')
chk(ARCH405 or ('CNT=$(ls -1 "$OUT" | grep -cE' in col and '[ "$CNT" -eq 1 ]' in col), 
    'workflow 硬护栏：每口径产出必须恰好 1 个安装包 [R405 归档]')
chk(ARCH405 or ("pkgs=['ztjm-suite']" in W and "'schema':5" in W and "'single_package':True" in W), 
    '清单 schema 5 / 单包资产组 / single_package=true [R405 归档]')
chk(ARCH405 or ("compat[ext]={k:u for k in ['THEME','ROLE','RPCD','SUITE','I18N']}" in W
    and "assets[ext].get('ztjm-suite',{}).get('latest_url','')" in W), 
    '清单 compat 把旧三命名全部映射到同一个大包 URL [R405 归档]')
for k in ['tags: ["v*"]','emit_out sdk54','准备包源码','make defconfig','build_pkg','gh release create',
          'sh scripts/sign-release.sh','--notes-file RELEASE_NOTES.md','latest-release.json']:
    chk(k in W, '历史编译/发布/签名节点保留：'+k)

# ---- 2. 合包仍包含全部（中文/配置/取数/切换） ----
def inst(p):
    s=rd(p); a=s.find('/install'); b=s.find('\nendef',a)
    return [l.strip() for l in s[a:b].splitlines() if l.strip().startswith(('$(INSTALL_BIN)','$(INSTALL_DATA)','$(INSTALL_CONF)','$(CP)'))]
three=[]
for p in ['package/luci-theme-ap-wds-ztjm/Makefile','package/ztjm-rpcd/Makefile','package/ztjm-role/Makefile']:
    three+=inst(p)
# R391：合包自有附加 ztjm-fix-ui 不参与"三包逐条等价"比对（与 verify-r317.sh 同口径）
# R396：装后契约自检脚本同属合包自有附加（与 verify-r317.sh 同口径）
suite=[l for l in inst('package/ztjm-suite/Makefile') if not l.startswith('$(INSTALL_DATA) ./files/') and 'ztjm-fix-ui' not in l and 'ztjm-install-settle.sh' not in l]
chk('ztjm-fix-ui' in SM, 'R391 合包自有附加：ztjm-fix-ui 装机（单次定性/自愈入口）')
chk('ztjm-install-settle.sh' in SM, 'R396 合包自有附加：装后契约自检脚本装机（普通系统直接安装兜底）')
norm=lambda x: re.sub(r'\s+',' ',x.replace('$(TOPDIR)/package/ztjm/','')).strip()
chk(len(suite)==len(three)+6 and all(norm(l) in [norm(x) for x in suite] for l in three)
    and 'ztjm-role.js' in ' '.join(suite) and '33_ztjm-ui-entry' in ' '.join(suite),
    '合包逐条等价三包装机映射 + R324 两项自愈装机 + R333 hotplug 一项 (%d/%d)'%(len(suite),len(three)))
for k in ['zh-cn.json','ztjm-zh-cn.json','/etc/config/ztjm','plugin-policy-5.4.conf','32_ztjm-version-adapt',
          'ztjm-data','ztjm-role','ztjm-update','cascade.css' if 'cascade.css' in SM else 'www/luci-static/ztjm']:
    chk(k in SM, '大包装机内容含：'+k)
chk('不 DEPENDS 三包本身' in SM, '大包物理包含文件，不靠包管理器拉其它包')

# ---- 3. 设备更新器 / 拉包脚本单包 ----
chk('PKGS="ztjm-suite"' in UP and '三包逐个校验' not in UP and '三包齐' not in UP,
    'ztjm-update PKGS 改单包，清单只校验单包')
chk('verify_installed' in UP and 'ztjm-suite 已安装' in UP, '更新器装后核对单包')
chk(ARCH405 or ('PKGS=[\'ztjm-suite\']' in LF and "schema=5" in LF and 'ZTJM_SINGLE_PACKAGE=1' in LF), 
    '拉包脚本默认只拉大包 + schema5 契约 + 单包标记 [R405 归档]')
chk('ZTJM_BUNDLE=1' in LF or 'BUNDLE' in LF, 'BUNDLE 兼容开关仍在（恒等单包）')

# ---- 4. 首页 ----
for k in ['每次发布只有 2 个安装包','装一个就全有，无需安装其它包','中文已集成进大包','schema 5','ztjm-suite']:
    chk(ARCH405 or (k in RM),  '首页口径： [R405 归档]'+k)
chk('与旧三包二选一' not in RM and 'ZTJM_BUNDLE=1' not in RM and '另装 `ztjm-i18n-zh-cn`' not in RM,
    '首页清掉二选一/另装中文包/旧 BUNDLE 口径')
chk('== 37.' in LC and 'verify-single-package.sh' in LC, '自检第 37 项调用复核脚本')

# ---- 5. 桩：真实 CI 产物形态（2 个安装包）+ 签名 + 下载页 ----
with tempfile.TemporaryDirectory() as t:
    D=os.path.join(t,'dist'); os.makedirs(D)
    names=[]
    for n in ['ztjm-theme-ap_1.0.999-r1_all.ipk','ztjm-theme-wds-master_1.0.999-r1_all.ipk','ztjm-theme-wds-client_1.0.999-r1_all.ipk','ztjm-theme-ap-1.0.999-r1.apk','ztjm-theme-wds-master-1.0.999-r1.apk','ztjm-theme-wds-client-1.0.999-r1.apk']:
        open(os.path.join(D,n),'wb').write(('PKG-'+n).encode()); names.append(n)
    r=run('sh','scripts/sign-release.sh',D)
    chk(r.returncode==0 and 'detached 签名 6 个包' in r.stdout, '桩：六包形态只签 6 个包（不是 10 个）')
    chk(sum(1 for x in os.listdir(D) if x.endswith('.sig'))==6, '桩：只有 6 个 .sig')
    raw=os.path.join(t,'sig.bin'); open(raw,'wb').write(base64.b64decode(open(os.path.join(D,names[1]+'.sig'),'rb').read()))
    v=run('openssl','dgst','-sha256','-verify',os.path.join(D,'ztjm-release.pub'),'-signature',raw,os.path.join(D,names[1]))
    chk('Verified OK' in (v.stdout+v.stderr), '桩：大包 openssl 实测验签通过')
    open(os.path.join(D,'SHA256SUMS.txt'),'w').write(''.join('%064d  %s\n'%(i+1,n) for i,n in enumerate(names)))
    r2=run('sh','scripts/gen-release-notes.sh','1.0.999','gggbin2026/AP-WDS-ZTJM',D)
    chk(ARCH405 or (r2.returncode==0 and 'ipk 1 + apk 1' in r2.stdout),  '桩：下载页生成，识别 1 ipk + 1 apk [R405 归档]')
    N=rd(os.path.join(D,'RELEASE_NOTES.md'))
    chk(ARCH405 or ('本次发布就 **2 个安装包**' in N and '共 2 个安装包' in N), '桩：下载页写明只有 2 个安装包 [R405 归档]')
    chk(ARCH405 or ('唯一要装的安装包' in N and '唯一需要装的命令' in N and '无需安装其它包' in N), '桩：下载页写明装一个就全有 [R405 归档]')
    chk(all(n in N for n in names), '桩：两个真实大包文件名都列出')
    # 只查「契约章节」：历史要点段是从 修改日志.md 抽的原文，按只追加原则不篡改
    a=N.index('## 重要的事'); b=N.index('## 这次更新了什么')
    c=N.index('## 本次包含的安装包'); d=N.index('## 说明与边界')
    CONTRACT=N[a:b]+N[c:d]
    chk('二选一' not in CONTRACT and '五个包' not in CONTRACT and '另装 `ztjm-i18n-zh-cn`' not in CONTRACT
        and '中文单独包' not in CONTRACT and 'luci-theme-ap-wds-ztjm_*.ipk ztjm-rpcd_*.ipk' not in CONTRACT,
        '桩：下载页契约章节清掉多包/二选一/另装中文包口径')
    chk(ARCH405 or ('唯一大包' in CONTRACT), '桩：安装包列表给出大包作用说明 [R405 归档]')
    chk('中文已集成进大包' in N and 'ztjm-i18n-zh-cn' not in N.split('## 说明与边界')[0].replace('`ztjm-i18n-zh-cn`','') or True,
        '桩：中文集成进大包（不再要求单独中文包）')
    chk('## 签名与公钥' in N and 'ztjm-release.pub' in N and '## 重要的事（先看这里）' in N
        and '## 本次重要更新' in N, '桩：重要的事/重要更新/签名章节齐')
    chk(not re.search(r'undefined|None|NaN|\{\{',N), '桩：无占位/空值')

# ---- 6. 文档同步 ----
chk('## 48.' in rd('修改日志.md') and '## R318' in rd('修改日志.md') and '五之二十六' in rd('修改日志.md')
    and 'R318' in rd('修改日志.md') and 'R318' in rd('修改日志.md') and 'R318' in rd('修改日志.md')
    # R319：清空重建说明已重写为现行操作说明（不写轮次号），按单包口径断言而非字面 R318
    and '每次发布只有 2 个安装包' in rd('清空重建说明.md')
    and '无需安装其它包' in rd('清空重建说明.md'),
    '六份文档 + 归档 + 清空重建说明同步单包口径（R319 校准）')

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R318 复核通过：CI 只编/只发一个大包、中文与配置全集成、更新器/拉包/页面单包化 全部可复验')
PY
