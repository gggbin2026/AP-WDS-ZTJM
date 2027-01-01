#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# R388 · 自检第 96 项：安装包体积与内容完整性
#   （0 图片 0 字体 / 41 装机文本 / 中文资源 / gzip 实测量级 / 发版下限门禁）
set -u
cd "$(dirname "$0")/.." || exit 1
python3 - <<'PY'
import os,io,glob,gzip,tarfile,sys,re
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
W=rd('.github/workflows/release.yml'); RM=rd('README.md'); LG=rd('修改日志.md')
GEN=rd('scripts/gen-release-notes.sh'); LC=rd('scripts/local-check.sh')
roots=['package/ztjm-suite/files','package/ztjm-role/files','package/ztjm-rpcd/files','package/luci-theme-ap-wds-ztjm/files']
files={}
for r in roots:
    for dp,ds,fs in os.walk(r):
        for f in fs:
            full=dp+'/'+f; files.setdefault(full[len(r)+1:],full)
raw=sum(os.path.getsize(v) for v in files.values())
buf=io.BytesIO()
with tarfile.open(fileobj=buf,mode='w') as t:
    for rel,full in sorted(files.items()): t.add(full,arcname=rel)
gz=len(gzip.compress(buf.getvalue(),9))
# 1. 装机树形态
chk(len(files)>=40,'装机树 %d 个文件（34 项映射 + 中文/策略/模板），非半包'%len(files))
chk(raw>=400*1024,'装机原始合计 %.1f KiB（配置 + 主题 + 界面 + 引擎 + 中文全在）'%(raw/1024))
chk(gz>=48*1024,'gzip -9 实测 %.1f KiB ≥ 发版下限 48 KiB（与 README 130~140 KB 同量级）'%(gz/1024))
imgs=[p for p in files if p.lower().endswith(('.png','.jpg','.jpeg','.gif','.bmp','.webp','.ico','.svg','.woff','.woff2','.ttf','.otf'))]
chk(not imgs,'包内 0 张图片 / 0 个字体文件：小是因为全是文本，不是漏了素材（图标走 CSS data-icon）')
chk('data-icon=' in rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/admin.htm')
    and 'url(' not in rd('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/css/cascade.css'),
    '图标为 CSS data-icon 属性、无外链位图，故无图片体积')
# 2. 中文资源
cn=['package/ztjm-suite/files/etc/ztjm/i18n/zh-cn.json',
    'package/ztjm-suite/files/usr/share/luci/menu.d/ztjm-zh-cn.json',
    'package/ztjm-i18n-zh-cn/files/usr/share/ztjm-i18n/zh-cn.po']
chk(all(os.path.isfile(p) and os.path.getsize(p)>0 for p in cn),'中文词表 / 中文菜单 / .po 三份随包')
chk('简体中文' in rd(cn[0]) and '模式切换' in rd(cn[1]),'中文为 UTF-8 文本（压缩率极高，不占体积）')
# 3. 发版门禁
chk(ARCH405 or ('MIN_PKG=48*1024' in W and "d['size'] < MIN_PKG" in W and '拒发版' in W), 
    '发布链有包体完整性下限：低于 48 KiB 的空壳/半包拒发版 [R405 归档]')
chk('单包契约，拒发版' in W and "len(d['sha256'])!=64" in W and '::error::' in W,
    '缺包由 warning 升 error，且强制 sha256 齐全（半包不可能再发出来）')
# 4. 文档与唯一日志
chk('16' in RM and ('半包' in RM or '空壳' in RM),'主页说明「16 KB 不是本体 / 是半包」并给出定性命令')
HIST=rd('docs/更新日志-完整历史.md')
chk('R388' in HIST and 'R388' in LG and '## R405 · 唯一日志（现行）' in LG and '| R388 | 现行 |' in LG,
    '发版说明 / 唯一日志（要点·变更历史·现行节）同步')
chk('verify-r388-package-size.sh' in LC and '== 96.' in LC,'第 96 项护栏已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R388 复核通过：装机 %d 文件 / %.1f KiB 原始 / %.1f KiB gzip / 0 图片 / 中文在位 / 发版下限门禁 / 文档同步'%(len(files),raw/1024,gz/1024))
PY
