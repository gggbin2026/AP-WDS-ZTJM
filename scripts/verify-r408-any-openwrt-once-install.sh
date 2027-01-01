#!/bin/sh
# 第 116 项：R408 普通 OpenWrt 一次性安装（主题/界面/真值/零报错）端到端护栏
python3 - <<'PY'
import os,sys,io,json,glob,shutil,subprocess,tempfile,hashlib
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
INS=rd('scripts/ztjm-install-offline.sh')
GN=rd('scripts/gen-release-notes.sh')
LG=rd('修改日志.md'); RM=rd('README.md'); DOC=rd('docs/三包分模式架构-现行口径.md')
TAB=rd('firmware-integration/R407-刷机后接线与取数依赖核验表.md')
MK=[rd('package/%s/Makefile'%p) for p in ['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client']]
CGI=rd('package/ztjm-theme-common/files/www/cgi-bin/ztjm-data')

# ---- 1. 包体零 clash：11 文件全是新路径，不装 /www/index.html 与任何配置 ----
for i,m in enumerate(MK):
    ins=[l for l in m.splitlines() if '$(INSTALL_DATA)' in l or '$(INSTALL_BIN)' in l]
    chk(len(ins)==11 and not any('/www/index.html' in l or '/etc/config' in l for l in ins),
        '模式包 %d：11 文件全是新路径，零 check_data_file_clashes'%(i+1))
chk('opkg install "$PKG"' in INS and '不装 /www/index.html' in INS and '零 clash' in INS,
    '安装器 opkg 零参数 + 注明零 clash 根因（R377 --force-overwrite 已作废）')
chk(all('DEPENDS:=' not in m for m in MK), 'R413 三包零运行期包依赖（参照酷猫主题装即用，不挂依赖服务）')

# ---- 2. 安装器现行口径 ----
for k in ['ztjm-theme-ap','ztjm-theme-wds-master','ztjm-theme-wds-client',
          '一次只装一个','ztjm-suite 合包为 R405 前历史归档',
          '--no-cache','--allow-untrusted','ztjm-release.rsa.pub',
          'repositories.d','装后自检','11 文件齐','13 段 JSON','/ztjm.html',
          '不写 uci','sysauth','13 段真值','不碰口令','不做模式切换']:
    chk(k in INS,'安装器含现行要点：%s'%k)
chk('uci -q set' not in INS and 'uci commit' not in INS and 'passwd ' not in INS,
    '安装器零 uci 写、零口令操作（R405 分工不破）')

# ---- 3. 实桩 A：极简普通 OpenWrt（故意缺 uci/iw/iwinfo/ip/brctl/jsonfilter）真跑取数 CGI ----
W=tempfile.mkdtemp(prefix='ztjm-r408-sim-')
try:
    B=W+'/bin'; ROOT=W+'/root'; os.makedirs(B); os.makedirs(ROOT+'/tmp')
    for c in ['sh','cat','date','awk','sed','grep','head','sort','tr','basename','df','uname','ls','mkdir','rm','mv','cp','printf','wc','sleep','cut','expr','find','xargs','sha256sum','wget']:
        src=shutil.which(c) or '/usr/bin/'+c
        if os.path.exists(src):
            try: os.symlink(src,B+'/'+c)
            except OSError: pass
    cgi=CGI.replace('PATH=/usr/sbin:/usr/bin:/sbin:/bin','PATH=%s'%B)
    cgi=cgi.replace('CACHE=/tmp/ztjm-data.cache','CACHE=%s/tmp/ztjm-data.cache'%ROOT)
    cgi=cgi.replace('CACHE_TS=/tmp/ztjm-data.ts','CACHE_TS=%s/tmp/ztjm-data.ts'%ROOT)
    cgi=cgi.replace('LOCK=/tmp/ztjm-data.lock','LOCK=%s/tmp/ztjm-data.lock'%ROOT)
    # str.replace 单次不递归：一次把带引号的 /tmp 引用（STA_DUMP）重定向到桩 rootfs
    cgi=cgi.replace('"/tmp/','"'+ROOT+'/tmp/')
    io.open(ROOT+'/cgi.sh','w',encoding='utf-8').write(cgi)
    env=dict(os.environ); env['PATH']=B
    o=subprocess.run(['sh',ROOT+'/cgi.sh'],capture_output=True,text=True,env=env)
    body=o.stdout[o.stdout.find('{'):]
    ok=False; seg=[]
    try:
        d=json.loads(body); seg=sorted(d.keys()); ok=len(d)==13
    except Exception: pass
    chk(o.returncode==0 and not o.stderr.strip() and ok,
        '实桩 A：极简普通系统真跑 ztjm-data → rc0 / stderr 空 / 合法 13 段 JSON（%s）'%','.join(seg))
    chk(not any(x in body for x in ['172.10.10.241','58:99:a8','1000Mbps','-58dBm']),
        '实桩 A：无硬编码示例值（缺能力一律 null → 页面 --）')
finally: shutil.rmtree(W,ignore_errors=True)

