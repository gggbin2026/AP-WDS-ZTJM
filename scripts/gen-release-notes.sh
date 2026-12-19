#!/bin/sh
# ============================================================
# R316 · 生成 Release 下载页的「这次更新了啥」
# ------------------------------------------------------------
# 用法：
#   sh scripts/gen-release-notes.sh <版本> <repo> <dist目录>
#   sh scripts/gen-release-notes.sh 1.0.42 gggbin2026/AP-WDS-ZTJM R266/dist
# 输出：<dist>/RELEASE_NOTES.md（由 gh release create --notes-file 使用，并作为资产上传）
#
# 口径：
#  ① 「本次更新」从 修改日志.md 最新一条 R 记录里抽「人能看懂」的要点，
#     过滤掉实测/护栏/不变量/边界等技术行，最多 8 条，不编造、不翻译掉原意；
#     同时给出 界面更新记录.md 最新段的标题，方便按轮次查完整历史。
#  ② 「包含的安装包」按 dist 里真实存在的 ipk/apk 列文件名，不猜、不写死；
#     三包各一句中文作用说明。
#  ③ 装法、升级、固定清单、校验、边界全部写人话，别人打开下载页就能懂。
#  ④ 只读仓库文档与 dist，不联网、不改任何配置。
# ============================================================
set -eu
ZTJM_ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
export ZTJM_ROOT
python3 - "$@" <<'PY'
import sys,os,re,glob,datetime,pathlib
if len(sys.argv)!=4:
    print('用法: gen-release-notes.sh <版本> <repo> <dist目录>',file=sys.stderr); sys.exit(1)
V,REPO,DIST=sys.argv[1],sys.argv[2],sys.argv[3]
ROOT=os.environ.get('ZTJM_ROOT') or os.getcwd()
def rd(p):
    try: return pathlib.Path(p).read_text(encoding='utf-8',errors='replace')
    except Exception: return ''

# ---- 1. 从累计修改日志抽「最新一条 R 记录」的人话要点 ----
LOG=rd(os.path.join(ROOT,'修改日志.md'))
m=re.search(r'^## (R\d+)\s*·\s*([^\n]*)$',LOG,re.M)
if m:
    start=m.start(); nxt=re.search(r'^## R\d+\s*·',LOG[m.end():],re.M)
    body=LOG[start:(m.end()+nxt.start())] if nxt else LOG[start:]
    RID,TITLE=m.group(1),m.group(2).strip()
else:
    body,RID,TITLE='','(无)','(未找到修改日志)'

def clean(s):
    s=re.sub(r'\*\*','',s)
    s=re.sub(r'`([^`]*)`',r'\1',s)
    # 人话化：下载页不出现 GitHub Actions 表达式占位
    s=re.sub(r'\$\{\{\s*github\.run_number\s*\}\}','运行序号',s)
    s=re.sub(r'\$\{\{\s*inputs\.([A-Za-z0-9_]+)\s*\}\}',r'\1 输入项',s)
    s=re.sub(r'\$\{\{[^}]*\}\}','流水线变量',s)
    s=re.sub(r'\s+',' ',s).strip()
    return s.rstrip('。;；')

SKIP=('实测','护栏','不变量','边界','校验','断言','桩','逐字节','sha256sum','自检','check3')
pts=[]
for line in body.splitlines():
    t=line.strip()
    if not t.startswith('- '): continue
    c=clean(t[2:])
    if any(k in c[:24] for k in SKIP): continue
    if len(c)<10: continue
    # 过滤"核验发现的两个真问题："这类只有标题的占位行，下载页要点必须自带信息
    if c.endswith(('：',':')) and len(c)<40: continue
    # 需求/落地/修复/新增/整仓/一键/优化 这类才进下载页
    pts.append(c[:190]+('…' if len(c)>190 else ''))
    if len(pts)>=8: break
if not pts: pts=['本轮为文档与流水线维护，界面与安装包内容不变（详见仓库修改日志）。']

# 界面更新记录最新段标题
AR=rd(os.path.join(ROOT,'界面更新记录.md'))
# 归档是按轮次「只追加」的，最新段在文件末尾 → 取最后一个匹配；
# 字符类必须是 [^\n]（单反斜杠），写成 [^\\n] 会在字母 n 处截断标题。
am=re.findall(r'^##\s+(R\d+[^\n]*)$',AR,re.M)
ARCH=(am[-1].strip() if am else '见仓库 界面更新记录.md')

# ---- 2. dist 里真实存在的安装包 ----
ipk=sorted(os.path.basename(x) for x in glob.glob(os.path.join(DIST,'*.ipk')))
apk=sorted(os.path.basename(x) for x in glob.glob(os.path.join(DIST,'*.apk')))
PKG_DESC={
 'luci-theme-ap-wds-ztjm':'主题与三套界面（后台 / AP / WDS），纯 CSS+原生 JS，含 8 张效果图对应的真实页面',
 'ztjm-rpcd':'只读取数后端：速率 / 信号 / 客户端 / 实时流量等真值，输出 JSON，取不到显示 --',
 'ztjm-role':'切换引擎：IP 固化、AP/WDS 主客切换、回滚、覆盖更新、跨版本适配与插件策略',
}
def row(names,fmt):
    if not names: return '- （本次未产出该格式包）\n'
    out=''
    for n in names:
        p=next((k for k in PKG_DESC if n.startswith(k+'-') or n.startswith(k+'_')),None)
        out+='- `%s`%s\n'%(n,('：'+PKG_DESC[p]) if p else '')
    return out
