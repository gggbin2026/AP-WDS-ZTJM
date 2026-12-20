#!/bin/sh
# ============================================================
# R322/R323 · AP/WDS 系统状态显示复核（R323 起为仿 UBNT 汽车仪表盘）
# 只读断言 + 真实 /proc 与 CGI 桩，不改仓库 / 不联网。
# 问题(R322)：后端 system 段早有 mem_pct/load_pct/disk_pct/temp_c，JS 也支持 data-bar，
#       但只有 admin 的「资源」卡有进度条，AP/WDS 8 页没有任何系统状态显示位。
# R322 补 cpu_pct / mem_total_mb / mem_avail_mb 真值与 12 页接线；
# R323 把进度条/文本行升级为汽车仪表盘（绿/黄/红同源真值），本护栏接线断言同步：
#   ① 后端只报 /proc 与 df 真值，CPU 需相邻两次 /proc/stat 采样，首次 null → "--"；
#   ② 12 页（主包 www / lua view / resources-5.4 / resources-6.18）接线齐且 HTML 合法；
#   ③ 三处 JS 一致且 paintGauges 存在（paintBars cpu 分支保留不删）；
#   ④ 桩真跑：函数级 + 整 CGI 两次轮询，验证 13 段 JSON 合法与 cpu_pct 收敛。
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,json,glob,subprocess,time,hashlib,tempfile
from html.parser import HTMLParser
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
D=rd('package/ztjm-rpcd/files/usr/bin/ztjm-data.sh')
G=[('package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm','.htm'),
   ('package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm','.htm'),
   ('resources-5.4/resources/luci-static/ztjm','.htm'),
   ('resources-6.18/resources/luci-static/ztjm','.ut')]
PAGES=[g+'/'+n+e for g,e in G for n in ['ap','wds','admin']]
APWDS=[g+'/'+n+e for g,e in G for n in ['ap','wds']]
ADMIN=[g+'/admin'+e for g,e in G]
JSS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
     'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
     'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()

# ---- 1. 后端真值字段 ----
for k in ['cpu_pct()','mem_total_mb()','mem_avail_mb()','CPU_PREV=/tmp/ztjm-cpu.prev']:
    chk(k in D,'取数脚本含 R322 真值函数/缓存：'+k)
for k in ['$(kv_n cpu_pct "$V_cpu")','$(kv_n mem_total_mb "$V_memtotal")',
          '$(kv_n mem_avail_mb "$V_memavail")']:
    chk(k in D,'system 段输出新字段：'+k)
for k in ['$(kv_n mem_pct "$V_mem")','$(kv_n load_pct "$V_load")','$(kv_n disk_pct "$V_disk")',
          '$(kv_n temp_c "$V_temp")','$(kv_n uptime_s "$V_uptime")']:
    chk(k in D,'原有 system 真值字段未丢：'+k)
chk('9) R322' in D and '绝不把 loadavg' in D,'头部铁律第 9 条：CPU 真值口径、不拿负载冒充')
chk('/proc/stat 相邻两次' in D and '/proc/meminfo' in D and 'MemAvailable' in D,
    'CPU 用 /proc/stat 增量、内存用 MemTotal/MemAvailable，非估算')
chk('printf \'Content-Type: application/json; charset=utf-8' in D and 'kv_n()' in D,
    'CGI 头与 kv_n（空值转 null）契约未动')
r=subprocess.run(['sh','-n','package/ztjm-rpcd/files/usr/bin/ztjm-data.sh'],capture_output=True,text=True)
chk(r.returncode==0,'取数脚本 sh -n 通过')

# ---- 2. 12 页接线 ----
for p in APWDS:
    s=rd(p)
    chk(all(k in s for k in ['dev-sysstat','<h3 class="uf-card-h">系统状态',
        'gauge-grid','data-gauge="cpu"','data-gauge="mem"','data-k="system.mem_avail_mb"',
        'data-gauge-needle','data-gauge-val','data-gauge-sub',
        'data-k="system.temp_c"','data-k="system.load_pct"','不填示例值']),
        p+' 系统状态卡：2 个去重后仪表盘 + 剩余内存一行 + 温度/负载 + 真值口径说明齐')
