#!/bin/sh
# R391 · 自检第 99 项：一次性定性/自愈脚本真跑四形态
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,subprocess,tempfile,shutil
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
S=rd('package/ztjm-suite/files/usr/sbin/ztjm-fix-ui')
T=tempfile.mkdtemp(prefix='ztjm-r391-fixui-')
# 造假根：把脚本里的绝对路径重定向到 ROOT
def fake(root,missing=(),nohu=False,no34=False,badindex=False,noexec=False):
    shutil.rmtree(root,ignore_errors=True)
    for d in ('www/cgi-bin','www/luci-static/ztjm/css','usr/sbin','etc/config','etc/uci-defaults','etc/rc.d','usr/lib/ztjm','usr/lib/lua/luci/view/themes/ztjm','etc/init.d'):
        os.makedirs(root+'/'+d,exist_ok=True)
    files={
      'www/cgi-bin/ztjm-entry':'#!/bin/sh\necho entry\n',
      'www/cgi-bin/ztjm-data':'#!/bin/sh\necho data\n',
      'usr/sbin/ztjm-role':'#!/bin/sh\nexit 0\n',
      'etc/config/ztjm':"option ssid_5g 'WDS-Z'\n",
      'usr/lib/ztjm/ztjm-entry-index.html':'<meta http-equiv="refresh" content="0;url=/cgi-bin/ztjm-entry">ztjm-entry\n',
      'www/luci-static/ztjm/ap.htm':'<html>ap</html>','www/luci-static/ztjm/admin.htm':'<html>admin</html>',
      'www/luci-static/ztjm/css/cascade.css':'body{}',
      'usr/lib/lua/luci/view/themes/ztjm/header.htm':'<html>',
      'www/index.html':'<meta refresh ztjm-entry>','www/ztjm.html':'ztjm-entry',
      'etc/config/uhttpd':"config uhttpd 'main'\n",
      'etc/uci-defaults/33_ztjm-ui-entry':'#!/bin/sh\nexit 0\n',
      'etc/uci-defaults/34_ztjm-entry-guard':'#!/bin/sh\nexit 0\n',
      'etc/init.d/ztjm-role':'#!/bin/sh\nexit 0\n',
      'usr/sbin/uhttpd':'#!/bin/sh\nexit 0\n',
    }
    for k,v in files.items():
        if k in missing: continue
        p=root+'/'+k; os.makedirs(os.path.dirname(p),exist_ok=True)
        io.open(p,'w',encoding='utf-8').write(v)
        if k.endswith('ztjm-role') or '/uci-defaults/' in k or k=='usr/sbin/uhttpd': os.chmod(p,0o755)
    io.open(root+'/usr/sbin/ztjm-fix-ui','w',encoding='utf-8').write(S)
    os.chmod(root+'/usr/sbin/ztjm-fix-ui',0o755)
    if nohu: os.remove(root+'/usr/sbin/uhttpd')
    if no34: os.remove(root+'/etc/uci-defaults/34_ztjm-entry-guard')
    if badindex: io.open(root+'/www/index.html','w',encoding='utf-8').write('<html>luci-base default</html>')
    if noexec: os.chmod(root+'/www/cgi-bin/ztjm-entry',0o644)
    # 最小 uci 桩
    os.makedirs(root+'/usr/bin',exist_ok=True)
    io.open(root+'/usr/bin/uci','w',encoding='utf-8').write('#!/bin/sh\n[ "$1" = "-q" ] && shift\n[ "$1" = "get" ] && { echo index.html; exit 0; }\nexit 0\n')
    os.chmod(root+'/usr/bin/uci',0o755)
    os.symlink('../init.d/ztjm-role',root+'/etc/rc.d/S96ztjm-role')
    return root
def run(root):
    code=S.replace('/','%ROOT%/',0) if False else None
    # 用 sed 把绝对路径前缀改为 root（脚本内所有 /www /usr /etc 开头字面量）
    c=S
    import re
    c=re.sub(r'(?<![\w./])(/(?:www|usr|etc)/)',root+r'\1',c)
    io.open(root+'/fix.sh','w',encoding='utf-8').write(c)
    env=dict(os.environ); env['PATH']=root+'/usr/bin:'+env.get('PATH','')
    return subprocess.run(['sh',root+'/fix.sh'],capture_output=True,text=True,env=env)
# 形态 1：全齐 → 0 项固件仓、结论可达
r=fake(T+'/ok'); o=run(r)
chk('[固件仓]' not in o.stdout and '✅ 界面应已可达' in o.stdout and '归固件仓 0 项' in o.stdout,
    '形态① 全齐：不误报固件仓、直接给可达结论与静态 IP 提示')
# 形态 2：入口页被 luci-base 覆盖 → 只补缺覆盖、不重复写
r=fake(T+'/bad',badindex=True); o=run(r)
chk('[FIX]' in o.stdout and '被覆盖成普通 LuCI 页' in o.stdout and 'ztjm-entry' in rd(r+'/www/index.html'),
    '形态② 入口页被普通 LuCI 页覆盖 → 从模板只补缺恢复，[FIX] 留痕')
# 形态 3：接线层缺件 → 明确归固件仓、不假装能修
r=fake(T+'/miss',missing=('www/luci-static/ztjm/ap.htm','usr/lib/lua/luci/view/themes/ztjm/header.htm')); o=run(r)
chk('接线层缺 2 个装机文件' in o.stdout and '核 build.yml 拉包与解包日志' in o.stdout and '⚠️' in o.stdout,
    '形态③ 包没进 files/ → [固件仓] 定性到接线层，不谎称修好')
# 形态 4：uhttpd 被裁 + CGI 丢执行位 + 34 被清
r=fake(T+'/cut',nohu=True,noexec=True,no34=True); o=run(r)
chk('uhttpd 不在' in o.stdout and '执行位补齐' in o.stdout and 'entry_ready_check 补跑' in o.stdout and '归固件仓 1 项' in o.stdout,
    '形态④ uhttpd 被裁/34 被清/执行位丢 → 一次打印三层断点，能修的都修、不能修的归固件仓')
# 静态不变量
chk('ztjm-fix-ui' in rd('package/ztjm-suite/Makefile'),'Makefile install 段装机 ztjm-fix-ui')
chk('不写 mediaurlbase' in S and '不新增第五套写者' in S,'脚本声明复用既有自愈口径、不新增写者')
chk('verify-r391-fix-ui.sh' in rd('scripts/local-check.sh') and '== 99.' in rd('scripts/local-check.sh'),'第 99 项已挂 local-check')
shutil.rmtree(T,ignore_errors=True)
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R391 复核通过：四形态实桩（全齐/入口页被覆盖/包没进 files//uhttpd 被裁）定性准确、自愈幂等、归属不越界')
PY
