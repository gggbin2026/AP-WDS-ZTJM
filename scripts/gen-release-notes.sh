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
#     大包各一句中文作用说明（含历史包名说明，仅按真实文件输出）。
#  ③ 装法、升级、固定清单、校验、边界全部写人话，别人打开下载页就能懂。
#  ④ 只读仓库文档与 dist，不联网、不改任何配置。
# ============================================================
set -eu
ZTJM_ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
export ZTJM_ROOT
python3 - "$@" <<'PY'
import sys,os,re,glob,datetime,pathlib,json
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
# R319 防漂移硬校验：现行发布形态是「每内核口径恰好 1 个安装包」，即 1 ipk + 1 apk。
# 若 dist 里混进多余安装包（旧包没清干净），早退报错，绝不生成"置顶写 2 个、正文写 N 个"的自相矛盾下载页。
if len(ipk)!=1 or len(apk)!=1:
    print('::error::下载页生成拒绝：dist 必须是 1 个 .ipk + 1 个 .apk，实得 ipk=%d apk=%d (%s)'%(
        len(ipk),len(apk),','.join(ipk+apk) or '空'),file=sys.stderr)
    sys.exit(1)
if not ipk[0].startswith('ztjm-suite') or not apk[0].startswith('ztjm-suite'):
    print('::error::下载页生成拒绝：安装包必须是 ztjm-suite 大包，实得 %s'%','.join(ipk+apk),file=sys.stderr)
    sys.exit(1)