for p in ADMIN:
    s=rd(p)
    chk(all(k in s for k in ['gauge-grid','data-gauge="cpu"','data-gauge="mem"',
        'data-k="system.mem_avail_mb"','同页去重删除','不填示例值']),
        p+' 原「资源」卡为同一套 2 仪表盘（R327 去重收口）')
VOID={'area','base','br','col','embed','hr','img','input','link','meta','param','source','track','wbr','path','line','circle','rect','polyline','polygon','text','g','svg','use'}
class P(HTMLParser):
    def __init__(s): super().__init__(); s.st=[]; s.bad=[]
    def handle_starttag(s,t,a):
        if t not in VOID: s.st.append(t)
    def handle_endtag(s,t):
        if t in VOID: return
        if not s.st or s.st[-1]!=t: s.bad.append(t)
        else: s.st.pop()
bad=[]
for p in PAGES:
    q=P(); q.feed(rd(p))
    if q.bad or q.st: bad.append(p)
chk(not bad,'12 页 HTML 嵌套合法（含 6.18 .ut）'+(str(bad) if bad else ''))

# ---- 3. 前端契约 ----
chk(len(set(h(p) for p in JSS))==1,'三处 JS 逐字节一致')
JS=rd(JSS[0])
chk("k === 'cpu') pct = S.cpu_pct" in JS and 'function paintGauges' in JS
    and 'GAUGE_GOOD = 60' in JS and 'GAUGE_BAD = 85' in JS and 'paintGauges(S)' in JS,
    'paintBars cpu 分支保留 + R323 paintGauges 同源阈值在 fill() 同一响应内调用')
chk("seg[0] === 'system'" in JS and "var API = '/cgi-bin/ztjm-data'" in JS
    and "var API_ALT = '/www/cgi-bin/ztjm-data'" in JS,
    'fill() 的 system 段填充与 CGI 接线在（R324 双路径免疫，data-k 新字段无需改前端）')
chk(all(k in JS for k in ['setTimeout(pull, pollMs)','applyPoll','visibilitychange']),
    '零新请求：仍为同一次响应随 5s 链式排程，无新增定时器')
r=subprocess.run(['node','--check',JSS[0]],capture_output=True,text=True)
chk(r.returncode==0,'JS node --check 通过')

# ---- 4. 桩真跑：函数级 ----
def grab(name):
    m=re.search(r'^'+re.escape(name)+r'\(\) \{.*?^\}',D,re.M|re.S)
    return m.group(0) if m else ''
FN=['cpu_pct','mem_total_mb','mem_avail_mb']
chk(all(grab(x) for x in FN),'3 个真值函数可从真实脚本原样提取（桩不复制实现）')
t=tempfile.mkdtemp(prefix='ztjm-r322-')
code='CPU_PREV='+t+'/cpu.prev\n'+'\n'.join(grab(x) for x in FN)+'''
echo "cpu1=[$(cpu_pct)]"; echo "cpu2=[$(cpu_pct)]"; echo "cpu3=[$(cpu_pct)]"
echo "total=[$(mem_total_mb)]"; echo "avail=[$(mem_avail_mb)]"
'''
r=subprocess.run(['sh','-c',code],capture_output=True,text=True)
out=dict(l.split('=',1) for l in r.stdout.strip().splitlines() if '=' in l)
def val(k): return out.get(k,'[]')[1:-1]
chk(r.returncode==0 and val('cpu1')=='','桩：首次无 /proc/stat 前值 → cpu_pct 输出空（→ null → --），不编造')
c2,c3=val('cpu2'),val('cpu3')
vals=[v for v in (c2,c3) if v.isdigit()]
# 极短间隔内 /proc/stat 总 jiffies 可能不变（dt=0），此时函数按设计输出空、不编造；
# 桩只要求"第二/三次至少一次出真值"，不要求每一次都必出，避免自检偶发失败。
chk(len(vals)>=1 and all(0<=int(v)<=100 for v in vals),
    '桩：第二/三次至少一次出真值 cpu_pct='+c2+'/'+c3+'（0~100 整数；dt=0 时空值符合铁律）')
mt,ma=val('total'),val('avail')
chk(mt.isdigit() and ma.isdigit() and int(mt)>0 and 0<=int(ma)<=int(mt),
    '桩：内存总量='+mt+'MB / 剩余内存='+ma+'MB 均为 /proc/meminfo 真值且自洽')

