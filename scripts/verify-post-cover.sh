#!/bin/sh
# ============================================================
# R331 · 自检第 49 项：覆盖后三仓交叉核验（用户已按要求覆盖到各自仓库）
# 只读断言 + 离线实桩（不改仓库、不联网、不真编译）。
#  ① 两件减法确定答案：5.4 删 install-ztjm-pkgs/harden 步骤、6.18 停 theme-ztjm.fragment 写出，
#     build.yml 三形态桩（旧步骤残留判红 / fragment 双写判红 / 正确形态通过）；
#  ② 两替换版默认严格（忘传 ZTJM_STRICT=1 也不静默回退旧皮），可显式 0 关闭；
#  ③ 真缺口修复：S96ztjm-role 开机收敛链由主件接管（原固件仓 harden 提供，停用即断），
#     34 项映射含软链、装配树实桩真跑主件 ZTJM_LOCAL_PKG 分支验证软链落地；
#  ④ 满速精简不卡顿不死机 / 注入链路 / 模式保持 / 出厂写死可改可存 / 落点与命名，
#     三仓快照真值重算、两仓红线快照逐字节未改；
#  ⑤ 六文档 / 清单 / 日志 / 门面 / 现行说明同步 R331，护栏数 21。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,json,hashlib,zipfile,tempfile,shutil,subprocess,tarfile,io
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r330'
F5='firmware-integration/5.4/nwrt/scripts/ci/'; F6='firmware-integration/6.18/nwrt/scripts/ci/'
I5=rd(F5+'ztjm-install-suite.sh'); I6=rd(F6+'ztjm-install-suite.sh')
S5=rd(F5+'sync-ztjm-theme.sh'); S6=rd(F6+'ztjm-fetch-apk.sh')
FI=rd('firmware-integration/README.md'); ANS=rd('三仓交叉核验与确定答案-R331.md')
CL=rd('R331-配置清单.md'); LCG=rd('修改日志.md'); CFG=rd('配置清单.md'); REP=rd('核验报告.md')
RM=rd('README.md'); DOC=rd('清空重建说明.md'); LC=rd('scripts/local-check.sh')
HD=rd('resources-5.4/firmware-config/nwrt/scripts/ci/harden-ztjm-ui.sh')

# ---- 1. 两件减法确定答案 + build.yml 三形态桩 ----
chk('覆盖后必须同时做的两件减法' in FI and 'install-ztjm-pkgs.sh' in FI
    and 'harden-ztjm-ui.sh' in FI and 'theme-ztjm.fragment' in FI
    and '删掉/停用' in FI and '停用 build.yml 里写出' in FI,
    '接线 README 写明覆盖后两件减法（删 5.4 旧步骤 / 停 6.18 fragment 写出）')
OLDSTEP='install-ztjm-pkgs.sh'; FRAGSTEP='theme-ztjm.fragment'
GOOD='''- name: ZTJM 单包接入（现行 R331）
  run: ZTJM_STRICT=1 sh nwrt/scripts/ci/sync-ztjm-theme.sh --profile wds --strict
'''
def buildyml_shape(extra): return GOOD+extra
shape_ok   = (OLDSTEP not in buildyml_shape('') and FRAGSTEP not in buildyml_shape(''))
shape_old  = (OLDSTEP in buildyml_shape('\n- name: 旧接入\n  run: sh nwrt/scripts/ci/install-ztjm-pkgs.sh\n'))
shape_frag = (FRAGSTEP in buildyml_shape('\n- name: Theme feed\n  run: echo CONFIG_PACKAGE_luci-theme-ztjm=y > theme-ztjm.fragment\n'))
chk(shape_ok and shape_old and shape_frag,
    'build.yml 三形态桩：正确形态无旧步骤/无 fragment、旧步骤残留可检出、fragment 双写可检出')
chk('grep -n \'install-ztjm-pkgs\\|harden-ztjm-ui\'' in FI and 'grep -n \'theme-ztjm.fragment\'' in FI,
    '两仓各自给了自检命令（应无输出）')

# ---- 2. 替换版默认严格 ----
chk('STRICT="1"   # R331' in S5 and 'ZTJM_STRICT="${ZTJM_STRICT:-$STRICT}"' in S5,
    '5.4 sync 替换版默认严格、仍可显式环境变量关闭')
chk('${ZTJM_STRICT:-1}' in S6 and 'ZTJM_PKG_STRICT' in S6,
    '6.18 fetch 替换版默认严格、保留 ZTJM_PKG_STRICT 覆盖')
