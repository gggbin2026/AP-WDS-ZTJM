#!/bin/sh
# ============================================================
# R312 · 最新包契约 / 开机自动更新 / 日志清理器 逐项复核
# 只读断言 + 本地桩（不联网、不改仓库、不装包）
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,subprocess,tempfile,shutil,pathlib
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return pathlib.Path(p).read_text(encoding='utf-8',errors='replace')

CL=rd('scripts/cleanup-logs.sh'); LF=rd('scripts/ztjm-latest-fetch.sh')
WF=rd('.github/workflows/release.yml'); UP=rd('package/ztjm-role/files/usr/sbin/ztjm-update')
INIT=rd('package/ztjm-role/files/etc/init.d/ztjm-role'); RM=rd('README.md'); MK=rd('package/ztjm-role/Makefile')

# ---- 1. 最新包契约 ----
for k in ['latest-release.json','releases/latest/download','ZTJM_LIST','ZTJM_FMT','ZTJM_DEST',
          'sha256','api.github.com/repos/%s/releases/latest','main/VERSION','curl','-fsSL']:
    chk(k in LF, '拉包脚本含：'+k)
chk(LF.count("warn('")>=3 or '回退' in LF, '拉包脚本三路免疫（清单/API/VERSION）')
chk('-r1_all.ipk' in LF and '-r1.apk' in LF, 'VERSION 兜底按 ipk/apk 真实命名规则')
for k in ['latest-release.json','JSONPY','schema','SHA256SUMS.txt','gh release create']:
    chk(k in WF, 'release.yml 含：'+k)
chk('needs.prepare.outputs.version' in WF, '发布版本仍由 prepare 输出决定')
chk('releases/latest/download/latest-release.json' in RM and 'ztjm-latest-fetch.sh' in RM,
    'README 写清固件仓接入方式（固定清单 + 脚本）')
chk('双格式矩阵' in WF or 'fmt: apk' in WF, 'release.yml 双格式矩阵未破坏')

# ---- 2. 开机一次自动更新 ----
chk('boot)' in UP, 'ztjm-update 有 boot 入口')
chk('no-auto-update' in UP and 'exec /usr/sbin/ztjm-update auto' in UP,
    'boot 转 auto + 关闭开关（失败冷却/成功缓存沿用 auto）')
chk('不常驻' in UP and '不用 cron' in UP, '自动更新不常驻、不建 cron（R310 已停 cron）')
chk('ztjm-update boot' in INIT and 'no-auto-update' in INIT and '>/dev/null 2>&1 &' in INIT,
    'init.d 开机一次后台触发，不拖慢开机')
chk('ztjm-update' in MK or '/usr/sbin/ztjm-update' in rd('全包内容清单.txt'), '更新器仍在装机清单内')
# 本地桩：开关关闭不动作；开关不存在则转 auto
with tempfile.TemporaryDirectory() as t:
    s=UP.replace('STATE=/etc/ztjm','STATE='+t+'/state').replace('WORK=/tmp/ztjm-upgrade','WORK='+t+'/work')
    s=s.replace('exec /usr/sbin/ztjm-update auto','echo AUTO_OK')
    os.makedirs(t+'/state'); open(t+'/b.sh','w',encoding='utf-8').write(s)
    # 关闭
    open(t+'/state/no-auto-update','w').write('1')
    r=subprocess.run(['sh',t+'/b.sh','boot'],capture_output=True,text=True)
    chk('自动更新已关闭' in r.stdout and 'AUTO_OK' not in r.stdout, '桩：关闭开关时 boot 不动作')
    os.remove(t+'/state/no-auto-update')
    r=subprocess.run(['sh',t+'/b.sh','boot'],capture_output=True,text=True)
    chk('AUTO_OK' in r.stdout, '桩：默认开启时 boot 转 auto')

# ---- 3. 日志清理器 ----
for k in ['--apply','--keep','--report','DRY-RUN','protected()','referenced()','空目录','幂等',
          '修改日志.md','修改日志.md','修改日志.md','resources-5.4/*','SHA256SUMS.txt']:
    chk(k in CL, '清理器含：'+k)
chk(re.search(r'R\[0-9\]\{2,4\}',CL) is not None or 'R[0-9]{2,4}' in CL,
    '轮次提取严格（RAX3000Q/MR3000DCI 型号数字不误判）')
# 模拟堆积仓库：dry-run → apply → 幂等
with tempfile.TemporaryDirectory() as t:
    root=os.path.join(t,'repo'); os.makedirs(root+'/changes'); os.makedirs(root+'/junk')
    # R341：唯一日志后 3 份"现行文档"在桩里用不同名，保留 ci.log 引用保护样本
    for f,k in [('VERSION','1.0.1\n'),('修改日志.md','# 现行日志 ci.log(引用保护样本)'),('现行报告.md','# 现行报告'),
                ('现行清单.md','# 现行清单'),('README.md','# readme')]: open(root+'/'+f,'w').write(k)
    for i in [283,297,305]:
        open(root+'/R%d-补丁包.zip'%i,'w').write('x')
        open(root+'/效果图R%d-AP-深色.png'%i,'w').write('x')
        open(root+'/changes/R%d.diff'%i,'w').write('x')
    open(root+'/ci.log','w').write('x')
    open(root+'/junk/old.log','w').write('x')
    shutil.copy('scripts/cleanup-logs.sh',root+'/cleanup-logs.sh')
    def run(*a): return subprocess.run(['sh',root+'/cleanup-logs.sh','--root',root,*a],capture_output=True,text=True).stdout
    d=run(); dry_kept=os.path.exists(root+'/R283-补丁包.zip')
    a=run('--apply'); b=run('--apply')
    chk('DRY-RUN' in d, '桩：默认为 dry-run 模式')
    chk('将删除' in d and dry_kept, '桩：dry-run 一个字节不删')
    chk('已删除' in a and not os.path.exists(root+'/R283-补丁包.zip'), '桩：--apply 删除历轮冗余')
    chk(os.path.exists(root+'/修改日志.md') and os.path.exists(root+'/现行报告.md') and os.path.exists(root+'/现行清单.md'),
        '桩：白名单现行文档零误删')
    chk('已删除 0 项' in b, '桩：重复 --apply 收敛为 0（幂等）')
    chk('空目录已移除: junk' in a, '桩：清理变空目录')
    chk('仍被仓库内文件引用' in CL and '仍被仓库内文件引用' in a and os.path.exists(root+'/ci.log'), '桩：引用保护跳过被现行文档引用的日志')

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R312 复核通过：最新包契约 / 开机一次自动更新 / 日志清理器 全部可复验')
PY