# ---- 5. 桩真跑：整 CGI 两次轮询 ----
import shutil
shutil.rmtree(t,ignore_errors=True)
import shutil
for f in ['/tmp/ztjm-data.cache','/tmp/ztjm-data.ts','/tmp/ztjm-r322-cgi.prev']:
    try: os.remove(f)
    except OSError: pass
shutil.rmtree('/tmp/ztjm-data.lock',ignore_errors=True)
cgi=D.replace('CPU_PREV=/tmp/ztjm-cpu.prev','CPU_PREV=/tmp/ztjm-r322-cgi.prev')
def clean_cgi_tmp():
    # 每次采集前清 CGI 结果缓存 / 时间戳 / 并发锁目录（只保留 /proc/stat 前值），
    # 不用 sleep 卡 TTL：否则并发锁未清或缓存命中会让"次帧真值"断言偶发失败。
    for f in ['/tmp/ztjm-data.cache','/tmp/ztjm-data.ts']:
        try: os.remove(f)
        except OSError: pass
    import shutil; shutil.rmtree('/tmp/ztjm-data.lock',ignore_errors=True)
def runcgi():
    clean_cgi_tmp()
    r=subprocess.run(['sh','-c',cgi],capture_output=True,text=True,timeout=60)
    _,_,body=r.stdout.partition('\n\n')
    return r.returncode,r.stderr,json.loads(body)
rc1,err1,d1=runcgi()
# 同样允许 /proc/stat 增量 dt=0 的合理空值：最多再轮询 3 次直到 cpu_pct 收敛真值
rcl,errl,dl=rc1,err1,d1; tries=1
while tries<4 and not isinstance(dl['system']['cpu_pct'],int):
    rcl,errl,dl=runcgi(); tries+=1
chk(rc1==0 and rcl==0 and not err1 and not errl,'整 CGI %d 次 exit=0、stderr 空'%tries)
chk(len(d1)==13 and len(dl)==13 and list(d1.keys())==list(dl.keys()),
    '整 CGI 仍为合法 13 段 JSON（段名未变）')
chk(d1['system']['cpu_pct'] is None and isinstance(dl['system']['cpu_pct'],int),
    '整 CGI：第 1 次 cpu_pct=null → --；后续收敛真值='+str(dl['system']['cpu_pct'])+'（第 %d 次）'%tries)
S=dl['system']
chk(all(k in S for k in ['cpu_pct','mem_pct','mem_total_mb','mem_avail_mb','load_pct','disk_pct','temp_c','uptime_s']),
    '整 CGI：system 段 8 项系统状态真值字段齐')
chk(S['mem_total_mb']>0 and 0<=S['mem_avail_mb']<=S['mem_total_mb'] and 0<=S['mem_pct']<=100,
    '整 CGI：内存总量/剩余内存/使用率同口径自洽')
chk(S['load_pct']!=S['cpu_pct'] or S['load_pct'] is None,
    '整 CGI：1 分钟负载与 CPU 使用率是两套口径（不拿负载冒充 CPU）')
for f in ['/tmp/ztjm-data.cache','/tmp/ztjm-data.ts','/tmp/ztjm-r322-cgi.prev']:
    try: os.remove(f)
    except OSError: pass

# ---- 6. 护栏接线 ----
LC=rd('scripts/local-check.sh')
chk('== 40.' in LC and 'verify-system-status.sh' in LC and '== 41.' in LC
    and 'verify-gauges.sh' in LC,'自检第 40/41 项调用本复核与仪表盘复核脚本')
chk('## 52.' in rd('配置清单.md') and '## R322' in rd('修改日志.md')
    and '五之三十' in rd('核验报告.md') and 'R322' in rd('修改原则.md')
    and 'R322' in rd('交付标准说明.md') and 'R322' in rd('界面更新记录.md')
    and 'UBNT 灰主题与登录门禁' in rd('清空重建说明.md') and 'UBNT 式中性灰' in rd('README.md'),
    '六份文档 + 现行说明 + 门面：R323 仪表盘实质口径存续（R324 已升级现行说明）')

print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R323 复核通过：12 页仪表盘接线 / 后端真值字段 / 三处 JS 一致 / 函数级与整 CGI 桩实跑（首帧 null、次帧真值）/ 13 段 JSON 契约未破 全部可复验')
PY
