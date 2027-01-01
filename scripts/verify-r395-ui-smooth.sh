#!/bin/sh
# R395/R403 · 自检第 103 项：文件传输入口两内核可见 / 4 条候选（含 5.4 软件包管理页）/ boot 接线不中断 / 丝滑低占用不变量
# R411 口径注：本项核的是「历史归档三份 JS」的当时口径（DOMContentLoaded 探测）；现行共享
# package/ztjm-theme-common/.../ztjm.js 的探测触发时机由第 118/120 项护栏负责，两套不打架。
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import io,os,sys,glob,tempfile,subprocess,shutil
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
ADM=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/admin.htm',
     'package/luci-theme-ap-wds-ztjm/files/usr/lib/lua/luci/view/ztjm/admin.htm',
     'resources-5.4/resources/luci-static/ztjm/admin.htm',
     'resources-6.18/resources/luci-static/ztjm/admin.ut']
JS=['package/luci-theme-ap-wds-ztjm/files/www/luci-static/ztjm/js/ztjm.js',
    'resources-5.4/resources/luci-static/ztjm/js/ztjm.js',
    'resources-6.18/resources/luci-static/ztjm/js/ztjm.js']
# ---- 1. 入口：4 份页面同款、默认隐藏 ----
chk(all('id="ztjmFileTransfer"' in rd(p) and 'style="display:none"' in rd(p) and '>文件传输</a>' in rd(p) for p in ADM),
    '4 份 admin 页（5.4/6.18 同款）均有文件传输入口，默认隐藏待能力探测')
chk(all('/cgi-bin/luci/admin/system/filetransfer' in rd(p) for p in ADM),
    '入口默认 href 仍指 LuCI 文件传输页（命中能力探测后由 JS 改写成实际可用路径）')
chk(all('固件仓文件传输页或软件包管理页可用时' in rd(p) for p in ADM),
    '4 份 admin 页 title 写明文件传输页或软件包管理页两种命中形态（R403 新口径）')
# ---- 2. JS 能力探测：3 份同款、串行最多 4 GET、命中才显示 ----
chk(all('bindFileTransfer' in rd(p) and 'ZTJM_FILETRANSFER_PATHS' in rd(p) and 'b.style.display' in rd(p) for p in JS),
    '3 份 JS 均有 bindFileTransfer 能力探测（命中才显示，不硬编造插件已装）')
chk(all(rd(p).count("'/cgi-bin/luci/admin") == 4 for p in JS),
    '候选路径恰好 4 条，串行探测、命中即停（零轮询、零新增定时器）')
chk(all(rd(p).rstrip().split("'/cgi-bin/luci/admin/system/package-manager'")[0].count("'/cgi-bin/luci/admin")==3
        and "'/cgi-bin/luci/admin/system/package-manager'" in rd(p) for p in JS),
    'R403 第 4 条候选 = /cgi-bin/luci/admin/system/package-manager 且置于末尾（6.18 命中第 1 条即停、5.4 由其兜住）')
C=rd('resources-5.4/firmware-config/nwrt/config/.config.vs010')
chk('CONFIG_PACKAGE_luci-app-opkg=y' in C and '# CONFIG_PACKAGE_luci-app-filetransfer is not set' in C
    and '# CONFIG_PACKAGE_luci-app-filebrowser is not set' in C,
    '5.4 固化快照真值：luci-app-opkg=y / 无 luci-app-filetransfer / 无 luci-app-filebrowser（补候选的实证依据，无需用户下载包）')
# node 实桩：抽取探测函数，命中 200 → 显示并改 href；全部 404/超时 → 保持隐藏
J=rd(JS[0])
a=J.index('var ZTJM_FILETRANSFER_PATHS')
b=J.index('document.addEventListener(\'DOMContentLoaded\', function () { safeStep(\'filetransfer\'', a)
fn=J[a:b]
T=tempfile.mkdtemp(prefix='ztjm-r395-ft-')
for status,expect,hits in [('200',True,1),('404',False,4)]:
    stub='''var shown=false, href0='/orig', GETS=0;
var b={ href: href0, style:{display:'none'} };
var document={ getElementById:function(){ return b; } };
function XMLHttpRequest(){
  this.readyState=0; this.status=0;
  this.open=function(){}; this.send=function(){ GETS++; this.readyState=4; this.status=%s; this.onreadystatechange(); };
}
'''%status+fn+'''
bindFileTransfer();
console.log(JSON.stringify({shown:b.style.display==='',href:b.href,GETS:GETS}));
'''
    f=T+'/t.js'; io.open(f,'w',encoding='utf-8').write(stub)
    o=subprocess.run(['node',f],capture_output=True,text=True)
    import json
    d=json.loads(o.stdout.strip().splitlines()[-1])
    chk(d['shown']==expect and d['GETS']==hits and (expect is False or d['href']=='/cgi-bin/luci/admin/system/filetransfer'),
        '实桩 status=%s：显示=%s、请求数=%d（命中即停 / 全失败不刷屏）'%(status,expect,hits))
