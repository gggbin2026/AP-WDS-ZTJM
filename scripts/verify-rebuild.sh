#!/bin/sh
# ============================================================
# R314 · 一键清空重建脚本 逐项复核（只读断言 + 临时目录桩，不改仓库/不联网）
# 把"默认 dry-run / 保留 .git / 目标校验 / 包契约 / 路径穿越拒绝 / --check"变成可复验断言
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,zipfile,shutil,hashlib,tempfile,subprocess,pathlib
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return pathlib.Path(p).read_text(encoding='utf-8',errors='replace')
SC=rd('scripts/rebuild-from-package.sh'); DOC=rd('清空重建说明.md'); RM=rd('README.md')
CL=rd('scripts/cleanup-logs.sh'); LC=rd('scripts/local-check.sh')

for k in ['--zip','--target','--apply','--check','DRY-RUN','保留 .git','路径穿越','执行位',
          'sha256sum -c','scripts/local-check.sh','VERSION','docs/screenshots/']:
    chk(k in SC, '重建脚本含护栏/契约：'+k)
chk('## 一键清空重建' in RM and '清空重建说明.md' in RM and 'rebuild-from-package.sh' in RM,
    'README 门面含清空重建入口与说明')
chk('清空重建说明.md' in CL and 'docs/*' in CL, '清理器白名单保护清空重建说明')
chk('== 33.' in LC and 'verify-rebuild.sh' in LC, '自检第 33 项调用复核脚本')
chk(subprocess.run(['sh','-n','scripts/rebuild-from-package.sh']).returncode==0, '重建脚本 sh -n 通过')

# ---- 构造自洽的最小全包 zip（自身生成匹配校验和，不依赖仓库当前 SHA256SUMS） ----
MUST=['VERSION','README.md','界面更新记录.md','配置清单.md','修改日志.md','核验报告.md',
      '全包内容清单.txt','清空重建说明.md','scripts/cleanup-logs.sh','scripts/ztjm-latest-fetch.sh',
      'scripts/rebuild-from-package.sh','.github/workflows/release.yml']
IMGS=sorted(glob.glob('docs/screenshots/*.png'))
assert len(IMGS)>=8
with tempfile.TemporaryDirectory() as t:
    Z=os.path.join(t,'pkg.zip'); TGT=os.path.join(t,'repo'); os.makedirs(TGT)
    payload={}
    for p in MUST: payload[p]=open(p,'rb').read()
    for p in IMGS: payload[p]=open(p,'rb').read()
    payload['scripts/local-check.sh']=('#!/bin/sh\necho "== 自检通过 =="\nexit 0\n').encode('utf-8')
    lines=[]
    for p,b in sorted(payload.items()): lines.append('%s  %s'%(hashlib.sha256(b).hexdigest(),p))
    payload['SHA256SUMS.txt']=('\n'.join(lines)+'\n').encode()
    with zipfile.ZipFile(Z,'w',zipfile.ZIP_DEFLATED) as z:
        for p,b in payload.items():
            zi=zipfile.ZipInfo(p); zi.external_attr=(0o755 if p.endswith('.sh') else 0o644)<<16
            z.writestr(zi,b)
    # 目标：像本仓的旧工作区（含 .git 与历轮冗余）
    os.makedirs(TGT+'/.git'); open(TGT+'/.git/HEAD','w').write('ref: refs/heads/main\n')
    open(TGT+'/VERSION','w').write('1.0.1\n')
    open(TGT+'/R283-补丁包.zip','w').write('old')
    open(TGT+'/ci.log','w').write('old')
    os.makedirs(TGT+'/changes'); open(TGT+'/changes/R297.diff','w').write('old')
    SCRIPT='scripts/rebuild-from-package.sh'
    def run(*a): return subprocess.run(['sh',SCRIPT,*a],capture_output=True,text=True)
    d=run('--zip',Z,'--target',TGT)
    chk('DRY-RUN' in d.stdout and '未删任何文件' in d.stdout and os.path.exists(TGT+'/R283-补丁包.zip'),
        '桩：默认 dry-run 一个字节不删')
    a=run('--zip',Z,'--target',TGT,'--apply','--check')
    chk('清空重建完成' in a.stdout, '桩：--apply 完成重建（'+a.stdout.strip().splitlines()[-1]+'）')
    chk(not os.path.exists(TGT+'/R283-补丁包.zip') and not os.path.exists(TGT+'/ci.log') and not os.path.exists(TGT+'/changes'),
        '桩：历轮冗余与旧目录被清空')
    chk(os.path.isfile(TGT+'/.git/HEAD') and open(TGT+'/.git/HEAD').read().startswith('ref:'),
        '桩：.git 历史完好保留')
    chk(os.path.isfile(TGT+'/README.md') and os.path.isfile(TGT+'/清空重建说明.md')
        and len(glob.glob(TGT+'/docs/screenshots/*.png'))>=8, '桩：门面/说明/效果图全部落地')
    chk('OK' in a.stdout and '自检通过' in a.stdout, '桩：--check 跑校验和与自检全过')
    chk(os.access(TGT+'/scripts/rebuild-from-package.sh',os.X_OK)
        and os.access(TGT+'/scripts/local-check.sh',os.X_OK),
        '桩：脚本执行位落地（zip 权限不丢）')
    # 危险 zip
    BAD=os.path.join(t,'bad.zip')
    with zipfile.ZipFile(BAD,'w') as z: z.writestr('../evil','x'); z.writestr('VERSION','1.0.1')
    b=run('--zip',BAD,'--target',TGT,'--apply')
    chk('危险路径' in b.stdout, '桩：路径穿越 zip 被拒')
    # 非本仓目标
    EMPTY=os.path.join(t,'empty'); os.makedirs(EMPTY)
    e=run('--zip',Z,'--target',EMPTY,'--apply')
    chk('不像本仓工作区' in e.stdout, '桩：非本仓目标被拒')
    # 缺契约文件的包
    THIN=os.path.join(t,'thin.zip')
    with zipfile.ZipFile(THIN,'w') as z: z.writestr('VERSION','1.0.1')
    c=run('--zip',THIN,'--target',TGT,'--apply')
    chk('包缺门面/护栏契约文件' in c.stdout, '桩：缺契约文件的包被拒')

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R314 复核通过：一键清空重建 / 五重护栏 / 门面契约 / 保留 .git 全部可复验')
PY