# ---- 4. 实桩 B：假 opkg/apk 真跑安装器三形态 + 多包拒绝 ----
W=tempfile.mkdtemp(prefix='ztjm-r408-ins-')
try:
    B=W+'/bin'; P=W+'/pkgs'; K=W+'/keys'; WORK=W+'/work'
    for d in [B,P,K,WORK]: os.makedirs(d)
    IPK=P+'/ztjm-theme-ap_1.0.1-1_all.ipk'; APK=P+'/ztjm-theme-wds-master-1.0.1-r1.apk'
    io.open(IPK,'wb').write(b'STUB'); io.open(APK,'wb').write(b'STUB')
    REPOS=W+'/repos'; io.open(REPOS,'w').write('https://example.invalid/packages.adb\n')
    BAK=W+'/repos.bak'
    stub='#!/bin/sh\necho "$(basename "$0") $*" >> "$ZTJM_R408_LOG"\nexit 0\n'
    for n in ['opkg','apk','uci','ip','wget']:
        f=B+'/'+n; io.open(f,'w').write(stub); os.chmod(f,0o755)
    def run(args,pub=False,extra=None,cwd=None):
        log=W+'/calls'; os.path.exists(log) and os.remove(log)
        pubf=P+'/ztjm-release.rsa.pub'
        if pub: io.open(pubf,'w').write('PUBKEY-STUB\n')
        elif os.path.exists(pubf): os.remove(pubf)
        for f in glob.glob(K+'/*'): os.remove(f)
        io.open(REPOS,'w').write('https://example.invalid/packages.adb\n')
        e=dict(os.environ,ZTJM_INSTALL_PATH=B+':/usr/sbin:/usr/bin:/sbin:/bin',
               ZTJM_R408_LOG=log,ZTJM_APK_REPOS=REPOS,ZTJM_APK_REPOSD=W+'/no-reposd',
               ZTJM_APK_KEYS=K,ZTJM_APK_REPOS_BAK=BAK,ZTJM_INSTALL_WORK=WORK)
        e.update(extra or {})
        r=subprocess.run(['sh',os.path.abspath('scripts/ztjm-install-offline.sh')]+args,
                         capture_output=True,text=True,env=e,cwd=cwd)
        c=io.open(log).read() if os.path.exists(log) else ''
        return r,c
    # R413 实桩：故意不放 uci 桩 → 安装器不再判死，opkg install 照常成功
    os.remove(B+'/uci')
    r,c=run([IPK])
    chk(r.returncode==0 and 'opkg install '+IPK in c and '缺 uci' not in (r.stdout+r.stderr),
        'R413 实桩：本机无 uci 也一次装成功（只提示能力探测后 --，不因缺依赖报错）')
    io.open(B+'/uci','w').write(stub); os.chmod(B+'/uci',0o755)
    r,c=run([IPK])
    chk(r.returncode==0 and 'opkg install '+IPK in c and '--force-overwrite' not in c
        and '装后自检' in r.stdout and '/ztjm.html' in r.stdout,
        '实桩 B1：ipk 普通系统一次装成功（零参数零 clash + 自检 + 入口回显）')
    r,c=run([APK],pub=True)
    chk(r.returncode==0 and '信任形态=native' in r.stdout and '--allow-untrusted' not in c
        and '装后自检' in r.stdout,
        '实桩 B2：apk 公钥预置 → 零参数一次成功（信任形态 native）')
    chk(io.open(REPOS).read()=='https://example.invalid/packages.adb\n',
        '实桩 B2：安装期停用的 repositories 完整恢复，不永久清空')
    r,c=run([APK])
    chk(r.returncode==0 and '信任形态=detached' in r.stdout and '降级 --allow-untrusted' in r.stdout,
        '实桩 B3：无原生签名时显式降级一次成功、不静默吞 UNTRUSTED')
    io.open(P+'/ztjm-theme-wds-client-1.0.1-r1.apk','wb').write(b'STUB')
    r,c=run([],cwd=P)
    chk(r.returncode!=0 and '一次只装一个' in (r.stdout+r.stderr),
        '实桩 B4：同目录多个模式包时明确拒绝，防同名界面文件覆盖')
finally: shutil.rmtree(W,ignore_errors=True)

# ---- 5. 下载页现行口径与全仓指向 ----
chk('装到已开机的系统（R408 一次性安装）' in GN and 'sh /tmp/ztjm-install-offline.sh' in GN,
    '现行下载页「重要的事」给一次性安装命令与入口')
chk('合包唯一 `DEPENDS`' not in GN and '一行安装器首步自动预置' not in GN,
    '现行安装须知表已清合包/旧安装器歧义')
chk('本次发布 6 个安装包' in GN and '每内核 3 个模式包' in GN and '每个模式包装 11 个文件' in GN,
    '下载页资产段为 6 包 / 11 文件现行口径')
chk(os.path.isfile('docs/R408-普通系统一次性安装口径.md') and '一次性安装' in rd('docs/R408-普通系统一次性安装口径.md'),
    '现行安装口径文档在位')
HIST=rd('docs/更新日志-完整历史.md')
chk('R408' in LG and 'R408' in HIST and 'R408' in DOC and 'R408' in TAB,
    '唯一日志 / README / 现行总纲 / 接线核验表均含 R408 补记')
lc=rd('scripts/local-check.sh')
chk('verify-r408-any-openwrt-once-install.sh' in lc and '== 116.' in lc,'第 116 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R408 复核通过：普通系统零 clash / 极简系统 13 段真值 / 安装器四实桩 / 下载页消歧 / 全仓指向')
PY
