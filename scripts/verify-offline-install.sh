#!/bin/sh
# ============================================================
# R361 · 自检第 70 项：一键离线安装器 + 更新器离线安全（防回归硬护栏）
#   假 apk/opkg/ip/uci/wget 实桩真跑 ztjm-install-offline.sh 六形态：
#   apk 常规 / ipk 常规 / 公钥预置 / URL 下载+sha / 无包判错 / uci 零写入
#   并静态核：Release 资产、下载页一行命令、首页与日志口径、ztjm-update 恢复源
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,sys,tempfile,subprocess,shutil,hashlib
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd(); INS=os.path.join(R,'scripts','ztjm-install-offline.sh')
T=tempfile.mkdtemp(prefix='ztjm-offline-')
BIN=os.path.join(T,'bin'); os.makedirs(BIN)
PKGS=os.path.join(T,'pkgs'); os.makedirs(PKGS)
KEYS=os.path.join(T,'keys'); os.makedirs(KEYS)
WORK=os.path.join(T,'work'); os.makedirs(WORK)
APK=os.path.join(PKGS,'ztjm-theme-ap-1.0.1-r1.apk')
IPK=os.path.join(PKGS,'ztjm-theme-ap_1.0.1-1_all.ipk')
BODY=b'ZTJM-OFFLINE-STUB-PACKAGE\n'
open(APK,'wb').write(BODY); open(IPK,'wb').write(BODY)
H=hashlib.sha256(BODY).hexdigest()
open(APK+'.sha256','w').write(H+'  ztjm-theme-ap-1.0.1-r1.apk\n')
REPOS=os.path.join(T,'repositories'); REPOS_ORIG='https://downloads.openwrt.org/snapshots/packages/aarch64_cortex-a53/base/packages.adb\n'
open(REPOS,'w').write(REPOS_ORIG)
BAK=os.path.join(T,'repositories.bak'); POSTINST=os.path.join(T,'postinst.sh')

# ---- 命令桩：只记录，不改真实系统 ----
stub='''#!/bin/sh
echo "$0 $*" >> "$T/calls.log"
case "$(basename "$0")" in
  apk|opkg) exit 0 ;;
  uci) echo "$*" | grep -q -- '-q set' && echo "$*" >> "$T/uci.set"; [ "$1" = "-q" ] && [ "$2" = "get" ] && echo dhcp; exit 0 ;;
  ip) echo "    inet 172.10.10.241/22 brd 172.10.10.255 scope global br-lan"; exit 0 ;;
  wget|curl|uclient-fetch)
    o=""; u=""
    while [ $# -gt 0 ]; do case "$1" in -O|-o) o="$2"; shift 2;; -*) shift;; *) u="$1"; shift;; esac; done
    [ -n "$o" ] || exit 1
    case "$u" in
      *.sha256) printf '%s  pkg\\n' "%s" > "$o" ;;
      *) cp "$T/pkgs/ztjm-theme-ap-1.0.1-r1.apk" "$o" ;;
    esac
    exit 0 ;;
esac
exit 0
'''%(H,H)
for n in ['apk','opkg','uci','ip','wget','curl','uclient-fetch']:
    p=os.path.join(BIN,n); open(p,'w').write(stub); os.chmod(p,0o755)
open(POSTINST,'w').write('#!/bin/sh\necho ran > "$T/postinst.ran"\nexit 0\n'); os.chmod(POSTINST,0o755)
ENV=dict(os.environ,ZTJM_INSTALL_PATH=BIN+':/usr/sbin:/usr/bin:/sbin:/bin',T=T,
         ZTJM_APK_REPOS=REPOS,ZTJM_APK_KEYS=KEYS,ZTJM_POSTINST=POSTINST,
         ZTJM_INSTALL_WORK=WORK,ZTJM_APK_REPOS_BAK=BAK)

def run(args,extra=None):
    e=dict(ENV); e.update(extra or {})
    return subprocess.run(['sh',INS]+args,capture_output=True,text=True,env=e)
def calls(): return rd(os.path.join(T,'calls.log')) if os.path.exists(os.path.join(T,'calls.log')) else ''
def reset():
    for f in ['calls.log','uci.set','postinst.ran']:
        p=os.path.join(T,f); os.path.exists(p) and os.remove(p)
    open(REPOS,'w').write(REPOS_ORIG)
    os.path.exists(BAK) and os.remove(BAK)
    for f in os.listdir(KEYS): os.remove(os.path.join(KEYS,f))
    for f in os.listdir(WORK):
        p=os.path.join(WORK,f); os.path.isdir(p) and shutil.rmtree(p) or (os.path.exists(p) and os.remove(p))

# ---- 形态 1：apk 常规 ----
reset(); r=run([APK]); c=calls()
chk(r.returncode==0,'桩 1：apk 形态安装器退出 0')
chk('--no-cache --allow-untrusted' in c and APK in c,'桩 1：apk 参数含 --no-cache --allow-untrusted + 本地包路径')
chk(rd(REPOS)==REPOS_ORIG,'桩 1：/etc/apk/repositories 装完完整恢复（不永久清空）')
chk(os.path.isfile(BAK) and rd(BAK)==REPOS_ORIG,'桩 1：长期备份 repositories.bak 只留一份且内容正确')
chk(not os.path.isfile(os.path.join(T,'postinst.ran')) and '装后自检' in r.stdout,'桩 1：R408 不再补跑历史收敛链，改跑 11 文件装后自检')
chk(not os.path.exists(os.path.join(T,'uci.set')),'桩 1：零 uci -q set 调用（不写用户配置）')
chk(all(k in r.stdout for k in ['/ztjm.html','13 段真值','不写 uci','sysauth']),'桩 1：装完必读为 R408 现行口径（入口/真值/不写 uci/后台登录）')
chk('不碰口令' in r.stdout and '不做模式切换' in r.stdout,'桩 1：装完必读明确不碰口令、不做模式切换')