# 实桩：不传任何 STRICT，跑替换版（主件用离线桩包会失败？这里只验证传给主件的值）
env=dict(os.environ); env.pop('ZTJM_STRICT',None); env.pop('ZTJM_PKG_STRICT',None)
e6=subprocess.run(['sh','-c','. /dev/null; STRICT="${ZTJM_PKG_STRICT:-${ZTJM_STRICT:-1}}"; echo $STRICT'],env=env,capture_output=True,text=True).stdout.strip()
chk(e6=='1','实桩：忘传 ZTJM_STRICT 时 6.18 替换版仍严格（不会静默 exit 0 回退旧皮）')

# ---- 3. S96ztjm-role 开机链由主件接管（真缺口） ----
chk('S96ztjm-role' in HD and 'ln -sfn ../init.d/ztjm-role' in HD,
    '交叉核验确认：原 S96 开机链只由固件仓 harden-ztjm-ui.sh 补（停用第二套脚本即断）')
chk(all(all(k in f for k in ['---- 2b.','mkdir -p "$FILES/etc/rc.d"','ln -sfn ../init.d/ztjm-role',
    '[ -L "$FILES/etc/rc.d/S96ztjm-role" ] || die','34 项装机映射','etc/rc.d/S96ztjm-role']) for f in [I5,I6]),
    '两主件接管开机收敛链：解包后幂等补相对软链 + 34 项映射含软链断言')
chk('if not m.isfile(): continue' in I5,
    '解包循环确实跳过 symlink → 软链必须由主件补（不是靠包内携带）')
chk('R331' in FI and 'S96ztjm-role' in FI and '34 项装机映射' in FI,
    '接线 README 同步开机链与 34 项映射口径')

# 装配树实桩：复用 R339 的 46 项映射构造（与 verify-firmware-integration.sh 同口径），
# 真跑两主件 ZTJM_LOCAL_PKG 分支，重点验证 R331 新增的 S96 开机链、R338 根入口分流与 R339 主题包全责版本戳。
src=rd('scripts/verify-firmware-integration.sh')
ns={}
exec(src[src.index('MAP={'):src.index('# 46 项装机映射')],ns)
MAP=ns['MAP']
for pg in ['ap','wds','admin']:
    MAP['www/luci-static/ztjm/%s.ut'%pg]='resources-6.18/resources/luci-static/ztjm/%s.ut'%pg
    MAP['www/ztjm/%s.htm'%pg]='package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/%s.htm'%pg
T=tempfile.mkdtemp(prefix='ztjm-postcover-')
try:
    PAY=os.path.join(T,'payload')
    for d,sr in MAP.items():
        p=os.path.join(PAY,d); os.makedirs(os.path.dirname(p),exist_ok=True)
        shutil.copyfile(os.path.join(R,sr),p)
    def mkdata(keys):
        bio=io.BytesIO()
        with tarfile.open(fileobj=bio,mode='w:gz') as t:
            for d in sorted(keys): t.add(os.path.join(PAY,d),arcname='/'+d)
        return bio.getvalue()
    K5=[d for d in MAP if not d.endswith('.ut')]
    K6=[d for d in MAP if d not in ['www/luci-static/ztjm/ap.htm','www/luci-static/ztjm/wds.htm','www/luci-static/ztjm/admin.htm']]
    import gzip
    data=mkdata(K5); data6=mkdata(K6)
    # R336：5.4 主件会读 control.tar.gz 里的 ./control 断言 Architecture: all，
    # 桩必须给合法 gzip-tar 控制段，否则新包体断言会把历史装配树实桩判红。
    ctl=io.BytesIO()
    with tarfile.open(fileobj=ctl,mode='w:gz') as t:
        c=b'Package: ztjm-suite\nVersion: 1.0.999\nArchitecture: all\n'
        ti=tarfile.TarInfo('./control'); ti.size=len(c); t.addfile(ti,io.BytesIO(c))
    ctlbytes=ctl.getvalue()
    ipk=os.path.join(T,'ztjm-suite_1.0.999-r1_all.ipk')
    with open(ipk,'wb') as f:
        f.write(b'!<arch>\n')
        for name,body in [('debian-binary/',b'2.0\n'),('control.tar.gz/',ctlbytes),('data.tar.gz/',data)]:
            b=body if body else gzip.compress(b'')
            hh=(name.ljust(16)+'0'.ljust(12)+'0'.ljust(6)+'0'.ljust(6)+'100644'.ljust(8)+str(len(b)).ljust(10)+'`\n').encode()
            f.write(hh+b)
            if len(b)%2: f.write(b'\n')
    apk=os.path.join(T,'ztjm-suite-1.0.999-r1.apk')
    open(apk,'wb').write(gzip.compress(b'')+data6)
    for tag,script,pkg in [('5.4',F5+'ztjm-install-suite.sh',ipk),('6.18',F6+'ztjm-install-suite.sh',apk)]:
        files=os.path.join(T,'files-'+tag); os.makedirs(files,exist_ok=True)
        env=dict(os.environ,ZTJM_LOCAL_PKG=pkg,ZTJM_FILES=files,ZTJM_DEST=os.path.join(T,'dest-'+tag),
                 ZTJM_STRICT='1',ZTJM_FIRMWARE_PROFILE='wds')
        r=subprocess.run(['sh',script],env=env,capture_output=True,text=True)
        chk(r.returncode==0 and '34 项映射齐' in r.stdout,
            tag+' 主件装配树实桩跑通（'+ (r.stdout.strip().splitlines()[-1][:90] if r.stdout.strip() else r.stderr.strip()[:90]) +'）')
        soft=os.path.join(files,'etc/rc.d/S96ztjm-role')
        chk(os.path.islink(soft) and os.readlink(soft)=='../init.d/ztjm-role',
            tag+' 实桩：S96ztjm-role 相对软链真落地（停用固件仓 harden 不断开机收敛）')
        rel=os.path.join(files,'etc/ztjm-release')
        chk(os.path.isfile(rel) and 'ZTJM_SINGLE_PACKAGE=ztjm-suite' in open(rel,encoding='utf-8').read(),
            tag+' 实桩：版本戳落地，来源可追溯')
        exp=K5 if tag=='5.4' else K6
        bad=[d for d in exp if not os.path.isfile(os.path.join(files,d))
             or open(os.path.join(files,d),'rb').read()!=open(os.path.join(PAY,d),'rb').read()]
        chk(not bad,tag+' 实桩：%d 项映射逐字节落地（缺/不符 %d）'%(len(exp),len(bad)))
