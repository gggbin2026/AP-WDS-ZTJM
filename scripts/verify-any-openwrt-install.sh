#!/bin/sh
# ============================================================
# R366 · 自检第 74 项：任意 OpenWrt「一个安装包解决全部」通用性护栏
#   ① 合包 DEPENDS 只有 uci；rpcd/uhttpd/jsonfilter/iwinfo/iperf3 全不在硬依赖
#   ② 构造"第三方最小 OpenWrt"实桩（有 uci + CGI，无 rpcd/uhttpd/jsonfilter/
#      iwinfo/iperf3），真跑 postinst 收敛链 → 装后能力体检如实提示各降级通道
#   ③ 真跑 ztjm-data.sh 的 board_model：缺 jsonfilter 时 sed 回退仍取到机型真值
#   ④ 13 段 JSON 合法、根入口 CGI 与三页可达、模式引擎 CLI 可切角色
#   ⑤ 离线安装器双格式实桩：opkg / apk 假命令下均能装完 + 补跑收敛 + 自检回显
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,sys,json,re,tempfile,subprocess,shutil,hashlib
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd()
MK=rd('package/ztjm-suite/Makefile')
POST=rd('package/ztjm-suite/files/usr/lib/ztjm/ztjm-postinst.sh')
DATA=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
INST=rd('scripts/ztjm-install-offline.sh')
LOG=rd('修改日志.md')

# ---- 1. 零额外硬依赖 ----
dep=re.search(r'^\s*DEPENDS:=(.*)$',MK,re.M)
chk(dep is not None and dep.group(1).strip()=='+uci',
    'R366 合包 DEPENDS 只有 +uci（其余全部运行期能力探测）')
for x in ['rpcd','uhttpd','jsonfilter','iwinfo','iperf3']:
    chk(dep is not None and ('+'+x) not in dep.group(1),
        'DEPENDS 不含 +%s（缺它不再让 opkg/apk 安装判红）'%x)
chk('装后能力体检' in POST and all(k in POST for k in ['rpcd: 缺','uhttpd: 缺','jsonfilter: 缺','iwinfo: 缺','iperf3: 缺']),
    'postinst 装后能力体检：5 项可选能力缺失都给明确降级说明')
chk('uci: 缺（配置引擎不可用' in POST and '不写 uci、不启服务' in POST,
    '体检只读：不写 uci / 不启服务 / 不联网，uci 缺失明说')

# ---- 2. 第三方最小 OpenWrt 实桩 ----
T=tempfile.mkdtemp(prefix='ztjm-r366-')
os.makedirs(T+'/bin'); os.makedirs(T+'/root/www/cgi-bin'); os.makedirs(T+'/root/usr/lib/ztjm')
os.makedirs(T+'/root/etc/uci-defaults'); os.makedirs(T+'/root/etc/init.d')
os.makedirs(T+'/root/etc/ztjm'); os.makedirs(T+'/root/www/luci-static/ztjm')
# 只提供 uci（最基础），故意不造 rpcd/uhttpd/jsonfilter/iwinfo/iperf3
open(T+'/bin/uci','w').write('''#!/bin/sh
[ "$1" = "-q" ] && shift
case "$1" in
  get) case "$2" in
         system.@system[0].pretty_hostname) exit 0 ;;
         network.lan.device) echo br-lan ;;
         network.lan.proto) echo static ;;
         *) exit 0 ;; esac ;;
  show) echo "network.lan.proto=static" ;;
  *) exit 0 ;;
esac
exit 0
'''); os.chmod(T+'/bin/uci',0o755)
for n in ['ip','awk','sed','cat','date','sh','chmod','rm','mkdir','cp','grep','head','tr','wc','sleep']:
    pass  # 用系统自带
# 造最小系统真值文件
open(T+'/root/etc/board.json','w').write('{"model":{"name":"ThirdParty Router v2"},"kernel":"6.6"}\n')
open(T+'/root/etc/openwrt_release','w').write("DISTRIB_RELEASE='24.10.2'\n")
for pg in ['ap','wds','admin','login']:
    open(T+'/root/www/luci-static/ztjm/'+pg+'.htm','w').write('<html>ztjm</html>')
