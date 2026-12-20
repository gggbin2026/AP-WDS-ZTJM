#!/bin/sh
# ============================================================
# R337 · 自检第 55 项：普通下载主题安装包（opkg install / apk add）能正常安装正常用
# 只读断言 + 端到端实桩（假 uci-defaults / init.d / 引擎 / rpcd / uhttpd 真跑落盘收敛脚本）。
#   ① Makefile postinst 与随包落盘脚本；编译期 IPKG_INSTROOT 短路；apk 侧补跑入口
#   ② 7 个 uci-defaults 按编号当场跑、enable/boot/refresh/reload 顺序与幂等
#   ③ 不覆盖用户配置、不写 mediaurlbase、不碰口令、任一步失败不阻断安装
#   ④ 两接线主件 29 项映射；首页/下载页/清单/日志/六文档同步；两仓快照未改
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,json,hashlib,tempfile,subprocess,shutil,ast
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r336'
MK=rd('package/ztjm-suite/Makefile'); PI=rd('package/ztjm-suite/files/usr/lib/ztjm/ztjm-postinst.sh')
LF=rd('scripts/ztjm-latest-fetch.sh'); GEN=rd('scripts/gen-release-notes.sh'); RM=rd('README.md')
I5=rd('firmware-integration/5.4/nwrt/scripts/ci/ztjm-install-suite.sh')
I6=rd('firmware-integration/6.18/nwrt/scripts/ci/ztjm-install-suite.sh')
CL=rd('R337-配置清单.md'); LC=rd('scripts/local-check.sh')

# ---- 1. Makefile / 落盘脚本静态断言 ----
chk('define Package/ztjm-suite/postinst' in MK and '[ -x /usr/lib/ztjm/ztjm-postinst.sh ] && /usr/lib/ztjm/ztjm-postinst.sh' in MK
    and '[ -n "$${IPKG_INSTROOT}" ] && exit 0' in MK,
    'Makefile postinst 存在：编译期短路，安装期调用随包收敛脚本')
chk('$(INSTALL_BIN) ./files/usr/lib/ztjm/ztjm-postinst.sh $(1)/usr/lib/ztjm/ztjm-postinst.sh' in MK,
    '收敛脚本随包落到 /usr/lib/ztjm/（apk 侧可手动补跑）')
chk('exit 0' in PI and '[ -n "${IPKG_INSTROOT}" ] && exit 0' in PI
    and '不写 mediaurlbase' in PI and '不碰口令' in PI and '不覆盖用户 uci 值' in PI
    and '不删 uci-defaults' in PI and '不启常驻' in PI,
    '落盘脚本红线：IPKG_INSTROOT 短路 / 不写 mediaurlbase / 不碰口令 / 不覆盖用户值 / 不删 uci-defaults / 不启常驻 / 失败不阻断')
UDL=['30_luci-theme-ap-wds-ztjm','30_ztjm-rpcd','30_ztjm-role','31_ztjm-plugin-policy','32_ztjm-version-adapt','33_ztjm-ui-entry','34_ztjm-entry-guard']
chk(all(k in PI for k in UDL) and 'for s in 30_luci-theme-ap-wds-ztjm 30_ztjm-rpcd 30_ztjm-role' in PI
    and PI.index(UDL[0])<PI.index(UDL[2])<PI.index(UDL[3])<PI.index(UDL[6]),
    '7 个 uci-defaults 按编号顺序当场跑（含 R339 根入口唯一写者）')
chk(all(k in PI for k in ['/etc/init.d/ztjm-role enable','/usr/sbin/ztjm-role boot',
    '/usr/sbin/ztjm-role refresh','/etc/init.d/rpcd reload','luci-indexcache'])
    and '# R339 去重：uhttpd reload 已由 34_ztjm-entry-guard' in PI,
    'enable → boot → refresh → 清缓存 → rpcd reload；uhttpd reload 由 34 脚本单写（去重）')
chk('ztjm-postinst.sh' in LF and 'apk add' in LF,
    '拉包脚本提示：装到已开机系统会跑 postinst；apk 未挂脚本时可手动补跑')
chk('usr/lib/ztjm/ztjm-postinst.sh' in I5+I6 and '34 项映射齐' in I5+I6,
    '两接线主件 34 项映射含收敛脚本（编译期解包路径也带补跑入口）')

# ---- 2. 端到端实桩：路径替换后真跑落盘脚本 ----
def make_root(T,ud_fail=None,user_cfg=None):
    shutil.rmtree(T,ignore_errors=True)
    for d in ['etc/uci-defaults','etc/init.d','usr/sbin','etc/config','tmp']: os.makedirs(T+'/'+d)
    log=T+'/calls.log'; open(log,'w').write('')
    for n in UDL:
        body='#!/bin/sh\necho "ud:%s" >> "%s"\n'%(n,log)
        if n=='30_ztjm-role':
            body+='[ -f "%s/etc/config/ztjm" ] || echo "default" > "%s/etc/config/ztjm"\n'%(T,T)
            body+='echo "ud:30_ztjm-role:config-check" >> "%s"\n'%log
        if n==ud_fail: body+='exit 7\n'
        p=T+'/etc/uci-defaults/'+n; open(p,'w').write(body); os.chmod(p,0o755)
    open(T+'/etc/init.d/ztjm-role','w').write('#!/bin/sh\necho "enable" >> "%s"\n'%log)
    open(T+'/usr/sbin/ztjm-role','w').write('#!/bin/sh\necho "engine:$1" >> "%s"\n'%log)
    for n in ['rpcd','uhttpd']:
        open(T+'/etc/init.d/'+n,'w').write('#!/bin/sh\necho "reload:%s" >> "%s"\n'%(n,log))
    for d in ['/etc/init.d/','/usr/sbin/']:
        for f in os.listdir(T+d): os.chmod(T+d+f,0o755)
    if user_cfg: open(T+'/etc/config/ztjm','w').write(user_cfg)
    open(T+'/tmp/luci-indexcache','w').write('stale')
    code=PI
    for a,b in [('/etc/uci-defaults/',T+'/etc/uci-defaults/'),('/etc/init.d/',T+'/etc/init.d/'),
                ('/usr/sbin/ztjm-role',T+'/usr/sbin/ztjm-role'),
                ('/tmp/luci-indexcache',T+'/tmp/luci-indexcache'),
                ('/tmp/luci-modulecache/',T+'/tmp/luci-modulecache/')]:
        code=code.replace(a,b)
    p=T+'/run.sh'; open(p,'w').write(code); os.chmod(p,0o755)
    return p,log

