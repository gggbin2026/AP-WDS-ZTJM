#!/bin/sh
# R432 · 发布口径与界面精简护栏
#   ① 下载页时间只认编译时间（buildinfo built_at），绝不回退成"生成/发布时间"
#   ② 版本号每次编译自动递增，标题/标签/latest 清单同源，下载页写明"即最新版本"
#   ③ 界面不再出现"重新分流 / 请重试 / 稍后重试"这类循环感提示
#   ④ 12 份页面副本刷新口径统一为唯一短文案
python3 - <<'PY'
import os,re,glob,hashlib
bad=[]
def chk(c,msg):
    print(('OK   ' if c else 'FAIL ')+msg)
    if not c: bad.append(msg)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
G=rd('scripts/gen-release-notes.sh'); Y=rd('.github/workflows/release.yml'); C=rd('scripts/compute-version.sh')
chk('def build_time()' in G and "发布说明只认编译时间" in G,'下载页时间函数明确只认编译时间')
chk("ZTJM_BUILD_TIME" in G and "SOURCE_DATE_EPOCH" in G and "datetime.now" in G,'编译时间优先 buildinfo → SOURCE_DATE_EPOCH，最后才兜底当前时间')
chk('编译时间：' in G and '生成时间：' not in G and '发布时间：' not in G,'下载页写"编译时间"，无"生成时间/发布时间"')
chk('built_at=' in Y and 'ZTJM_BUILD_TIME' in Y,'workflow 把 built_at（编译时刻）传给下载页生成脚本')
chk('compute-version.sh' in Y and 'github.run_number' in Y and '--title "v${V}"' in Y,'版本号按运行序号递增，Release 标题同源')
chk('即最新版本' in G and '每次编译都不同' in G,'下载页写明每次编译即最新版本号')
chk('MAJMIN="${BASE%.*}"' in C and 'V="${MAJMIN}.${N}"' in C,'compute-version 仍是 主.次.运行序号 三段数字')

pages=[p for p in glob.glob('package/**/*',recursive=True)+glob.glob('resources-5.4/**/*',recursive=True)+glob.glob('resources-6.18/**/*',recursive=True)
       if os.path.isfile(p) and p.endswith(('.htm','.ut','.js')) or (os.path.isfile(p) and 'ztjm-entry' in os.path.basename(p))]
old=['重新分流','请重试','稍后重试','请用新地址重新登录']
hits=[]
for p in pages:
    s=rd(p)
    for w in old:
        if w in s: hits.append((p,w))
chk(not hits,'界面与入口无"重新…／重试"类循环提示 '+str(hits[:3]))
sample=set()
for p in pages:
    if p.endswith(('.htm','.ut')):
        sample.update(x.strip() for x in re.findall(r'随同一次响应刷新[^<]*',rd(p)))
chk(sample=={'随同一次响应刷新'},'页面刷新口径唯一且精简（消歧义）'+str(sample))
print('复核未通过 %d 项：%s'%(len(bad),bad) if bad else 'R432 发布口径与界面精简复核通过')
raise SystemExit(1 if bad else 0)
PY
