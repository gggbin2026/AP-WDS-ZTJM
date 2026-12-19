#!/bin/sh
# ============================================================
# R314 · 一键「清空重建」：把清空重建全包原样落到目标仓库工作区
# ------------------------------------------------------------
# 用法：
#   sh scripts/rebuild-from-package.sh --zip R314-xxx.zip                 # 默认 dry-run，只列不删
#   sh scripts/rebuild-from-package.sh --zip R314-xxx.zip --apply         # 真正清空并重建
#   sh scripts/rebuild-from-package.sh --zip R314-xxx.zip --target /path/repo --apply
#   sh scripts/rebuild-from-package.sh --zip R314-xxx.zip --apply --check # 重建后跑自检与校验和
#
# 铁律（与 cleanup-logs.sh 同风格）：
#  ① 默认 dry-run；没有 --apply 一个字节都不动；
#  ② 只清【工作区文件与目录】，**绝不碰 .git**（历史/分支/远端全保留）；
#  ③ 目标必须含 .git 或 VERSION 标记，否则拒绝（防清空家目录/空目录）；
#  ④ zip 内路径穿越/绝对路径一律拒绝；解压前先校验"门面契约"文件齐；
#  ⑤ --check 时跑 sha256sum -c 与 scripts/local-check.sh，任一失败报红。
# ============================================================
set -u
python3 - "$@" <<'PY'
import sys,os,zipfile,shutil,subprocess,hashlib
A=sys.argv[1:]
def opt(k,d=None):
    for i,x in enumerate(A):
        if x==k and i+1<len(A): return A[i+1]
    return d
Z=opt('--zip'); T=opt('--target',os.getcwd()); APPLY='--apply' in A; CHECK='--check' in A
def die(m): print('🔴 '+m); sys.exit(1)
def executable(p):
    # 包内可执行类：shell 脚本 / init.d / uci-defaults / sbin / CGI / rpcd
    if p.endswith(('.sh','.cgi')): return True
    for k in ('/usr/sbin/','/usr/bin/','/usr/libexec/','/etc/init.d/',
              '/etc/uci-defaults/','/www/cgi-bin/','/lib/upgrade/keep.d/'):
        if k in p: return True
    return p.endswith(('ztjm-update','ztjm-role','ztjm-data','rpcd/ztjm'))
if not Z or not os.path.isfile(Z): die('缺 --zip 或文件不存在: %s'%(Z or '空'))
T=os.path.abspath(T)
if not os.path.isdir(T): die('目标目录不存在: '+T)
if not (os.path.isdir(os.path.join(T,'.git')) or os.path.isfile(os.path.join(T,'VERSION'))):
    die('目标不像本仓工作区（缺 .git 与 VERSION），拒绝清空: '+T)
try: z=zipfile.ZipFile(Z)
except Exception as e: die('不是有效 zip: %s'%str(e)[:100])
names=z.namelist()
for n in names:
    if n.startswith('/') or '..' in n.split('/') or '\\' in n:
        die('zip 含危险路径，拒绝: '+n)
MUST=['VERSION','README.md','界面更新记录.md','配置清单.md','修改日志.md','核验报告.md',
      'SHA256SUMS.txt','全包内容清单.txt','清空重建说明.md','scripts/local-check.sh',
      'scripts/cleanup-logs.sh','scripts/ztjm-latest-fetch.sh','scripts/rebuild-from-package.sh',
      '.github/workflows/release.yml']
miss=[m for m in MUST if m not in names]
if miss: die('包缺门面/护栏契约文件: '+', '.join(miss))
imgs=[n for n in names if n.startswith('docs/screenshots/') and n.endswith('.png')]
if len(imgs)<8: die('包内效果图不足 8 张: %d'%len(imgs))
# 目标工作区清单（不含 .git 及其内部）
todel=[]
for dp,dns,fns in os.walk(T):
    if '.git' in dns: dns.remove('.git')
    for f in fns: todel.append(os.path.join(dp,f))
for d in sorted(dns for dp,dns,fns in os.walk(T) if dp==T): pass
todirs=sorted((os.path.join(T,d) for d in os.listdir(T) if d!='.git' and os.path.isdir(os.path.join(T,d))),
              key=len,reverse=True)
print('# 清空重建报告')
print('# 包:   %s (%d 文件, %.2f MB)'%(os.path.basename(Z),len(names),os.path.getsize(Z)/1024/1024))
print('# 目标: %s'%T)
print('# 模式: %s | 保留 .git: 是'%('APPLY' if APPLY else 'DRY-RUN'))
print('# 将清空: %d 个文件 / %d 个顶层目录'%(len(todel),len(todirs)))
print('# 将写入: %d 个文件（含 %d 张效果图）'%(len(names),len(imgs)))
print('# 契约校验: %d/%d 全齐 | 路径穿越: 0'%(len(MUST),len(MUST)))
if not APPLY:
    print('# DRY-RUN 结束：未删任何文件；加 --apply 才执行'); sys.exit(0)
n=0
for p in todel:
    try: os.remove(p); n+=1
    except Exception as e: die('删除失败 %s: %s'%(p,str(e)[:80]))
for d in todirs:
    shutil.rmtree(d,ignore_errors=True)
print('已清空工作区 %d 文件（.git 保留）'%n)
for m in z.infolist():
    p=os.path.join(T,m.filename)
    if m.is_dir(): os.makedirs(p,exist_ok=True); continue
    os.makedirs(os.path.dirname(p) or T,exist_ok=True)
    with open(p,'wb') as o: o.write(z.read(m))
    # ★ R314：zip 默认 644 会丢执行位，落地后按归档记录 + 路径规则恢复
    mode=(m.external_attr>>16)&0o777
    if executable(m.filename): mode=0o755
    if mode: os.chmod(p,mode)
print('已写入 %d 文件（脚本执行位已恢复）'%len(names))
if CHECK:
    r=subprocess.run('sha256sum -c SHA256SUMS.txt',shell=True,cwd=T,capture_output=True,text=True)
    ok=r.returncode==0
    tail=(r.stdout.strip().splitlines()[-1] if r.stdout.strip() else '无输出')
    print(('OK  ' if ok else '🔴 校验和失败 ')+tail)
    if not ok: die('sha256sum -c 未全过: '+r.stderr.strip()[:200])
    r2=subprocess.run('sh scripts/local-check.sh',shell=True,cwd=T,capture_output=True,text=True)
    print(r2.stdout.strip().splitlines()[-1] if r2.stdout.strip() else '自检无输出')
    if r2.returncode!=0: die('local-check.sh 未通过')
v=open(os.path.join(T,'VERSION'),encoding='utf-8').read().strip()
print('✅ 清空重建完成：v%s / %d 文件 / .git 历史保留'%(v,len(names)))
PY