# ---- 形态 2：ipk 常规 ----
reset(); r=run([IPK]); c=calls()
chk(r.returncode==0 and 'opkg install '+IPK in c and '--force-overwrite' not in c,
    '桩 2：ipk 形态 opkg install 零参数一次成功（R393 起包内不含 /www/index.html，零 clash，不再 --force-overwrite）')
chk(rd(REPOS)==REPOS_ORIG and not os.path.exists(BAK),'桩 2：ipk 形态不动 repositories')
chk('装后自检' in r.stdout and not os.path.isfile(os.path.join(T,'postinst.ran')),'桩 2：ipk 形态同样只跑装后自检')

# ---- 形态 3：公钥预置 ----
reset(); PUB=os.path.join(PKGS,'ztjm-release.rsa.pub'); open(PUB,'w').write('STUB-PUBKEY\n')
r=run([APK]); c=calls()
chk(os.path.isfile(os.path.join(KEYS,'ztjm-release.rsa.pub')) and '已预置公钥' in r.stdout,
    '桩 3：随包公钥预置进 /etc/apk/keys/ 且明确回显')
chk(rd(REPOS)==REPOS_ORIG,'桩 3：公钥形态仍恢复源')

# ---- 形态 4：URL 下载 + sha 校验 ----
reset(); os.remove(PUB)
r=run(['https://github.com/gggbin2026/AP-WDS-ZTJM/releases/latest/download/ztjm-theme-ap-1.0.1-r1.apk'])
chk(r.returncode==0 and 'SHA256 校验通过' in r.stdout,'桩 4：URL 形态拉包 + 同名 sha256 资产校验通过')
chk(os.path.isfile(os.path.join(WORK,'ztjm-theme-ap-1.0.1-r1.apk')),'桩 4：URL 包落到工作目录')
chk(rd(REPOS)==REPOS_ORIG,'桩 4：URL 形态仍恢复源')

# ---- 形态 5：无包明确报错 ----
reset(); d=os.path.join(T,'empty'); os.makedirs(d)
r=subprocess.run(['sh',INS],capture_output=True,text=True,env=dict(ENV,HOME=T),cwd=d)
chk(r.returncode!=0 and '找不到模式包' in (r.stdout+r.stderr),'桩 5：无包时明确报错、非零退出')
chk(rd(REPOS)==REPOS_ORIG,'桩 5：失败路径不遗留停用源')

# ---- 形态 6：自动扫描 /tmp 之外的显式目录 ----
reset(); r=run([]); chk(r.returncode!=0 or '安装包:' in r.stdout,'桩 6：不带参数时走自动扫描分支')

# ---- 形态 7：repositories.d 有额外源时也一并停用并恢复 ----
reset(); RD=os.path.join(T,'repositories.d'); os.makedirs(RD)
open(os.path.join(RD,'extra.list'),'w').write('https://flyfish-go.github.io/H3C-Magic-NSS/v0.1.0-pre.8/packages.adb\n')
e=dict(ENV,ZTJM_APK_REPOSD=RD)
r=subprocess.run(['sh',INS,APK],capture_output=True,text=True,env=e)
chk(r.returncode==0 and 'repositories.d 一并备份' in r.stdout,'桩 7：repositories.d 存在时安装期一并暂存并回显')
chk(os.path.isfile(os.path.join(T,'repositories.d','extra.list')) and os.path.isdir(RD),
    '桩 7：repositories.d 装完完整恢复（不丢额外源）')
chk(rd(REPOS)==REPOS_ORIG,'桩 7：主 repositories 同样恢复')
chk('安装期停用 feed 索引拉取' in r.stdout,'桩 7：明确回显安装期停用索引')

# ---- 静态口径 ----
YML=rd('.github/workflows/release.yml'); GN=rd('scripts/gen-release-notes.sh'); RM=rd('README.md'); LG=rd('修改日志.md')
chk('R266/dist/ztjm-install-offline.sh' in YML and 'ztjm-install-offline.sh.sha256' in YML,
    '发布步：安装器 + sha256 作为 Release 资产上传')
chk('sh /tmp/ztjm-install-offline.sh' in GN and 'UNTRUSTED' in GN and 'packages.adb' in GN,
    '下载页：一行命令 + feed warning / UNTRUSTED 说明齐')
chk('sh /tmp/ztjm-install-offline.sh' in RM and '## R361' in LG,'首页与唯一日志同口径')
UPD=rd('package/ztjm-role/files/usr/sbin/ztjm-update')
chk('--no-cache --allow-untrusted' in UPD and 'cp -f "$RB" "$REPOS"' in UPD,
    'ztjm-update：覆盖更新离线安全且成功/失败都恢复源')
chk('24. 自行安装不许退回' in LG and '第 70 项护栏' in LG,'日志：防改错第 24 条 + 第 70 项护栏')
print()
shutil.rmtree(T,ignore_errors=True)
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R408 现行实桩通过：一键安装器 7 形态（三模式包名 / 零 clash / 信任锚 / repositories.d）+ 发布/下载页/更新器/日志口径全部可复验')
PY