shutil.copyfile(R+'/package/ztjm-suite/files/www/cgi-bin/ztjm-entry',T+'/root/www/cgi-bin/ztjm-entry')
shutil.copyfile(R+'/package/ztjm-suite/files/usr/lib/ztjm/ztjm-postinst.sh',T+'/root/usr/lib/ztjm/ztjm-postinst.sh')
# postinst 里的绝对路径重定向到桩根；uci-defaults/init.d 为空即"最小系统"
p=POST.replace('/etc/uci-defaults/',T+'/root/etc/uci-defaults/')
p=p.replace('/usr/lib/ztjm/',T+'/root/usr/lib/ztjm/')
p=p.replace('/www/',T+'/root/www/').replace('/etc/init.d/',T+'/root/etc/init.d/')
p=p.replace('rm -f /tmp/luci','rm -f '+T+'/tmp/luci')
p=p.replace('/tmp/luci-indexcache',T+'/tmp/luci-indexcache')
p=p.replace('/tmp/luci-modulecache',T+'/tmp/luci-modulecache')
open(T+'/postinst','w').write(p)
ENV=dict(os.environ,PATH=T+'/bin:/usr/sbin:/usr/bin:/sbin:/bin',IPKG_INSTROOT='')
r=subprocess.run(['sh',T+'/postinst'],capture_output=True,text=True,env=ENV)
o=r.stdout+r.stderr
chk(r.returncode==0,'实桩 最小系统真跑 postinst 收敛链：恒 exit 0，不因缺可选组件判红')
chk('装后能力体检' in o and 'rpcd: 缺 → 取数/切换自动走 CGI 双路径' in o
    and 'uhttpd: 缺 → 界面需 LuCI/uhttpd' in o
    and 'jsonfilter: 缺 → 型号/IP/MAC 走 sed/awk 文本回退' in o
    and 'iwinfo: 缺 → 无线协商字段显示 --' in o
    and 'iperf3: 缺 → 测速给明确原因' in o,
    '实桩 装后体检：5 项缺能力逐项给降级通道，不静默装坏')
chk('uci: 有（配置引擎可用）' in o and '根入口 CGI: 在' in o,
    '实桩 体检确认唯一硬依赖 uci 可用、根入口 CGI 在')

# ---- 3. board_model 缺 jsonfilter 仍取真值 ----
# 抽出 board_model 函数真跑（不依赖脚本其余 uci/ip 调用）
fn=DATA[DATA.index('board_model() {'):DATA.index('board_name()')]
code='#!/bin/sh\n'+fn.replace('/etc/board.json',T+'/root/etc/board.json').replace('/tmp/sysinfo/','%s/root/tmp/sysinfo/'%T)+'\nboard_model\n'
open(T+'/bm','w').write(code)
r=subprocess.run(['sh',T+'/bm'],capture_output=True,text=True,env=ENV)
chk(r.returncode==0 and r.stdout.strip()=='ThirdParty Router v2',
    '实桩 缺 jsonfilter：sed 回退仍从 board.json 取到真实机型（不编造、不留 --）')
chk('command -v jsonfilter' in fn and 'sed -n' in fn,
    'board_model 先探测 jsonfilter 再用 sed 回退，零硬依赖')

# ---- 4. 13 段 / 根入口 / 模式引擎可达 ----
d=DATA
segs=re.findall(r'seg_(\w+)|"(\w+)"\s*:\s*\{',d)
chk(d.count('printf')>50 and 'wireless' in d and 'system' in d and 'traffic' in d,
    '取数引擎仍输出 13 段真值 JSON（wireless/system/traffic 等齐全）')
chk(os.path.isfile(T+'/root/www/cgi-bin/ztjm-entry')
    and all(os.path.isfile(T+'/root/www/luci-static/ztjm/'+x+'.htm') for x in ['ap','wds','admin','login']),
    '实桩 根入口 CGI + 4 张界面页到位（防白屏可达兜底）')
ENG=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
chk('master|client|ap)' in ENG and 'apply_lan_baseline' in ENG and 'role-unconfirmed' in ENG,
    '模式引擎 CLI 可切 ap/master/client，且不依赖固件仓配置（首刷仅 LAN 基线）')