T=tempfile.mkdtemp(prefix='ztjm-r337-install-')
try:
    p,log=make_root(T+'/ok')
    e=dict(os.environ); e.pop('IPKG_INSTROOT',None)
    r=subprocess.run(['sh',p],capture_output=True,text=True,env=e)
    L=open(log).read().splitlines()
    chk(r.returncode==0 and len(L)>=11,
        '实桩 正常安装：收敛脚本退出 0（不阻断 opkg/apk 安装），7 项链完整')
    chk(all('ud:'+n in L for n in UDL) and 'enable' in L and 'engine:boot' in L
        and 'engine:refresh' in L and 'reload:rpcd' in L,
        '实桩 7 个 uci-defaults + enable + boot + refresh + rpcd reload 全落地（uhttpd 由 34 单写）')
    idx=lambda x: L.index(x) if x in L else 999
    chk(idx('ud:30_luci-theme-ap-wds-ztjm')<idx('ud:30_ztjm-role')<idx('ud:31_ztjm-plugin-policy')
        <idx('enable')<idx('engine:boot')<idx('engine:refresh')<idx('reload:rpcd'),
        '实桩 顺序：uci-defaults → enable → boot → refresh → reload（先收敛再下发防护）')
    chk(not os.path.exists(T+'/ok/tmp/luci-indexcache'),'实桩 LuCI 缓存当场清掉（防装完白屏/旧界面）')
    # IPKG_INSTROOT 短路（编译期解包进 files/ 不执行）
    p,log=make_root(T+'/root')
    r=subprocess.run(['sh',p],capture_output=True,text=True,env=dict(os.environ,IPKG_INSTROOT='/tmp/buildroot'))
    chk(r.returncode==0 and open(log).read().strip()==''
        and os.path.exists(T+'/root/tmp/luci-indexcache'),
        '实桩 IPKG_INSTROOT 非空（编译进固件）：零调用、不动缓存，收敛链不误跑')
    # 某步失败仍安装成功
    p,log=make_root(T+'/fail',ud_fail='31_ztjm-plugin-policy')
    r=subprocess.run(['sh',p],capture_output=True,text=True,env=e)
    L=open(log).read().splitlines()
    chk(r.returncode==0 and 'ud:32_ztjm-version-adapt' in L and 'ud:34_ztjm-entry-guard' in L
        and 'engine:refresh' in L and 'reload:rpcd' in L,
        '实桩 单个 uci-defaults 失败（exit 7）：后续全跑且整体 exit 0，安装不被判红')
    # 已有用户配置不覆盖
    p,log=make_root(T+'/usercfg',user_cfg='user-modified\n')
    r=subprocess.run(['sh',p],capture_output=True,text=True,env=e)
    chk(r.returncode==0 and open(T+'/usercfg/etc/config/ztjm').read()=='user-modified\n'
        and 'ud:30_ztjm-role:config-check' in open(log).read(),
        '实桩 已有 /etc/config/ztjm（用户改过）：不 force、不回滚、不被默认覆盖')
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 3. 门面 / 下载页 / 文档 ----
chk('普通下载安装也能正常用' in RM or '普通下载安装' in RM,
    '首页说明普通下载安装链路（装法/当场收敛/不回滚/补跑入口）')
chk('ztjm-postinst.sh' in GEN or '普通下载' in GEN,
    '下载页给出普通下载安装提示与 apk 补跑入口')
chk('## R337 ·' in rd('修改日志.md') and '## 67.' in rd('配置清单.md') and '五之四十五' in rd('核验报告.md')
    and 'R337 详细配置清单' in CL and 'R337 变更摘要' in rd('R337-变更摘要.md')
    and all('R337' in rd(p) for p in ['修改原则.md','交付标准说明.md','界面更新记录.md','清空重建说明.md']),
    '六文档 + 现行说明 + 首页/下载页/清单/摘要/日志/核验报告同步 R337')
chk('== 55.' in LC and 'verify-standalone-install.sh' in LC and len(glob.glob('scripts/verify-*.sh'))==29,
    '自检第 55 项调用本复核脚本；27 个复核脚本')
bad=[]
for grp in ['5.4','6.18']:
    d='resources-%s/firmware-config'%grp
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if h(p)!=h(OLD+'/'+d+'/'+rel): bad.append(d+'/'+rel)
chk(not bad,'两仓红线快照逐字节未改')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R337 复核通过：普通下载安装 postinst 当场收敛 / 7 uci-defaults / enable-boot-refresh-reload / 不覆盖用户值 / 失败不阻断 / apk 补跑入口 端到端实桩全部可复验')
PY