# R403 追加实桩：前三条 404、第 4 条 200 → 命中 package-manager 并改 href，请求数 4
stub4='''var shown=false, href0='/orig', GETS=0, seq=[];
var b={ href: href0, style:{display:'none'} };
var document={ getElementById:function(){ return b; } };
function XMLHttpRequest(){
  var self=this; self.readyState=0; self.status=0;
  self.open=function(m,u){ self.u=u; };
  self.send=function(){ GETS++; seq.push(self.u); self.readyState=4;
    self.status = (GETS===4 ? 200 : 404); self.onreadystatechange(); };
}
'''+fn+'''
bindFileTransfer();
console.log(JSON.stringify({shown:b.style.display==='',href:b.href,GETS:GETS,seq:seq}));
'''
f=T+'/t4.js'; io.open(f,'w',encoding='utf-8').write(stub4)
o=subprocess.run(['node',f],capture_output=True,text=True)
import json as _json
d4=_json.loads(o.stdout.strip().splitlines()[-1])
chk(d4['shown'] is True and d4['GETS']==4 and d4['href']=='/cgi-bin/luci/admin/system/package-manager'
    and d4['seq'][-1]=='/cgi-bin/luci/admin/system/package-manager',
    'R403 实桩 5.4 形态：前三条 404 → 第 4 条 200 命中 package-manager，href 改写、入口显示，共 4 次请求')
shutil.rmtree(T,ignore_errors=True)
# ---- 3. boot 分段容错 ----
for p in JS:
    s=rd(p)
    seg=s[s.index('function boot()'):s.index("if (document.readyState === 'loading')")]
    chk(seg.count('safeStep(')>=10 and 'safeStep(\'tabs\', wireTabsAndConfig)' in seg and 'safeStep(\'pull\', pull)' in seg,
        'boot 接线分段容错（%d 段，任一段异常后续按钮照样挂上）：%s'%(seg.count('safeStep('),p.split('/')[0]))
chk(all('function safeStep(' in rd(p) for p in JS),'3 份 JS 均有 safeStep（只 try/catch，不吞错误刷屏）')
# ---- 4. 归一条件：两内核保留固件仓原生皮 ----
S34=rd('package/ztjm-suite/files/etc/uci-defaults/34_ztjm-entry-guard')
E=rd('package/ztjm-role/files/usr/sbin/ztjm-role')
HDR=rd('package/ztjm-suite/files/usr/lib/lua/luci/view/themes/ztjm/header.htm')
chk("grep -q 'ZTJM_LUCI_FULL_TEMPLATE'" in S34 and "grep -q 'ZTJM_LUCI_FULL_TEMPLATE'" in E,
    '34 与引擎双重判定：Lua 线 + 完整主题模板标记才归一')
chk('ZTJM_LUCI_FULL_TEMPLATE' not in HDR,
    'R374 最小模板不带标记 → 5.4/6.18 一律零归一，固件仓插件菜单正常显示、可点')
# ---- 5. 丝滑低占用不变量 ----
J0=rd(JS[0])
chk(J0.count('setInterval(beat, 1000)')==1 and J0.count('setInterval(')==1,
    '全页唯一 1s 常驻表（连接时长并入主心跳）')
chk('inflight' in J0 and 'document.hidden === true' in J0 and 'x.timeout = 4000' in J0,
    'inflight 闸 / 隐藏页停表 / 4s 超时，请求不堆积')
chk('sigOf(' in J0 and 'sigCache' in J0 and 'innerHTML' in J0 and J0.count('innerHTML')==2,
    '表格数据签名不变不重建 DOM（仅 2 处空态 innerHTML）')
chk("isFinite(s) && s >= 3 && s <= 60" in J0 and 'setTimeout(pull, pollMs)' in J0,
    '链式 setTimeout 拉取 3~60s 可配，不回退定频轮询')
chk('setInterval' not in fn and 'setTimeout' not in fn,
    '文件传输能力探测零定时器、零常驻（只在 DOMContentLoaded 跑一次）')
chk('verify-r395-ui-smooth.sh' in rd('scripts/local-check.sh') and '== 103.' in rd('scripts/local-check.sh'),
    '第 103 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R395 复核通过：文件传输入口两内核同款（能力探测实桩）/ boot 分段容错 / 双零归一 / 丝滑低占用不变量')
PY
