#!/bin/sh
# 第 114 项：R406 六段式固件镜像命名 vs R405 主题包名的命名域边界
# 结论：固件镜像命名不套到主题包；只采纳 AP/W-Z/W-K 跨仓模式标签与消歧。
# 实证：六段式正则实桩 18/18 组合匹配、6 个主题包资产名 0/6 误匹配。
python3 - <<'PY'
import sys,os,re,io,itertools
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()

W=rd('.github/workflows/release.yml')
GN=rd('scripts/gen-release-notes.sh')
RM=rd('README.md')
LG=rd('修改日志.md')
AD=rd('firmware-integration/R405-分模式三包对接意见.md')
DOC=rd('docs/三包分模式架构-现行口径.md')
OV=rd('docs/R405-三模式与取数总览表.md')
HND=rd('firmware-integration/R406-六段式命名建议-主题仓逐条处置.md')

# ---- 1. 两个命名域互不污染：现行发布链/下载页生成器不得出现固件镜像命名口径 ----
for name,txt in [('release.yml',W),('gen-release-notes.sh',GN)]:
    for bad in ['UBOOT','-SYS.bin','.ubi','六段式','18 份','18 直链','<大小标识>','-factory.ubi']:
        chk(bad not in txt, '%s 不含固件镜像命名词 %s'%(name,bad))
chk('MODE_PKGS: ztjm-theme-ap ztjm-theme-wds-master ztjm-theme-wds-client' in W,
    'release.yml 仍声明三个模式主题包')
chk('[ "$CNT" -eq 3 ]' in W and 'assert len(ipk)==3 and len(apk)==3' in W,
    'release.yml 仍断言每内核恰好 3 ipk + 3 apk（非 18 份）')
chk("'mode_packages':pkgs" in W and "'single_package':False" in W
    and "compat[ext]['MODE']={p:assets[ext][p]['latest_url'] for p in pkgs}" in W,
    'latest-release.json 仍以包名作 mode_packages / compat.MODE 键')
chk("MODES=['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']" in GN
    and 'if len(ipk)!=3 or len(apk)!=3' in GN,
    '下载页生成器仍校验 3+3 模式包、按包名取资产')

# ---- 2. 模式标签对应表与命名域声明在位 ----
chk('## 四、R406 命名域与模式标签' in AD and 'W-Z' in AD and 'W-K' in AD,
    '对接意见单含 R406 命名域节与 W-Z/W-K 标签')
for pkg,tag in [('ztjm-theme-ap','AP'),('ztjm-theme-wds-master','W-Z'),('ztjm-theme-wds-client','W-K')]:
    row=[l for l in AD.splitlines() if l.startswith('|') and '`%s`'%tag in l and '`%s`'%pkg in l]
    chk(len(row)==1, '模式标签 %s → %s 对应表在位'%(tag,pkg))
chk('compat.MODE' in AD and '不要按固件镜像文件名去拼主题包 URL' in AD,
    '对接意见单明确唯一拉包依据与禁止按镜像名拼 URL')
chk('## 七、命名域边界（R406）' in DOC and '互不套用' in DOC,
    '现行总纲含 R406 命名域边界节')
chk('命名域互不套用（R406）' in RM and '命名域' in OV,
    'README 与取数总览表同步消歧')
chk(os.path.isfile('firmware-integration/R406-六段式命名建议-主题仓逐条处置.md')
    and '不采纳（不是同一产物域' in HND and '主题仓维持 R405 对接口径' in HND,
    '逐条处置文档在位且结论明确')
chk('R406' in LG and '六段式' in LG, '唯一日志含 R406 补记（未新建第二份日志）')

# ---- 3. 六段式正则实桩：18 组合全匹配、6 个主题包资产名零误匹配 ----
SIX=re.compile(r'^(vs010|rax3000q|mr3000d-ci)-(5\.4|6\.18)-(AP|W-Z|W-K)-([0-9][0-9A-Za-z.]*)-([0-9]{12})-(UBOOT|SYS)\.(ubi|bin)$')
MODE2PKG={'AP':'ztjm-theme-ap','W-Z':'ztjm-theme-wds-master','W-K':'ztjm-theme-wds-client'}
MODES=['vs010','rax3000q','mr3000d-ci']; KER=['5.4','6.18']; TAGS=['AP','W-Z','W-K']
STAMP='202612280746'; USE=[('UBOOT','ubi'),('SYS','bin')]
def gen(k,ver):
    return ['%s-%s-%s-%s-%s-%s.%s'%(a,k,t,ver,STAMP,u,e)
            for a,t,(u,e) in itertools.product(MODES,TAGS,USE)]
g618=gen('6.18','6.18.64'); g54=gen('5.4','5.4.213'); names=g618+g54
chk(len(g618)==18 and len(set(g618))==18 and all(SIX.match(n) for n in g618),
    '六段式实桩：6.18 仓 3 机型 × 3 模式 × 2 用途 = 18 名全匹配且唯一')
chk(len(g54)==18 and len(set(g54))==18 and all(SIX.match(n) for n in g54),
    '六段式实桩：5.4 仓同款建议 18 名全匹配且唯一')
chk(len(set(names))==36 and not (set(g618)&set(g54)), '两仓命名域 36 名互不相交、无歧义')
chk(SIX.match('vs010-6.18-W-Z-6.18.64-202612280746-UBOOT.ubi') is not None
    and SIX.match('vs010-6.18-W-Z-6.18.64-202612280746-SYS.bin') is not None,
    '6.18 仓给出的两个示例名匹配六段式')
assets=['ztjm-theme-ap_1.0-r1_all.ipk','ztjm-theme-wds-master_1.0-r1_all.ipk',
        'ztjm-theme-wds-client_1.0-r1_all.ipk','ztjm-theme-ap-1.0-r1.apk',
        'ztjm-theme-wds-master-1.0-r1.apk','ztjm-theme-wds-client-1.0-r1.apk']
chk(all(SIX.match(a) is None for a in assets) and len(assets)==6,
    '6 个主题包资产名 0/6 误匹配六段式（两个命名域可静态区分）')
# 模式标签 → 包名 与对接意见单一致
for t,p in MODE2PKG.items():
    chk(len([l for l in AD.splitlines() if l.startswith('|') and '`%s`'%t in l and '`%s`'%p in l])==1,
        '模式标签 %s 与包名 %s 在意见单中一一对应'%(t,p))
# 标签不进入主题包文件名
chk(all(t not in a for t in TAGS for a in assets), 'AP/W-Z/W-K 不进入主题包资产名')

lc=rd('scripts/local-check.sh')
chk('verify-r406-naming-boundary.sh' in lc and '== 114.' in lc,'第 114 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R406 复核通过：固件镜像六段式不套用 / 主题包 3+3 与 compat.MODE 不破 / 模式标签对应表 / 18 名实桩 / 全仓消歧')
PY
