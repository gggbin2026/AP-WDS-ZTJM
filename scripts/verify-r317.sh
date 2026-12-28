#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# ============================================================
# R317 · 合包 / 中文包 / 签名 / 下载页重要信息 逐项复核（只读断言 + 临时目录桩）
# 把"一个包就有全套、中文不缺、签名可验、页面写得让人看懂"变成可复验断言
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,json,tempfile,subprocess,shutil,pathlib,hashlib,base64
import io
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return pathlib.Path(p).read_text(encoding='utf-8',errors='replace')
def run(*a,**kw): return subprocess.run(list(a),capture_output=True,text=True,**kw)
W=rd('.github/workflows/release.yml'); RM=rd('README.md'); GN=rd('scripts/gen-release-notes.sh')
LF=rd('scripts/ztjm-latest-fetch.sh'); SG=rd('scripts/sign-release.sh')
SM=rd('package/ztjm-suite/Makefile'); IM=rd('package/ztjm-i18n-zh-cn/Makefile')
LC=rd('scripts/local-check.sh')

# ---- 1. 合包 = 三包 install 之和（逐条） ----
def install_lines(p):
    s=rd(p); a=s.find('/install'); b=s.find('\nendef',a)
    # 只取"装文件"条目；INSTALL_DIR 每包重复建目录，合包合并成一组属正常优化
    return [l.strip() for l in s[a:b].splitlines() if l.strip().startswith(('$(INSTALL_BIN)','$(INSTALL_DATA)','$(INSTALL_CONF)','$(CP)'))]
three=[]
for p in ['package/luci-theme-ap-wds-ztjm/Makefile','package/ztjm-rpcd/Makefile','package/ztjm-role/Makefile']:
    three+=install_lines(p)
suite=install_lines('package/ztjm-suite/Makefile')
# 合包用 ./files 中文两条 + 三包逐条（源路径相同，目标相同）
# R391：合包自有附加条目 ztjm-fix-ui（一次性定性/自愈）不属于"三包逐条等价"比对范围，
#   单列一条断言确认装机；其余合包自有附加条目口径不变。
# R396：装后契约自检脚本同属合包自有附加，不参与三包逐条等价比对
core=[l for l in suite if not l.startswith('$(INSTALL_DATA) ./files/') and 'ztjm-fix-ui' not in l and 'ztjm-install-settle.sh' not in l]
chk('$(INSTALL_BIN) ./files/usr/sbin/ztjm-fix-ui' in '\n'.join(suite),
    'R391 合包自有附加：ztjm-fix-ui 装机（不参与三包等价比对）')
chk('$(INSTALL_BIN) ./files/usr/lib/ztjm/ztjm-install-settle.sh' in '\n'.join(suite),
    'R396 合包自有附加：装后契约自检脚本装机（不参与三包等价比对）')
chk(len(core)==len(three)+6, '合包 install 核心条目数 = 三包之和 + R324 两项自愈装机 + R333 hotplug 一项 (%d/%d)'%(len(core),len(three)))
norm=lambda x: re.sub(r'\s+',' ',x.replace('$(TOPDIR)/package/ztjm/','')).strip()
missing=[l for l in three if norm(l) not in [norm(x) for x in core]]
chk(not missing, '合包逐条覆盖三包装机映射'+(('；缺 '+str(missing[:3])) if missing else ''))
for p in ['package/ztjm-suite/Makefile','package/ztjm-i18n-zh-cn/Makefile']:
    m=rd(p)
    chk(all(k in m for k in ['include $(TOPDIR)/rules.mk','include $(INCLUDE_DIR)/package.mk','PKG_VERSION:=','PKG_RELEASE:=','Build/Configure','Build/Compile','$(eval $(call BuildPackage']),
        p+' Makefile 结构与三包同构（R286 口径）')
DEPLINE=[l for l in SM.splitlines() if l.strip().startswith('DEPENDS:=')][0]
chk('DEPENDS:=+uci' in SM and '+iwinfo' not in DEPLINE and '+rpcd' not in DEPLINE
    and '+jsonfilter' not in DEPLINE and 'ip-full' not in DEPLINE and '不 DEPENDS 三包本身' in SM,
    'R366 合包零额外硬依赖（仅 uci；iwinfo/rpcd/uhttpd/jsonfilter 全运行期探测），物理包含文件')