SUMS=rd(os.path.join(DIST,'SHA256SUMS.txt')).strip()
NOW=datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%d %H:%M UTC')
LATEST='https://github.com/%s/releases/latest/download/latest-release.json'%REPO
PAGE='https://github.com/%s/releases/tag/v%s'%(REPO,V)

out=[]
out.append('# ZTJM 主题 v%s'%V)
out.append('')
out.append('> 生成时间：%s ｜ 版本由流水线按运行序号自动递增（主.次.修订），**每次发布版本号都不同**，比数字大小即可判断新旧。'%NOW)
out.append('> 本页说明「这次生成的安装包更新了啥」；完整历轮记录见仓库 `修改日志.md` 与 `界面更新记录.md`。')
out.append('')
out.append('## 这次更新了什么')
out.append('')
out.append('**%s · %s**（对应归档章节：%s）'%(RID,clean(TITLE),clean(ARCH)))
out.append('')
for p in pts: out.append('- '+p)
out.append('')
out.append('> 以上是本轮改动要点；界面、按钮、真值口径与编译链路的完整说明见 `README.md` / `配置清单.md`。')
out.append('')
out.append('## 本次包含的安装包')
out.append('')
out.append('三个包都是 `noarch`（arch=all），**同一份源码按 SDK 出两种格式**：')
out.append('')
out.append('### `.ipk`（24.10 / 5.4 内核口径，opkg）')
out.append('')
out.append(row(ipk,'ipk').rstrip())
out.append('')
out.append('### `.apk`（25.12 / 6.18 内核口径，apk）')
out.append('')
out.append(row(apk,'apk').rstrip())
out.append('')
out.append('共 %d 个安装包，每个都附 `.sha256` / `.md5` 逐包校验文件。'%(len(ipk)+len(apk)))
out.append('')
out.append('## 怎么装 / 怎么升级')
out.append('')
out.append('```sh')
out.append('# 5.4 / 24.10（opkg）')
out.append('opkg install luci-theme-ap-wds-ztjm_*.ipk ztjm-rpcd_*.ipk ztjm-role_*.ipk')
out.append('# 6.18 / 25.12（apk 未签名，需 --allow-untrusted）')
out.append('apk add --allow-untrusted luci-theme-ap-wds-ztjm-*.apk ztjm-rpcd-*.apk ztjm-role-*.apk')
out.append('')
out.append('# 已装过旧版：设备上一键覆盖更新（不改 uci 配置 / 网络 / IP / 密码）')
out.append('ztjm-update check && ztjm-update apply')
out.append('```')
out.append('')
out.append('开机还会自动检查一次最新 Release；想关掉：`touch /etc/ztjm/no-auto-update`。')
out.append('')
out.append('**编译固件时拉最新**（不用拼 tag、不用猜带哈希的资产名）：')
out.append('')
out.append('```sh')
out.append('curl -fsSL https://raw.githubusercontent.com/%s/main/scripts/ztjm-latest-fetch.sh -o /tmp/z.sh'%REPO)
out.append('ZTJM_FMT=ipk sh /tmp/z.sh     # 6.18 用 apk；只列 URL 用 ZTJM_LIST=1')
out.append('```')
out.append('')
out.append('固定名清单（含 tag、三包精确文件名 / sha256 / size / 直接下载地址）：`%s`'%LATEST)
out.append('')
out.append('## 校验')
out.append('')
out.append('```')
out.append(SUMS if SUMS else '(本次无逐包校验文件)')
out.append('```')
out.append('')
out.append('## 说明与边界')
out.append('')
out.append('- 界面所有数值都取设备实测值（速率、信号、实时流量、客户端、Ping 等），取不到显示 `--`，不写死、不编造；两端距离只按配置坐标算，不由信号反推。')
out.append('- 主题包 noarch、不带内核模块；x86_64 SDK 产物可装到 IPQ5000/IPQ5018，无线/有线吞吐与长期稳定性由两个固件仓的驱动 / NSS / QSDK / 内核决定。')
out.append('- 覆盖更新不动 `/etc/config/ztjm` 等用户配置；装完建议 Ctrl+F5 强刷浏览器。')
out.append('- 仅做 UBNT 界面风格参考，不使用其商标/图标/配色；仅供研究与个人学习、自己编译固件使用，不得用于商业活动。')
out.append('')
out.append('发布页：%s'%PAGE)

text='\n'.join(out)+'\n'
os.makedirs(DIST,exist_ok=True)
p=os.path.join(DIST,'RELEASE_NOTES.md')
open(p,'w',encoding='utf-8').write(text)
print('已生成 %s：v%s / 更新要点 %d 条 / ipk %d + apk %d'%(p,V,len(pts),len(ipk),len(apk)))
PY
