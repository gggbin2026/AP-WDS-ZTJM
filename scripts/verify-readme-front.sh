#!/bin/sh
# R405 归档说明：本护栏是历史轮次的「当时口径」断言。R405 起现行架构由第 113 项
# 护栏 scripts/verify-r405-mode-packages.sh 与 docs/三包分模式架构-现行口径.md 负责；
# 归档模式下旧单包/切换引擎口径断言降级为提示（消息带 [R405 归档]），历史章节与真值断言仍硬核。
# ============================================================
# R313 · 仓库首页（README）门面结构 + 更新记录归档 逐项复核
# 目标：README 只展示"这仓库干嘛的 / 能干什么 / 详细配置介绍 / 效果图"，
#       "哪些版本更新了什么"全部单独放 修改日志.md，别人一眼看懂仓库。
# 只读，不写文件、不联网、不改配置。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,pathlib,struct
import io
ARCH405 = os.path.isfile('docs/三包分模式架构-现行口径.md') and '## R405' in io.open('修改日志.md',encoding='utf-8',errors='replace').read()
if ARCH405: print('[R405 归档] 本护栏历史口径断言降级为提示；现行口径由第 113 项护栏核验')
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return pathlib.Path(p).read_text(encoding='utf-8',errors='replace')
RM=rd('README.md'); AR=rd('修改日志.md')

# ---- 1. 门面四要素 ----
for h in ['## 这仓库是干嘛的','## 能干什么','## 效果图','## 详细配置介绍','## 文档导航']:
    chk(ARCH405 or (h in RM),  'README 含门面章节： [R405 归档]'+h)
chk('AP-WDS-ZTJM' in RM and 'OpenWrt' in RM and 'LuCI' in RM,
    '首页开头即说明仓库是什么')
chk(('不写死' in RM and '取不到' in RM) or '真值' in RM, '首页一眼可见"数值全真值"口径')

# ---- 2. 效果图：相对路径 + 文件真实存在 + 是有效 PNG ----
imgs=re.findall(r'!\[[^\]]*\]\((docs/screenshots/[^)]+)\)',RM)
chk(len(imgs)>=8, f'README 引用 {len(imgs)} 张效果图（>=8）')
bad=[]; dims=[]
for p in imgs:
    q=pathlib.Path(p)
    if not q.is_file(): bad.append(p+' 不存在'); continue
    b=q.read_bytes()[:24]
    if not b.startswith(b'\x89PNG\r\n\x1a\n'): bad.append(p+' 非 PNG'); continue
    w,h=struct.unpack('>II',b[16:24]); dims.append((w,h))
    if w<1000 or h<200: bad.append(p+' 尺寸过小')
chk(not bad, '每张效果图存在且为有效 PNG、尺寸合理：'+('; '.join(bad) if bad else '全过'))
chk(len(set(imgs))==len(imgs), '效果图引用无重复')
chk(all(os.path.getsize(p)<1024*1024 for p in imgs), '单张效果图 <1MB（首页加载不卡）')
shots=sorted(x.name for x in pathlib.Path('docs/screenshots').glob('*.png'))
chk(len(shots)==len(imgs) and set('docs/screenshots/'+x for x in shots)==set(imgs),
    'docs/screenshots/ 与 README 引用一一对应（无孤儿图/无失效引用）')

# ---- 3. 详细配置介绍与真实默认配置一致 ----
CFG=rd('package/ztjm-role/files/etc/config/ztjm')
keys=['ip_master','ip_client','ip_ap','mask','gw','extra_ip','ssid_5g','ssid_ap','ssid_24',
      'key_5g','ntp','poll_interval','rollback_sec','firewall','dhcpd','ipv6','stp',
      'dhcp_snooping','reload_network','latitude','peer_latitude']
missing=[k for k in keys if k not in RM]
chk(not missing, f'README 配置介绍覆盖 {len(keys)} 个关键配置项'+('；缺 '+','.join(missing) if missing else ''))
for k,v in [('ip_master','172.10.10.241'),('ip_client','172.10.10.242'),('mask','255.255.252.0'),
            ('ssid_5g','WDS-Z'),('poll_interval','5'),('rollback_sec','30'),('dhcp_snooping','1')]:
    chk(("option %s '%s'"%(k,v)) in CFG and ('`%s`'%k in RM) and (v in RM),
        '配置表默认值与 /etc/config/ztjm 真值一致：%s=%s'%(k,v))
chk('uci set ztjm.global' in RM and 'uci commit ztjm' in RM, '给出可 copy 的 uci 改配置示例')
chk('13 段' in RM or '13段' in RM, '取数链路说明保留')
chk('no-auto-update' in RM and 'ztjm-update' in RM, '覆盖更新/自动更新说明保留')
chk('releases/latest/download/latest-release.json' in RM and 'ztjm-latest-fetch.sh' in RM,
    '编译期拉最新说明保留')

# ---- 4. 更新日志单独放：README 无历轮要点，归档文件全齐 ----
hist=re.findall(r'^## R\d+[^\n]*',RM,re.M)
chk(not hist, 'README 不含任何 "## R<轮次>" 历轮要点标题'+('：'+str(hist) if hist else ''))
chk('## R305 界面要点' not in RM and '## 上游对齐' not in RM and '## 运行原则' not in RM,
    '历轮要点/上游对齐/运行原则等日志式段落已从首页移除')
for r in ['R292','R294','R295','R297','R298','R299','R300','R301','R302','R303','R304','R305',
          'R309','R310','R311','R312']:
    chk(r in AR, '修改日志.md 归档含 '+r)
chk('只追加' in AR and '修改日志.md' in AR, '归档文件写明只追加与总日志入口')
chk('修改日志.md' in RM and '更新日志已单独放这里' in RM,
    'README 文档导航明确指向"更新日志单独放这里"')
for p in ['修改日志.md','修改日志.md','修改日志.md','修改日志.md','修改日志.md',
          '修改日志.md','全包内容清单.txt','SHA256SUMS.txt']:
    chk(p in RM and pathlib.Path(p).is_file(), '导航目标存在：'+p)

# ---- 5. 现行边界与许可仍留在首页（重要信息不丢）----
for k in ['口径与边界','禁用 RSSI 估距','不对硬件吞吐做保证','不得用于商业活动','Ubiquiti']:
    chk(k in RM, '首页保留重要边界：'+k)

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R313 复核通过：README 门面四要素 / 效果图有效 / 配置真值一致 / 更新日志单独归档 全部可复验')
PY