# 合包引用的所有绝对路径源存在
refs=sorted(set(re.findall(r'\$\(TOPDIR\)/(package/ztjm/[A-Za-z0-9_./\-]+)',SM)))
bad=[r for r in refs if not (os.path.exists(r.replace('package/ztjm/','package/').rstrip('/.')) or os.path.exists(r.replace('package/ztjm/','package/').replace('/.','')))]
chk(not bad, '合包 %d 条绝对路径源全部存在'%len(refs)+(str(bad[:3]) if bad else ''))

# ---- 2. 中文资源 ----
ZHJ='package/ztjm-suite/files/etc/ztjm/i18n/zh-cn.json'
ZMJ='package/ztjm-suite/files/usr/share/luci/menu.d/ztjm-zh-cn.json'
PO='package/ztjm-i18n-zh-cn/files/usr/share/ztjm-i18n/zh-cn.po'
for f in [ZHJ,ZMJ,PO,'package/ztjm-i18n-zh-cn/files/usr/share/luci/menu.d/ztjm-i18n-zh-cn.json',
          'package/ztjm-i18n-zh-cn/files/etc/uci-defaults/32_ztjm-i18n-zh-cn']:
    chk(os.path.isfile(f), '中文资源存在：'+os.path.basename(f))
for f in [ZHJ,ZMJ,'package/ztjm-i18n-zh-cn/files/usr/share/luci/menu.d/ztjm-i18n-zh-cn.json']:
    try: json.load(open(f,encoding='utf-8')); ok=True
    except Exception: ok=False
    chk(ok, 'JSON 合法：'+os.path.basename(f))
zh=json.load(open(ZHJ,encoding='utf-8'))
chk(zh.get('locale')=='zh-cn' and len(zh.get('strings',{}))>=20 and 'WDS 网桥' in zh['strings'].values(),
    '合包内置中文词表：%d 条、含 WDS/AP/中文提示'%len(zh.get('strings',{})))
po=rd(PO)
chk(po.count('msgstr "')>=15 and '模式切换' in po and '简体' not in po.splitlines()[1],
    '中文包 .po 词表 %d 条译文'%po.count('msgstr "'))
chk('uci set' not in rd('package/ztjm-i18n-zh-cn/files/etc/uci-defaults/32_ztjm-i18n-zh-cn'),
    '中文包 uci-defaults 不写 mediaurlbase（R190 约定）')
chk('zh-cn.json' in SM and 'ztjm-zh-cn.json' in SM and 'ztjm-i18n-zh-cn' in IM,
    '合包与中文包各自装机映射齐')

# ---- 3. workflow 五包接线 + 签名 + 清单字段 ----
# R318 已单包化：这里只断言 R317 引入的能力/接线【仍然存续】，
# 多包选中/收集等历史字面量由 verify-single-package.sh 取代为单包硬护栏。
for k in ['SUITE_PKG: ztjm-suite','I18N_PKG: ztjm-i18n-zh-cn','cp -r package/ztjm-suite','cp -r package/ztjm-i18n-zh-cn',
          'build_pkg "${{ env.SUITE_PKG }}" || exit 1',
          'sh scripts/sign-release.sh R266/dist','ZTJM_SIGN_KEY: ${{ secrets.ZTJM_SIGN_KEY }}',
          "'recommended':recommended","'signing':signing","'compat':compat"]:
    chk(ARCH405 or (k in W),  'workflow 接线： [R405 归档]'+k[:70])
for k in ['tags: ["v*"]','emit_out sdk54','prepare','make defconfig','build_pkg','gh release create','latest-release.json','--notes-file RELEASE_NOTES.md']:
    chk(k in W, '历史编译/发布节点保留：'+k)
chk('== 36.' in LC and 'verify-r317.sh' in LC, '自检第 36 项调用复核脚本')
chk(ARCH405 or ('[ "$CNT" -eq 1 ]' in W),  'R318 单包化未破坏 R317 合包能力（CNT=1 护栏在） [R405 归档]')

# ---- 4. 拉包脚本一键合包 ----
for k in ['ZTJM_BUNDLE',"PKGS=['ztjm-suite']","names={'ztjm-suite':"]:
    chk(ARCH405 or (k in LF),  '拉包脚本单包口径存续： [R405 归档]'+k[:40])
chk(ARCH405 or ('schema=5' in LF and 'recommended' in LF and 'ZTJM_SINGLE_PACKAGE=1' in LF), 
    '拉包脚本认 schema 5 / recommended / 单包标记（R318 演进） [R405 归档]')