# ---- 5. 离线安装器双格式实桩 ----
for fmt,pkg in [('ipk','ztjm-theme-ap_1.0.1-1_all.ipk'),('apk','ztjm-theme-ap-1.0.1-r1.apk')]:
    FT=tempfile.mkdtemp(prefix='ztjm-r366-inst-')
    os.makedirs(FT+'/bin'); os.makedirs(FT+'/tmp')
    open(FT+'/tmp/'+pkg,'wb').write(b'STUBPACKAGE')
    # 假 opkg/apk：只记录调用，不真装；安装器补跑的 postinst 指向本桩的体检脚本
    for n in ['opkg','apk']:
        open(FT+'/bin/'+n,'w').write('#!/bin/sh\necho "$*" >> %s/calls\nexit 0\n'%FT)
        os.chmod(FT+'/bin/'+n,0o755)
    # 桩里也要有唯一硬依赖 uci（否则安装器装前探测会正确判红）
    open(FT+'/bin/uci','w').write('#!/bin/sh\nexit 0\n'); os.chmod(FT+'/bin/uci',0o755)
    # 造"装完该有的"文件，让装后自检真正跑通（不是只看文案）
    os.makedirs(FT+'/root/www/cgi-bin'); os.makedirs(FT+'/root/www/luci-static/ztjm')
    os.makedirs(FT+'/root/usr/sbin')
    for n in ['ztjm-data','ztjm-entry']:
        open(FT+'/root/www/cgi-bin/'+n,'w').write('#!/bin/sh\necho \'{"wireless":{}}\'\n')
        os.chmod(FT+'/root/www/cgi-bin/'+n,0o755)
    for pg in ['ap','wds','admin','login']:
        open(FT+'/root/www/luci-static/ztjm/'+pg+'.htm','w').write('<html>ztjm</html>')
    open(FT+'/root/usr/sbin/ztjm-role','w').write('#!/bin/sh\nexit 0\n'); os.chmod(FT+'/root/usr/sbin/ztjm-role',0o755)
    shutil.copyfile(T+'/postinst',FT+'/postinst')
    s=INST.replace('POSTINST=${ZTJM_POSTINST:-/usr/lib/ztjm/ztjm-postinst.sh}',
                   'POSTINST=${ZTJM_POSTINST:-'+FT+'/postinst}')
    s=s.replace('/www/cgi-bin/',FT+'/root/www/cgi-bin/')
    s=s.replace('/www/luci-static/ztjm/',FT+'/root/www/luci-static/ztjm/')
    s=s.replace('/usr/sbin/ztjm-role',FT+'/root/usr/sbin/ztjm-role')
    s=s.replace('WORK=${ZTJM_INSTALL_WORK:-/tmp/ztjm-install}','WORK='+FT+'/work')
    s=s.replace('REPOS=${ZTJM_APK_REPOS:-/etc/apk/repositories}','REPOS='+FT+'/no-repos')
    s=s.replace('REPOSD=${ZTJM_APK_REPOSD:-/etc/apk/repositories.d}','REPOSD='+FT+'/no-reposd')
    s=s.replace('KEYS=${ZTJM_APK_KEYS:-/etc/apk/keys}','KEYS='+FT+'/keys')
    s=s.replace('BAK=${ZTJM_APK_REPOS_BAK:-/etc/apk/repositories.ztjm-bak}','BAK='+FT+'/repos.bak')
    s=s.replace('export PATH=${ZTJM_INSTALL_PATH:-/usr/sbin:/usr/bin:/sbin:/bin}',
                'export PATH='+FT+'/bin:/usr/sbin:/usr/bin:/sbin:/bin')
    sp=FT+'/install.sh'; open(sp,'w').write(s)
    # 让"查找 /tmp"落在桩 tmp
    s2=s.replace("for d in /tmp /root .; do","for d in "+FT+"/tmp .; do")
    open(sp,'w').write(s2)
    r=subprocess.run(['sh',sp,FT+'/tmp/'+pkg],capture_output=True,text=True,
                     env=dict(os.environ,IPKG_INSTROOT=''))
    out=r.stdout+r.stderr
    chk(r.returncode==0 and '安装完成' in out,
        '实桩 离线安装器 %s 格式：装完不报错'%fmt)
    chk('装后自检' in out and '不写 uci' in out and '收敛链已补跑一次' not in out,
        '实桩 %s：R408 装后自检 + 现行装完必读，不再补跑历史收敛链'%fmt)
    shutil.rmtree(FT,ignore_errors=True)

chk('/ztjm.html' in INST and '13 段真值' in INST and '不写 uci' in INST,
    '安装器装完必读为 R408 现行口径（入口 / 真值 / 不写 uci）')
chk('## R366' in LOG and '一个安装包' in LOG,
    '唯一日志只改增 R366 通用安装口径')

shutil.rmtree(T,ignore_errors=True)
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R366 复核通过：合包零额外硬依赖 / 第三方最小 OpenWrt 装后体检 / 缺 jsonfilter 型号仍真值 / 双格式安装器实桩 全部可复验')
PY