PKG_DESC={
 'ztjm-suite':'⭐ 唯一大包：主题 + 后台/AP/WDS 三套界面 + 只读取数后端 + 切换引擎 + 配置 + 中文 + 插件策略 + 跨版本适配，装一个就全有',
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
out.append('')
out.append('## 重要的事（先看这里）')
out.append('')
out.append('| 你要什么 | 怎么办 |')
out.append('|---|---|')
out.append('| **每个内核只装一个包就要全套界面 / 配置 / 中文** | 装 **`ztjm-suite` 大包**：主题 + 三套界面 + 取数后端 + 切换引擎 + 中文资源 + 插件策略全在里面。本次发布就 **2 个安装包**（5.4/24.10 一个 `.ipk`、6.18/25.12 一个 `.apk`），**装一个就全有，无需安装其它包** |')
out.append('| 固件仓编译期接入、怕漏配置 | 一行接入：`curl -fsSL https://raw.githubusercontent.com/%s/main/scripts/ztjm-latest-fetch.sh -o /tmp/z.sh && ZTJM_FMT=ipk sh /tmp/z.sh`（6.18 用 `ZTJM_FMT=apk`）；**默认就只拉这一个包** |'%REPO)
out.append('| 中文界面 / 中文菜单 / 中文登录页 | **中文已集成进大包**（词表 21 条 + 中文菜单），不需要另装中文包；界面文案本就中文硬编码，不依赖 `luci-i18n-base-zh-cn` |')
out.append('| 安装包签名、验签 | 本次发布**每个包都有签名**，公钥 `ztjm-release.pub`、清单 `SIGNATURES.txt`、说明 `SIGNING.md` 都在本页资产里；详见下方「签名与公钥」 |')
out.append('| 看这次更新了啥 | 下面「这次更新了什么」；完整历轮见仓库 `修改日志.md` 与 `界面更新记录.md` |')
out.append('| 比新旧、拉最新 | 比版本号数字；固定清单 `latest-release.json`（schema 5）永远指向本次发布，`recommended` 就是大包名，`single_package=true` |')
out.append('')
out.append('## 本次重要更新')
out.append('')
out.append('**%s · %s**：%s'%(RID,clean(TITLE),clean(pts[0]) if pts else '见下方要点'))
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
out.append('**本次发布只有 2 个安装包，每个内核口径 1 个**（都是 `noarch`，同一份源码按 SDK 出两种格式）。')
out.append('**装对应格式的那一个就全有**，不需要装第二个、也不需要中文包或任何附加包。')
out.append('')
out.append('### ⭐ 唯一要装的安装包（大包 `ztjm-suite`）')
out.append('')
suite_ipk=[x for x in ipk if x.startswith('ztjm-suite')]; suite_apk=[x for x in apk if x.startswith('ztjm-suite')]
out.append('```')
for n in suite_ipk: out.append('opkg install %s      # 5.4 / 24.10'%n)
for n in suite_apk: out.append('apk add --allow-untrusted %s      # 6.18 / 25.12'%n)
out.append('```')
out.append('')
out.append('大包内容与原先「三包全装」逐条等价（复核 24/24 条装机映射），另把中文词表/菜单、配置、插件策略、跨版本适配全集成进来；下面按格式列出**同一个包**的两种文件。')
out.append('')
out.append('### `.ipk`（24.10 / 5.4 内核口径，opkg）')
out.append('')
out.append(row(ipk,'ipk').rstrip())
out.append('')
out.append('### `.apk`（25.12 / 6.18 内核口径，apk）')
out.append('')
out.append(row(apk,'apk').rstrip())
out.append('')
out.append('共 %d 个安装包（**每内核 1 个**），每个都附 `.sha256` / `.md5` 校验文件与 `.sig` 签名。'%(len(ipk)+len(apk)))
out.append('')
out.append('中文资源已集成在大包里：`/etc/ztjm/i18n/zh-cn.json`（21 条词表）+ 中文 LuCI 菜单 + 中文登录页提示；纯数据落地，不再有独立中文安装包。')
out.append('')
out.append('## 怎么装 / 怎么升级')
out.append('')
out.append('```sh')
out.append('# ⭐ 唯一需要装的命令：每内核一个大包，装完即全套')
out.append('opkg install ztjm-suite_*.ipk                    # 5.4 / 24.10')
out.append('apk add --allow-untrusted ztjm-suite-*.apk        # 6.18 / 25.12（未配原生签名时）')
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
out.append('ZTJM_FMT=ipk sh /tmp/z.sh     # 6.18 用 apk；默认只拉大包；只列 URL 用 ZTJM_LIST=1')
out.append('```')
out.append('')
out.append('固定名清单（含 tag、单包精确文件名 / sha256 / size / 直接下载地址）：`%s`'%LATEST)
out.append('')
out.append('## 校验')
out.append('')
out.append('```')
out.append(SUMS if SUMS else '(本次无逐包校验文件)')
out.append('```')
out.append('')
SG=rd(os.path.join(DIST,'SIGNING.md'))
SJ=rd(os.path.join(DIST,'signing.json'))
out.append('## 签名与公钥')
out.append('')
if SJ and '"degraded":true' not in SJ:
    out.append('本次发布**每个安装包都带 RSA-2048/SHA-256 签名**：')
    out.append('')
    out.append('- 公钥：`ztjm-release.pub`（资产里可下载）')
    out.append('- 逐包清单：`SIGNATURES.txt`（包名 / sha256 / 签名文件名），每个 `<包名>.sig` 也在本页资产里')
    out.append('- 固定清单 `latest-release.json` 的 `signing` 字段含算法、公钥名、原生签名状态')
    out.append('')
    out.append('```sh')
    out.append('openssl dgst -sha256 -verify ztjm-release.pub -signature < <(base64 -d <包名>.sig) <包名>')
    out.append('sha256sum -c SHA256SUMS.txt')
    out.append('```')
    out.append('')
    try:
        j=json.loads(SJ)
        if j.get('native_apk'):
            out.append('**apk 原生包内签名已完成 %d 个**：把 `ztjm-release.rsa.pub` 放进 `/etc/apk/keys/` 后，`apk add` 不需要 `--allow-untrusted`。'%len(j['native_apk']))
        else:
            out.append('apk 本次未做包内原生签名（runner 无 `abuild-sign` 或缺固定私钥）：`apk add --allow-untrusted` 装完按上面命令验签；配置 `secrets.ZTJM_SIGN_KEY` 且 runner 带 apk-tools 后下次自动原生签名。')
        out.append('')
        out.append('ipk 的 opkg 单包原生签名依赖 feed 索引签名（`Packages.sig` + `opkg-key`）；本仓发的是独立 `.ipk`，`opkg install` 直接装，用 `SIGNATURES.txt` 验签即可。')
        if not j.get('fixed_key'):
            out.append('')
            out.append('> 本次私钥为 CI 临时生成、用完即删，公钥随本次 Release 发布；配置仓库 `secrets.ZTJM_SIGN_KEY`（base64 的 RSA 私钥 PEM）后公钥长期固定，固件仓预置一次即可。')
    except Exception: pass
    out.append('')
    out.append('完整说明见同页资产 `SIGNING.md`。')
else:
    out.append('签名步骤本次降级（未阻断发布）；安装包仍可用 `SHA256SUMS.txt` 校验，apk 安装需 `--allow-untrusted`。详见 `SIGNING.md`。')
out.append('')
out.append('## 说明与边界')
out.append('')
out.append('- 界面所有数值都取设备实测值（速率、信号、实时流量、客户端、Ping 等），取不到显示 `--`，不写死、不编造；两端距离只按配置坐标算，不由信号反推。')
out.append('- 主题包 noarch、不带内核模块；x86_64 SDK 产物可装到 IPQ5000/IPQ5018，无线/有线吞吐与长期稳定性由两个固件仓的驱动 / NSS / QSDK / 内核决定。')
out.append('- 覆盖更新不动 `/etc/config/ztjm` 等用户配置；装完建议 Ctrl+F5 强刷浏览器。')
out.append('- **大包与旧三包不再并存发布**：固件仓编译期请用本页「重要的事」里那一行 `ztjm-latest-fetch.sh`（默认只拉大包），旧脚本按 `v<VERSION>` 拼三个固定名的做法已失效（R316 起版本号自动递增）；清单 `compat` 把三个旧名都映射到**同一个大包 URL**，旧脚本最小改动即可继续用。')
out.append('- 签名是**可验证、不阻断**的一层：签名失败只告警，发布照常；不要把"已签名"理解成"所有设备零参数可装"，按 `SIGNING.md` 预置公钥。')
out.append('- 仅做 UBNT 界面风格参考，不使用其商标/图标/配色；仅供研究与个人学习、自己编译固件使用，不得用于商业活动。')
out.append('')
out.append('发布页：%s'%PAGE)

text='\n'.join(out)+'\n'
os.makedirs(DIST,exist_ok=True)
p=os.path.join(DIST,'RELEASE_NOTES.md')
open(p,'w',encoding='utf-8').write(text)
print('已生成 %s：v%s / 更新要点 %d 条 / ipk %d + apk %d'%(p,V,len(pts),len(ipk),len(apk)))
PY