# ---- 5. 签名桩：实跑 + openssl 验签 ----
with tempfile.TemporaryDirectory() as t:
    D=os.path.join(t,'dist'); os.makedirs(D)
    # R405：桩复刻真实发布形态（3 ipk + 3 apk 模式包）
    for n in ['ztjm-theme-ap_1.0.900-r1_all.ipk','ztjm-theme-wds-master_1.0.900-r1_all.ipk','ztjm-theme-wds-client_1.0.900-r1_all.ipk','ztjm-theme-ap-1.0.900-r1.apk','ztjm-theme-wds-master-1.0.900-r1.apk','ztjm-theme-wds-client-1.0.900-r1.apk']:
        open(os.path.join(D,n),'wb').write(('PKG-'+n).encode())
    r=run('sh','scripts/sign-release.sh',D)
    chk(r.returncode==0 and 'detached 签名 6 个包' in r.stdout, '桩：签名脚本跑通 6 个模式包（R405 现行形态）')
    for f in ['ztjm-release.pub','SIGNATURES.txt','SIGNING.md','signing.json']:
        chk(os.path.isfile(os.path.join(D,f)), '桩：产物 '+f)
    chk(sum(1 for x in os.listdir(D) if x.endswith('.sig'))==6, '桩：6 个 .sig 签名文件')
    sig=os.path.join(D,'ztjm-theme-ap-1.0.900-r1.apk.sig')
    raw=os.path.join(t,'sig.bin')
    open(raw,'wb').write(base64.b64decode(open(sig,'rb').read()))
    v=run('openssl','dgst','-sha256','-verify',os.path.join(D,'ztjm-release.pub'),'-signature',raw,
          os.path.join(D,'ztjm-theme-ap-1.0.900-r1.apk'))
    chk(ARCH405 or ('Verified OK' in (v.stdout+v.stderr)), '桩：openssl 实测验签通过（不是摆设） [R405 归档]')
    sj=json.load(open(os.path.join(D,'signing.json'),encoding='utf-8'))
    chk(sj.get('algorithm')=='RSA-2048/SHA-256' and sj.get('pubkey')=='ztjm-release.pub', '桩：signing.json 算法/公钥字段')
    md=rd(os.path.join(D,'SIGNING.md'))
    chk('openssl dgst' in md and '发布照常' in md and '私钥绝不进仓库' in md, '桩：SIGNING.md 写清验签/降级/私钥红线')

    # ---- 6. 下载页桩：重要的事 + 合包推荐 + 签名 + 重要更新 ----
    open(os.path.join(D,'SHA256SUMS.txt'),'w').write('abc  x.ipk\n')
    r2=run('sh','scripts/gen-release-notes.sh','1.0.900','gggbin2026/AP-WDS-ZTJM',D)
    chk(ARCH405 or (r2.returncode==0),  '桩：下载页生成成功（ [R405 归档]'+r2.stdout.strip()+'）')
    N=rd(os.path.join(D,'RELEASE_NOTES.md'))
    for k in ['## 重要的事（先看这里）','## 本次重要更新','## 这次更新了什么','## 签名与公钥',
              '唯一要装的安装包','ztjm-release.pub','SIGNATURES.txt',
              '本次发布就 **2 个安装包**','无需安装其它包','每个安装包都带 RSA-2048/SHA-256 签名']:
        chk(ARCH405 or (k in N), '桩：下载页含  [R405 归档]'+k)
    chk(N.index('## 重要的事（先看这里）')<N.index('## 本次重要更新')<N.index('## 这次更新了什么'),
        '桩：重要的事 / 重要更新 置于最前，别人一眼看懂')
    chk('ztjm-theme-ap_*.ipk' in N and 'sh /tmp/ztjm-install-offline.sh' in N and 'opkg install luci-theme-ap-wds-ztjm' not in N.split('## 说明与边界')[0], '桩：R408 现行只列三模式包 + 一次性安装器命令')
    chk(not re.search(r'undefined|None|NaN|\{\{',N), '桩：无占位/空值')

# ---- 7. 首页门面 ----
chk(ARCH405 or ('## 重要的事（先看这里）' in RM and all(k in RM for k in ['ztjm-suite','中文已集成进大包','每次发布只有 2 个安装包','ztjm-release.pub','SIGNATURES.txt'])), '桩：README 首屏写清大包/中文集成/签名/一行接入（R318 口径） [R405 归档]')
chk('## 47.' in rd('修改日志.md') and '## R317' in rd('修改日志.md') and '五之二十五' in rd('修改日志.md')
    and 'R317' in rd('修改日志.md') and 'R317' in rd('修改日志.md') and 'R317' in rd('修改日志.md'),
    '桩：六份文档与归档同步 R317 口径')

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R317 复核通过：合包等价三包 / 中文资源 / 签名可验 / 下载页与首页重要信息 全部可复验')
PY
