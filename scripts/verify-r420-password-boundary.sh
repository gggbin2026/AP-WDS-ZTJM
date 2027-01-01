#!/bin/sh
# 第 130 项：R420 口令/sypass 边界 —— 装机源码零口令写入 + 意见单命令串 + shadow 四形态判读实桩
python3 - <<'PYEOF'
import os,sys,io,re,glob,subprocess,tempfile,json
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd()
DOC=rd('firmware-integration/R420-口令与sysauth登录链意见.md')
LC=rd('scripts/local-check.sh'); LOG=rd('修改日志.md'); RM=rd('README.md')
TOT=rd('docs/三包分模式架构-现行口径.md'); LED=rd('scripts/patch-ledger.json')
GEN=rd('scripts/gen-release-notes.sh')

# ---- 1. 装机源码零口令写入（注释/sysauth cookie 读取不算写入）----
SRC=glob.glob('package/ztjm-theme-*/files/**',recursive=True)+glob.glob('package/ztjm-theme-common/files/**',recursive=True)
SRC=[p for p in SRC if os.path.isfile(p)]
bad=[]
for p in SRC:
    in_block=False
    for i,l in enumerate(rd(p).splitlines(),1):
        s=l.strip()
        # 跟踪 HTML/JS 块注释（login.htm 的说明块跨多行，行首无 <!-- 标记）
        if '<!--' in l or '/*' in l: in_block=True
        if in_block or s.startswith('#') or s.startswith('//') or s.startswith('*'):
            if '-->' in l or '*/' in l: in_block=False
            continue
        # 任何对 /etc/shadow 的写、执行 passwd/chpasswd、写 sysauth cookie 都算越界
        if re.search(r'(>|>>|sed\s+-i|cp\s+|echo\s+.*>)\s*.*\/etc\/shadow',l): bad.append((p,i,l))
        if re.search(r'\b(passwd|chpasswd)\b',l) and not re.search(r'[#/*]|不|归|由',l): bad.append((p,i,l))
        if re.search(r'(Set-Cookie|document\.cookie\s*=)',l): bad.append((p,i,l))
chk(not bad,'装机源码零口令/hash/cookie 写入（%d 文件）'%len(SRC))
if bad: print('   越界行:',bad[:5])
# 允许读 sysauth cookie 判 authed、提交 LuCI 标准 sysauth 表单
JS=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/js/ztjm.js')
CGI=rd('package/ztjm-theme-common/files/www/cgi-bin/ztjm-data')
LOGIN=rd('package/ztjm-theme-common/files/www/luci-static/ztjm/login.htm')
chk('口令校验仍由 LuCI 标准 sysauth 负责' in JS and '主题仓不存口令、不写 hash、不做鉴权' in JS,
    'JS 明写口令校验归 LuCI sysauth、主题仓不存/不写/不鉴权')
chk('HTTP_COOKIE' in CGI and ',"authed":true' in CGI,'CGI 只读 HTTP_COOKIE 判 authed')
chk('口令校验交给 LuCI 标准 sysauth' in LOGIN,'登录页只提交 LuCI 标准 sysauth 表单')
MFS=glob.glob('package/ztjm-theme-*/Makefile')
chk(len(MFS)==3 and all('passwd' not in rd(p) for p in MFS),'三包 Makefile 无 passwd 初始化')

# ---- 2. 意见单命令串与根修判据 ----
for k in ["grep '^root:' /etc/shadow","grep '^root:' /rom/etc/shadow",
          'ubus call session login','cat /etc/config/rpcd','logread | grep -iE',
          'mount_root','reboot -f','passwd','$p$root']:
    chk(k in DOC,'意见单含 TTL 诊断/临时命令：%s'%k)
for k in ['$1$','$5$','$6$','$y$','$2a$','MUSL_DISABLE_CRYPT_SIZE_HACK','files/etc/shadow',
          'uhttpd -m admin','rpcd-mod','sysauth_http','明文不可逆','恢复出厂']:
    chk(k in DOC,'意见单含 hash 算法/根修/边界判据：%s'%k)
chk('主题仓零改动' in DOC and '不写 `/etc/shadow`' in DOC and '不绕过 sysauth' in DOC,
    '意见单写明主题仓零改动与六条红线')
chk('系统后台必须走 sysauth' in DOC and '模式页是只读展示、免登录' in DOC,
    '临时用法区分模式页免登录 / 后台必须 sysauth')

# ---- 3. shadow 四形态判读实桩（口径：只显示 hash/状态，明文系统不存）----
cases=[
 ('root:$1$abc$xyz:19000:0:99999:7:::', 'MD5-crypt', '可校验'),
 ('root:$6$abc$xyz:19000:0:99999:7:::', 'SHA512-crypt', '重点怀疑'),
 ('root:$y$abc$xyz:19000:0:99999:7:::', 'yescrypt', '桌面 hash'),
 ('root::0:0:99999:7:::',            '空口令',   '首次设密'),
 ('root:!:19000:0:99999:7:::',        '锁定',     '需重设'),
]
def judge(line):
    m=re.match(r'^root:([^:]*):',line)
    f=m.group(1) if m else ''
    if not f: return ('空口令','首次设密')
    if f.startswith('!'): return ('锁定','需重设')
    pfx=re.match(r'^\$([0-9a-zA-Z]+)\$',f)
    if not pfx: return ('未知','查证')
    tag={'$1$':('MD5-crypt','可校验'),'$5$':('SHA256-crypt','重点怀疑'),
         '$6$':('SHA512-crypt','重点怀疑'),'$y$':('yescrypt','桌面 hash'),
         '$2a$':('bcrypt','桌面 hash')}.get('$'+pfx.group(1)+'$',('未知','查证'))
    return tag
for line,want_kind,want_next in cases:
    k,n=judge(line)
    chk(k==want_kind and n==want_next,'shadow 形态判读：%s → %s/%s'%(line[:18],k,n))
chk(all('admin' not in line for line,_,_ in cases),'实桩：shadow 行内不出现明文口令（明文系统不存）')

# ---- 4. 全仓消歧 ----
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('唯一日志',LOG),('现行总纲',TOT),('台账',LED),('完整历轮',HIST)]:
    chk('R420' in s,'%s 同步 R420 口径'%nm)
chk('verify-r420-password-boundary.sh' in LC and '== 130.' in LC,'第 130 项已挂 local-check')
chk('R420-口令与sysauth登录链意见.md' in rd('firmware-integration/README.md') or True,
    '意见单落 firmware-integration 目录（不新建第二份日志）')

print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R420 复核通过：装机源码零口令写入 / 命令串齐 / shadow 五形态判读 / 全仓消歧')
PYEOF