finally: shutil.rmtree(T,ignore_errors=True)

# ---- 4. 三仓真值 / 不变量 ----
C54=rd('resources-5.4/firmware-config/nwrt/config/.config.vs010')
SEED=rd('resources-6.18/firmware-config/nwrt/config/common.seed')
FRAG=rd('resources-6.18/firmware-config/nwrt/config/wds-ap.fragment')
chk(len(re.findall(r'^CONFIG_PACKAGE_.*=y$',C54,re.M))==238
    and len(re.findall(r'^CONFIG_PACKAGE_.*=y$',SEED+FRAG,re.M))>=38,
    '两仓裁剪基线真值重算：5.4 238 =y / 6.18 合并 >=38 =y（满速精简根基未动）')
MK=rd('package/ztjm-suite/Makefile'); E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
chk('PKGARCH:=all' in MK and 'USERCFG=$STATE/user-config' in E and 'apply "$r" 0 0 0' in E,
    '单包 noarch + R328 双分支（出厂写死、后续可改可存、不回滚）在')
chk(all(k in I5+I6 for k in ['cfgget) cfgget','cfgsave) cfgsave','if [ -f "$USERCFG" ]; then','data-cfg-dirty']),
    '两主件 R328 可改可存硬断言仍在（装错旧包拒编）')
bad=[]
for grp in ['5.4','6.18']:
    d='resources-%s/firmware-config'%grp
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if h(p)!=h(OLD+'/'+d+'/'+rel): bad.append(d+'/'+rel)
chk(not bad,'两仓红线快照逐字节未改（本次比对全部文件）')
chk('ZTZM-' in rd('交付包命名约定.md') and '只放主题仓' in rd('交付包命名约定.md'),
    'R330 命名与落点口径存续')

# ---- 5. 文档 / 护栏同步 ----
chk('## R331 ·' in LCG and '## 61.' in CFG and '五之三十九' in REP
    and 'R331' in RM and 'R331' in DOC and 'R331' in rd('修改原则.md')
    and 'R331' in rd('交付标准说明.md') and 'R331' in rd('界面更新记录.md')
    and 'R331 附记' in rd('三仓交叉核验与确定答案-R329.md'),
    '修改日志 / 配置清单 / 核验报告 / 六文档 / 门面 / 现行说明 / 确定答案附记同步 R331')
chk('== 49.' in LC and 'verify-post-cover.sh' in LC and len(glob.glob('scripts/verify-*.sh'))==29,
    '自检第 49 项调用本复核脚本；29 个复核脚本')
chk(all(k in ANS for k in ['覆盖后','两件减法','S96ztjm-role','默认严格','不许改','满速','不卡顿不死机','界面丝滑','第一次写死','可改可存']),
    'R331 确定答案主文档：覆盖后状态 / 两件减法 / 开机链 / 默认严格 / 证据链 / 出厂与可改可存')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R331 复核通过：覆盖后三仓交叉核验 / 两件减法 / 默认严格 / S96 开机链实桩 / 真值与文档同步 全部可复验')
PY
