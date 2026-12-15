# -*- coding: utf-8 -*-
"""R176 预览页生成器：单文件 HTML，样式与 r176-ui.css 同源。
用法: python3 gen_pages.py   ->  ../R176-full/*.html
"""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), 'R176-full')
os.makedirs(OUT, exist_ok=True)

CSS = r'''
:root{--nw-bg:#0e1116;--nw-card:#161b22;--nw-card2:#1c2230;--nw-line:#232a35;--nw-fg:#e6edf3;--nw-fg2:#9aa7b8;--nw-fg3:#6e7d91;
--nw-green:#3fb950;--nw-org:#f0a04b;--nw-red:#f85149;--nw-blue:#58a6ff;--nw-cyan:#39c5cf;--nw-purple:#a371f7;--nw-warn:#d29922;
--nw-r:#10px;--nw-fs:16px;--nw-fs-top:1.0625rem;--nw-fs-nav:0.9688rem;--nw-fs-kpi:1.0938rem;--nw-fs-row:0.9375rem;--nw-scale:1}
html[data-nw-skin="light"]{--nw-bg:#f5f7fa;--nw-card:#ffffff;--nw-card2:#f0f3f7;--nw-line:#dde3ea;--nw-fg:#1c2128;--nw-fg2:#5b6675;--nw-fg3:#8b95a5;
--nw-green:#1a7f37;--nw-org:#bf6a02;--nw-red:#cf222e;--nw-blue:#0969da;--nw-cyan:#0e8f96;--nw-purple:#8250df;--nw-warn:#9a6700}
*{box-sizing:border-box;margin:0;padding:0}
body{background:var(--nw-bg);color:var(--nw-fg);font-family:"WenQuanYi Micro Hei","Microsoft YaHei",system-ui,sans-serif;
 font-size:var(--nw-fs);line-height:1.6;-webkit-font-smoothing:antialiased;transition:background .25s ease,color .25s ease}
.mono{font-family:ui-monospace,Menlo,Consolas,monospace}
.wrap{display:flex;min-height:100vh}
/* ===== 左侧导航：宽 15rem，字号跟随根 ===== */
.side{width:15rem;flex:0 0 15rem;background:var(--nw-card);border-right:1px solid var(--nw-line);padding:.9rem .7rem;display:flex;flex-direction:column;gap:.4rem;transition:background .25s}
.brand{padding:.5rem .55rem .85rem;border-bottom:1px solid var(--nw-line);margin-bottom:.35rem}
.brand b{display:block;font-size:1.125rem;letter-spacing:.5px}
.brand span{font-size:.75rem;color:var(--nw-fg3);font-family:ui-monospace,Menlo,monospace}
.nav{display:flex;align-items:center;gap:.65rem;padding:.62rem .7rem;border-radius:8px;color:var(--nw-fg2);
 font-size:var(--nw-fs-nav);font-weight:600;cursor:pointer;text-decoration:none;transition:background .15s,color .15s}
.nav:hover{background:var(--nw-card2);color:var(--nw-fg)}
.nav.on{background:rgba(88,166,255,.14);color:var(--nw-blue);box-shadow:inset 0 0 0 1px rgba(88,166,255,.3)}
.nav .arw{margin-left:auto;opacity:.55}
.ic{width:1.45rem;height:1.45rem;flex:0 0 1.45rem;border-radius:5px;display:inline-flex;align-items:center;justify-content:center;
 font-size:.86rem;font-weight:800;color:#fff;line-height:1}
.ic.b{background:linear-gradient(135deg,#3b82f6,#1d4ed8)}.ic.g{background:linear-gradient(135deg,#3fb950,#1a7f37)}
.ic.o{background:linear-gradient(135deg,#f0a04b,#bf6a02)}.ic.c{background:linear-gradient(135deg,#39c5cf,#0e8f96)}
.ic.p{background:linear-gradient(135deg,#a371f7,#8250df)}.ic.r{background:linear-gradient(135deg,#f85149,#cf222e)}
.side .foot{margin-top:auto;font-size:.72rem;color:var(--nw-fg3);text-align:center;padding-top:.6rem;border-top:1px solid var(--nw-line)}
/* ===== 主区 ===== */
.main{flex:1;min-width:0;display:flex;flex-direction:column}
.top{display:flex;align-items:center;gap:.5rem;flex-wrap:wrap;padding:.5rem .85rem;background:var(--nw-card);
 border-bottom:1px solid var(--nw-line);font-size:var(--nw-fs-top)}
.kv{display:flex;align-items:baseline;gap:.34rem;white-space:nowrap;padding:0 .3rem}
.kv .k{color:var(--nw-fg3);font-size:.8em}
.kv .v{font-weight:700;font-size:1em}
.kv .v.strong{font-weight:800}
.sp{flex:1 1 auto;min-width:.5rem}
.bar{width:6.5rem;height:.5rem;border-radius:4px;background:var(--nw-card2);overflow:hidden;display:inline-block;vertical-align:middle;
 box-shadow:inset 0 0 0 1px var(--nw-line)}
.bar>i{display:block;height:100%;background:linear-gradient(90deg,#3fb950,#56d364)}
.acts{display:flex;align-items:center;gap:.4rem;flex-wrap:wrap}
.btn{border:1px solid var(--nw-line);background:var(--nw-card2);color:var(--nw-fg);border-radius:7px;padding:.34rem .62rem;
 font-size:.85rem;font-weight:700;cursor:pointer;white-space:nowrap;transition:.15s}
.btn:hover{border-color:var(--nw-blue);color:var(--nw-blue)}
.btn.on{background:var(--nw-blue);color:#fff;border-color:var(--nw-blue)}
.pill{display:inline-flex;align-items:center;gap:.34rem;border-radius:999px;padding:.26rem .7rem;font-size:.85rem;font-weight:800;white-space:nowrap}
.pill.master{background:rgba(63,185,80,.15);color:var(--nw-green);box-shadow:inset 0 0 0 1px rgba(63,185,80,.4)}
.pill.client{background:rgba(240,160,75,.15);color:var(--nw-org);box-shadow:inset 0 0 0 1px rgba(240,160,75,.4)}
.pill.ro{background:rgba(154,167,184,.12);color:var(--nw-fg2);box-shadow:inset 0 0 0 1px var(--nw-line);cursor:default}
.body{flex:1;min-height:0;display:flex;flex-direction:column;padding:.75rem .85rem;gap:.7rem}
/* ===== KPI ===== */
.kpis{display:grid;grid-template-columns:repeat(auto-fit,minmax(9.5rem,1fr));gap:.6rem}
.kpi{background:var(--nw-card);border:1px solid var(--nw-line);border-radius:var(--nw-r);padding:.6rem .7rem;transition:.2s}
.kpi:hover{border-color:var(--nw-blue);transform:translateY(-1px)}
.kpi .t{font-size:.82rem;color:var(--nw-fg3);font-weight:700}
.kpi .m{font-size:var(--nw-fs-kpi);font-weight:800;margin-top:.16rem}
.kpi .s{font-size:.76rem;color:var(--nw-fg3);margin-top:.1rem}
/* ===== 左右分栏 ===== */
.cols{display:grid;grid-template-columns:minmax(0,1.02fr) minmax(0,1fr);gap:.7rem;flex:1;min-height:0}
.col{display:flex;flex-direction:column;gap:.6rem;min-width:0;min-height:0}
.card{background:var(--nw-card);border:1px solid var(--nw-line);border-radius:var(--nw-r);padding:.62rem .75rem;min-width:0}
.card>h4{font-size:.95rem;font-weight:800;margin-bottom:.45rem;display:flex;align-items:center;gap:.4rem}
.card>h4 .tag{margin-left:auto;font-size:.72rem;font-weight:700;color:var(--nw-fg3)}
.rows{display:flex;flex-direction:column;gap:.3rem}
.row{display:flex;align-items:baseline;gap:.5rem;font-size:var(--nw-fs-row);padding:.16rem 0;min-width:0}
.row .k{color:var(--nw-fg3);flex:0 0 auto;min-width:5.2rem;font-weight:600}
.row .v{font-weight:700;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.row .v.mono{font-family:ui-monospace,Menlo,monospace;font-weight:600}
.g{color:var(--nw-green)}.o{color:var(--nw-org)}.r{color:var(--nw-red)}.c2{color:var(--nw-cyan)}.dim{color:var(--nw-fg3)}
.grid2{display:grid;grid-template-columns:1fr 1fr;gap:.5rem}
.box{background:var(--nw-card2);border:1px solid var(--nw-line);border-radius:8px;padding:.5rem .6rem;min-width:0}
.box .bt{font-size:.8rem;color:var(--nw-fg3);font-weight:700;margin-bottom:.3rem}
/* 天线条 */
.bars{display:flex;gap:3px;align-items:flex-end;height:1.15rem}
.bars i{flex:1;border-radius:2px;background:var(--nw-line)}
.bars i.l.g{background:var(--nw-green)}.bars i.l.o{background:var(--nw-org)}.bars i.l.r{background:var(--nw-red)}
.scale{display:flex;justify-content:space-between;font-size:.68rem;color:var(--nw-fg3);margin-top:.2rem}
/* 网口 */
.ports{display:grid;grid-template-columns:repeat(auto-fit,minmax(6.6rem,1fr));gap:.45rem}
.port{background:var(--nw-card2);border:1px solid var(--nw-line);border-radius:8px;padding:.42rem .5rem;text-align:center}
.port .pn{font-size:.78rem;font-weight:800;color:var(--nw-fg2)}
.port .pl{height:.34rem;border-radius:3px;background:var(--nw-line);margin:.3rem 0 .26rem;overflow:hidden}
.port .pl i{display:block;height:100%;background:var(--nw-green)}
.port .ps{font-size:.7rem;color:var(--nw-fg3);line-height:1.35}
.port.up{border-color:rgba(63,185,80,.45)}.port.down{opacity:.6}.port.down .pl i{background:var(--nw-fg3)}
/* Ping */
.pctl{display:flex;gap:.35rem;flex-wrap:wrap;align-items:center;margin-bottom:.45rem}
.in{background:var(--nw-card2);border:1px solid var(--nw-line);color:var(--nw-fg);border-radius:6px;padding:.26rem .45rem;
 font-size:.85rem;font-family:ui-monospace,Menlo,monospace;min-width:0;width:8.6rem}
.ping4{display:grid;grid-template-columns:repeat(4,1fr);gap:.4rem;margin-bottom:.45rem}
.pbox{background:var(--nw-card2);border:1px solid var(--nw-line);border-radius:7px;padding:.34rem .4rem;text-align:center}
.pbox .t{font-size:.72rem;color:var(--nw-fg3);font-weight:700}
.pbox .m{font-size:1.02rem;font-weight:800}
.scroll{overflow:auto;overscroll-behavior:contain;scrollbar-width:thin;scrollbar-color:var(--nw-line) transparent}
.scroll::-webkit-scrollbar{width:8px;height:8px}
.scroll::-webkit-scrollbar-thumb{background:var(--nw-line);border-radius:4px}
.tbl{width:100%;border-collapse:collapse;font-size:.84rem}
.tbl th{position:sticky;top:0;background:var(--nw-card2);color:var(--nw-fg3);font-size:.76rem;font-weight:800;text-align:left;
 padding:.3rem .4rem;border-bottom:1px solid var(--nw-line);z-index:1}
.tbl td{padding:.26rem .4rem;border-bottom:1px solid rgba(35,42,53,.5);white-space:nowrap}
.tbl td.w{white-space:normal;word-break:break-all}
.pinglog{max-height:13.5rem}
.dot{width:.44rem;height:.44rem;border-radius:50%;display:inline-block;margin-right:.3rem;vertical-align:middle}
.spark{height:2.6rem;display:flex;align-items:flex-end;gap:2px;padding:.25rem .3rem;background:var(--nw-card2);
 border:1px solid var(--nw-line);border-radius:7px;margin-top:.4rem}
.spark i{flex:1;background:var(--nw-cyan);border-radius:1px;opacity:.85}
.spark i.bad{background:var(--nw-red)}
.more{font-size:.8rem;color:var(--nw-blue);cursor:pointer;padding:.3rem;text-align:center;font-weight:700}
/* 罗盘 */
.compass{width:4.6rem;height:4.6rem;border-radius:50%;border:1px solid var(--nw-line);background:var(--nw-card2);
 position:relative;flex:0 0 4.6rem;margin-left:auto}
.compass .n{position:absolute;top:.2rem;left:50%;transform:translateX(-50%);font-size:.66rem;color:var(--nw-red);font-weight:800}
.compass .needle{position:absolute;top:50%;left:50%;width:0;height:0;transform-origin:0 50%}
.compass .needle:before{content:"";position:absolute;left:-.3rem;top:-.26rem;border:.3rem solid transparent;border-right-color:var(--nw-org)}
.hbox{display:flex;align-items:center;gap:.6rem}
/* 系统信息 */
.sysgrid{display:grid;grid-template-columns:repeat(auto-fit,minmax(15rem,1fr));gap:.6rem}
@media (max-width:1180px){.cols{grid-template-columns:1fr}}
@media (max-width:860px){.side{width:3.4rem;flex-basis:3.4rem}.side .txt,.side .foot,.brand span,.brand b{display:none}
 .nav{justify-content:center;padding:.55rem 0}.top{font-size:.95rem}}
'''
JS = r'''
(function(){
 var D=document,H=html=>html;
 /* 深浅切换 */
 function skin(){var h=document.documentElement;var L=h.getAttribute('data-nw-skin')==='light';
  h.setAttribute('data-nw-skin',L?'dark':'light');try{localStorage.setItem('nw-skin',L?'dark':'light')}catch(e){}
  document.querySelectorAll('[data-nw-skinbtn]').forEach(function(b){b.textContent=L?'☀':'☾';b.title=L?'切换深色':'切换浅色'});}
 document.addEventListener('click',function(e){var b=e.target.closest('[data-nw-skinbtn]');if(b){skin();return;
  var m=e.target.closest('[data-nw-modebtn]');
  if(m&&document.documentElement.getAttribute('data-nw-mode')==='WDS'){location.href='wds-client.html'}else if(m){alert('预览页：固件内写入 UCI 并自动变更 IP')}
  var a=e.target.closest('[data-nw-adv]');if(a){location.href='advanced.html'}
  var bk=e.target.closest('[data-nw-back]');if(bk){location.href=(bk.dataset.nwBack||'wds-main.html')}
  var mr=e.target.closest('[data-nw-more]');if(mr){mr.style.display='none';mr.parentNode.querySelectorAll('.hide').forEach(function(n){n.style.display=''})}
 }});
 try{var s=localStorage.getItem('nw-skin');if(s)document.documentElement.setAttribute('data-nw-skin',s)}catch(e){}
 document.querySelectorAll('[data-nw-skinbtn]').forEach(function(b){b.textContent=document.documentElement.getAttribute('data-nw-skin')==='light'?'☀':'☾'});
 /* 时钟 */
 function clk(){var d=new Date(),p=function(n){return n<10?'0'+n:''+n};
  var t=d.getFullYear()+'-'+p(d.getMonth()+1)+'-'+p(d.getDate())+' '+p(d.getHours())+':'+p(d.getMinutes())+':'+p(d.getSeconds());
  document.querySelectorAll('[data-nw-clock]').forEach(function(n){n.textContent=t});}
 clk();setInterval(clk,1000);
 /* 自适应字号：容器宽度 -> 根字号 15~18px */
 function fit(){var m=document.querySelector('.main');if(!m)return;
  var w=m.clientWidth,fs=15;if(w>=1500)fs=18;else if(w>=1200)fs=17;else if(w>=1000)fs=16.25;else if(w>=820)fs=15.75;
  document.documentElement.style.setProperty('--nw-fs',fs+'px');
  document.documentElement.style.setProperty('--nw-fs-top',(fs*1.03)+'px');
  document.documentElement.style.setProperty('--nw-fs-nav',(fs*0.96)+'px');
  document.documentElement.style.setProperty('--nw-fs-kpi',(fs*1.08)+'px');
  document.documentElement.style.setProperty('--nw-fs-row',(fs*0.96)+'px');}
 fit();window.addEventListener('resize',fit);
 /* Ping 模拟（预览用；固件内由 R172 走 fs.exec ping） */
 var t0=0,rows=[],timer=null;
 function rnd(){var r=Math.random();if(r<0.06)return null;return (1.6+Math.random()*4.2).toFixed(1)}
 function line(){t0++;var v=rnd(),d=new Date(),p=function(n){return n<10?'0'+n:''+n};
  rows.unshift({n:t0,t:p(d.getHours())+':'+p(d.getMinutes())+':'+p(d.getSeconds()),v:v});
  if(rows.length>10)rows.pop();render()}
 function render(){var tb=document.querySelector('[data-nw-pinglog]');if(!tb)return;
  tb.innerHTML=rows.map(function(r){var cls=r.v===null?'r':(r.v>50?'o':'g'),txt=r.v===null?'请求超时':r.v+' ms';
   return '<tr><td class="mono">'+r.n+'</td><td class="mono">'+r.t+'</td><td class="mono">172.10.10.242</td>'+
   '<td class="'+cls+'"><span class="dot" style="background:currentColor"></span>'+txt+'</td></tr>'}).join('');
  var ok=rows.filter(function(r){return r.v!==null}),sp=document.querySelector('[data-nw-spark]');
  if(sp){sp.innerHTML=rows.slice().reverse().map(function(r){var h=r.v===null?2:Math.max(3,Math.round(14-Math.min(r.v,10)));
   return '<i class="'+(r.v===null?'bad':'')+'" style="height:'+h+'px"></i>'}).join('')}
  var avg=ok.length?(ok.reduce(function(a,b){return a+parseFloat(b.v)},0)/ok.length).toFixed(1):'—';
  var loss=rows.length?Math.round((rows.length-ok.length)/rows.length*100):0;
  var mx=ok.length?Math.max.apply(null,ok.map(function(r){return parseFloat(r.v)})):0;
  var mn=ok.length?Math.min.apply(null,ok.map(function(r){return parseFloat(r.v)})):0;
  set('[data-nw-pavg]',avg);set('[data-nw-ploss]',loss+'%');set('[data-nw-pjitter]',ok.length>1?(mx-mn).toFixed(1)+' ms':'—');
  set('[data-nw-pstate]',loss===100?'不通':(loss>0?'不稳':'● 通'));
  var el=document.querySelector('[data-nw-pstate]');if(el)el.className='m '+(loss===100?'r':(loss>0?'o':'g'))}
 function set(s,v){document.querySelectorAll(s).forEach(function(n){n.textContent=v})}
 document.addEventListener('click',function(e){
  var s=e.target.closest('[data-nw-ping]');if(!s)return;var a=s.dataset.nwPing;
  if(a==='start'){if(timer)return;s.textContent='⏹ 停止';s.classList.add('on');line();timer=setInterval(line,2000)}
  else if(a==='stop'){clearInterval(timer);timer=null;s.textContent='▶ 开始';s.classList.remove('on')}
  else if(a==='clear'){rows=[];t0=0;render()}});
 render();
})();
'''
NAV = {'wds': [('b','仪','仪表盘'),('g','线','无线状态'),('o','系','系统'),('c','服','服务'),('p','网','网络'),('r','退','退出')],
       'ap':  [('b','仪','仪表盘'),('g','线','无线状态'),('o','系','系统'),('c','服','服务'),('p','网','网络'),('r','退','退出')],
       'adv': [('b','仪','仪表盘'),('g','线','无线'),('o','系','系统'),('c','服','服务'),('p','网','网络'),('r','退','退出')]}
def nav(mode, on, brand, ver):
    h=['<aside class="side"><div class="brand"><b>%s</b><span>%s</span></div>'%(brand,ver)]
    for i,(c,g,t) in enumerate(NAV[mode]):
        h.append('<a class="nav %s"><span class="ic %s">%s</span><span class="txt">%s</span>%s</a>'
                 % ('on' if i==on else '',c,g,t,'<span class="arw">›</span>' if i<4 else ''))
    h.append('<div class="foot">品牌方块 W·图标随皮段走</div></aside>')
    return ''.join(h)
def page(mode, title, top, body):
    return ('<!DOCTYPE html><html lang="zh-CN" data-nw-skin="dark" data-nw-mode="%s"><head><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width,initial-scale=1"><title>%s</title><style>%s</style></head>'
            '<body><div class="wrap">%%s<div class="main"><div class="top">%s</div><div class="body">%s</div></div></div>'
            '<script>%s</script></body></html>') % (mode, title, CSS, top, body, JS)

PORTS = '''<div class="card"><h4>有线网口 <span class="tag">交换机 · VLAN 透传</span></h4><div class="ports">
<div class="port up"><div class="pn">WAN</div><div class="pl"><i style="width:62%"></i></div><div class="ps">1000M 全双工<br>↑12.4 ↓36.6 MB/s</div></div>
<div class="port up"><div class="pn">LAN1</div><div class="pl"><i style="width:44%"></i></div><div class="ps">1000M 全双工<br>对端主 AP</div></div>
<div class="port up"><div class="pn">LAN2</div><div class="pl"><i style="width:8%"></i></div><div class="ps">1000M 全双工<br>摄像头</div></div>
<div class="port up"><div class="pn">LAN3</div><div class="pl"><i style="width:3%"></i></div><div class="ps">1000M 全双工<br>NVR</div></div>
<div class="port down"><div class="pn">LAN4</div><div class="pl"><i style="width:0%"></i></div><div class="ps">未连接</div></div>
</div></div>'''
TOPL = ('<div class="kv"><span class="k">本机</span><span class="v strong">RAX3000Q / 172.10.10.242</span></div>'
        '<div class="kv"><span class="k">本机 SSID</span><span class="v mono">nwrt-wds-5GHz</span></div>'
        '<div class="kv"><span class="k">无线</span><span class="v">5745 MHz / ch149 · -24 dBm</span></div>'
        '<div class="kv"><span class="k">流量</span><span class="v">↑2.4 <span class="dim">/</span> ↓36.6 MB/s</span></div>'
        '<div class="kv"><span class="k">CPU</span><span class="v">4% <span class="dim">负载 0.21</span></span></div>'
        '<div class="kv"><span class="k">内存</span><span class="v">49% <span class="dim">可用 412 MB</span></span></div>'
        '<div class="kv"><span class="k">运行</span><span class="v">3天7小时</span></div>'
        '<div class="kv"><span class="k">时间</span><span class="v mono" data-nw-clock>—</span></div>'
        '<div class="kv"><span class="k">信道利用</span><span class="v"><span class="bar"><i style="width:71%"></i></span> 71%</span></div>')
def top_right(mode):
    if mode=='WDS':
        return ('<div class="sp"></div><div class="acts">'
                '<span class="pill master" data-nw-mode="WDS">WDS 主</span>'
                '<button class="btn" data-nw-modebtn>⇄ 转为 WDS 客</button>'
                '<button class="btn" data-nw-skinbtn title="深浅切换">☾</button>'
                '<button class="btn" data-nw-adv>⚙ 高级后台</button></div>')
    if mode=='AP':
        return ('<div class="sp"></div><div class="acts">'
                '<span class="pill ro" data-nw-mode="AP">AP 模式</span>'
                '<button class="btn" data-nw-skinbtn title="深浅切换">☾</button>'
                '<button class="btn" data-nw-adv>⚙ 高级后台</button></div>')
    return ('<div class="sp"></div><div class="acts">'
            '<button class="btn" data-nw-skinbtn title="深浅切换">☾</button>'
            '<button class="btn" data-nw-back data-nw-back-url="wds-main.html">⤺ 返回默认界面</button></div>')
KPIS=[('桥接时长','2天4小时','自 12-13 17:02'),('所在频段','5 GHz','信道 149'),('频率 / 信道','5745 MHz / 149','160 MHz 带宽'),
      ('发射功率','24 dBm','iwinfo 真值'),('连接模式','WDS','4addr 桥接'),('对端链路','已连接','2402 Mbps')]
def kpis(items):
    return '<div class="kpis">'+''.join('<div class="kpi"><div class="t">%s</div><div class="m">%s</div><div class="s">%s</div></div>'%k for k in items)+'</div>'

# ---------- WDS 主模式 ----------
left = ('<div class="card"><h4>本端 <span class="tag">主模式</span></h4><div class="grid2">'
 '<div><div class="rows">'
 '<div class="row"><span class="k">SSID</span><span class="v mono">nwrt-wds-5GHz</span></div>'
 '<div class="row"><span class="k">型号 / IP</span><span class="v">RAX3000Q / 172.10.10.242</span></div>'
 '<div class="row"><span class="k">MAC</span><span class="v mono">4A:15:60:01:0A:01</span></div>'
 '<div class="row"><span class="k">频宽</span><span class="v">160 MHz</span></div></div></div>'
 '<div><div class="box"><div class="bt">本端 → 对端 信号</div><div class="bars">'
 ''.join('<i class="l %s"></i>'%c for c in ['g','g','g','o',''])+'</div>'
 '<div class="scale"><span>≤-90</span><span>-80</span><span>-69以上</span></div>'
 '<div class="row" style="margin-top:.3rem"><span class="k">RSSI</span><span class="v g">-24 dBm 优</span></div></div></div>'
 '</div></div>'
 '<div class="card"><h4>对端 <span class="tag">WDS 客</span></h4><div class="grid2">'
 '<div><div class="rows">'
 '<div class="row"><span class="k">型号</span><span class="v">RAX3000Q</span></div>'
 '<div class="row"><span class="k">MAC</span><span class="v mono">4A:15:60:01:0B:09</span></div>'
 '<div class="row"><span class="k">IP</span><span class="v mono g">172.10.10.243 ●</span></div>'
 '<div class="row"><span class="k">角色</span><span class="v">WDS 客 · 下联</span></div></div></div>'
 '<div><div class="box"><div class="bt">对端 → 本端 信号</div><div class="bars">'
 ''.join('<i class="l %s"></i>'%c for c in ['g','g','g','g',''])+'</div>'
 '<div class="scale"><span>≤-90</span><span>-80</span><span>-69以上</span></div>'
 '<div class="row" style="margin-top:.3rem"><span class="k">RSSI</span><span class="v g">-29 dBm 优</span></div></div></div>'
 '</div></div>'
 '<div class="card"><h4>链路 <span class="tag">iwinfo / nwrt-link</span></h4><div class="rows">'
 '<div class="row"><span class="k">速率</span><span class="v">2402 Mbps</span></div>'
 '<div class="row"><span class="k">实时</span><span class="v">↑2.4 ↓36.6 MB/s</span></div>'
 '<div class="row"><span class="k">频段</span><span class="v">5 GHz / 5745 MHz / ch149</span></div>'
 '<div class="row"><span class="k">距离</span><span class="v">约 320 m <span class="dim">（RSSI 估算）</span></span></div>'
 '<div class="row"><span class="k">时长</span><span class="v">2天4小时</span></div></div></div>'
 '<div class="card"><h4>链路几何与方位 <span class="tag">GPS / 自动</span></h4>'
 '<div class="hbox"><div class="rows" style="flex:1">'
 '<div class="row"><span class="k">方位角</span><span class="v">247.5° 西南</span></div>'
 '<div class="row"><span class="k">回程</span><span class="v">67.5° 东北</span></div>'
 '<div class="row"><span class="k">直线距离</span><span class="v">318 m</span></div>'
 '<div class="row"><span class="k">高差</span><span class="v o">+6.2 m 对端更高</span></div>'
 '<div class="row"><span class="k">菲涅尔</span><span class="v">中点 5.7 m</span></div></div>'
 '<div class="compass"><span class="n">N</span><span class="needle" style="transform:rotate(247.5deg)"></span></div></div></div>'
 + PORTS)
right = ('<div class="card" style="flex:1;min-height:0;display:flex;flex-direction:column">'
 '<h4>Ping 对端 <span class="tag">LuCI 诊断通道 · 最近 10 条</span></h4>'
 '<div class="pctl"><input class="in" value="172.10.10.242">'
 '<button class="btn" data-nw-ping="start">▶ 开始</button><button class="btn" data-nw-ping="stop">⏹ 停止</button>'
 '<button class="btn" data-nw-ping="clear">清空</button>'
 '<select class="in" style="width:5.2rem"><option>1s</option><option selected>2s</option><option>5s</option></select></div>'
 '<div class="ping4"><div class="pbox"><div class="t">状态</div><div class="m g" data-nw-pstate>● 通</div></div>'
 '<div class="pbox"><div class="t">平均</div><div class="m" data-nw-pavg>—</div></div>'
 '<div class="pbox"><div class="t">丢包</div><div class="m" data-nw-ploss>—</div></div>'
 '<div class="pbox"><div class="t">抖动</div><div class="m" data-nw-pjitter>—</div></div></div>'
 '<div class="scroll pinglog"><table class="tbl"><thead><tr><th>#</th><th>时间</th><th>目标</th><th>延迟</th></tr></thead>'
 '<tbody data-nw-pinglog></tbody></table></div>'
 '<div class="spark" data-nw-spark></div></div>')
wds_main = page('WDS','WDS 主模式', TOPL+top_right('WDS'),
    kpis(KPIS)+'<div class="cols"><div class="col">'+left+'</div><div class="col">'+right+'</div></div>')
wds_main = wds_main.replace('@@NAV@@', nav('wds',0,'WDS 网桥','6.18.64 · NSS 12.2-156 LOW'))

# ---------- WDS 客户端 ----------
left_c = left.replace('主模式','客户端').replace('WDS 客</span>','WDS 主</span>').replace('WDS 客 · 下联','WDS 主 · 上联')\
 .replace('nwrt-wds-5GHz','nwrt-wds-uplink').replace('247.5° 西南','67.5° 东北').replace('67.5° 东北','247.5° 西南',1)\
 .replace('+6.2 m 对端更高','-6.2 m 对端更低').replace('下联','上联')
wds_cli = page('WDS','WDS 客户端模式', TOPL.replace('172.10.10.242','172.10.10.243').replace('nwrt-wds-5GHz','nwrt-wds-uplink'),
    kpis([('角色','WDS 客','上联主 AP')]+KPIS[1:])+'<div class="cols"><div class="col">'+left_c+'</div><div class="col">'+right+'</div></div>')
wds_cli = wds_cli.replace('@@NAV@@', nav('wds',0,'WDS 客户端','6.18.64 · NSS 12.2-156 LOW'))

# ---------- AP ----------
Users=[('手机-张三','4C:1D:9A:11:22:31','2.4G','-52','300M','1.2h'),
 ('笔记本-李四','8A:2B:3C:44:55:66','5G','-48','1201M','3.1h'),
 ('电视客厅','00:11:32:AB:CD:01','5G','-61','866M','1天'),
 ('摄像头-前院','DC:4F:22:77:88:99','2.4G','-70','72M','2天'),
 ('iPad','3C:52:82:9D:10:2A','5G','-55','1201M','5.2h'),
 ('智能插座','B4:E6:2D:31:40:51','2.4G','-74','65M','3天'),
 ('NAS','00:0A:F7:12:33:44','5G','-44','2402M','7天'),
 ('打印机','AC:84:C6:55:66:77','2.4G','-68','144M','12天'),
 ('客人手机','F0:98:61:AB:12:34','2.4G','-66','144M','0.6h')]
rows=''.join('<tr><td class="mono">%s</td><td class="mono">%s</td><td>%s</td><td class="%s">%s dBm</td><td>%s</td><td>%s</td></tr>'
 % (u[0],u[1],u[2],'g' if int(u[3])>-65 else ('o' if int(u[3])>-75 else 'r'),u[3],u[4],u[5]) for u in Users)
ap_left=('<div class="card"><h4>本端 <span class="tag">AP 接入点</span></h4><div class="grid2">'
 '<div><div class="rows">'
 '<div class="row"><span class="k">SSID</span><span class="v mono">nwrt-ap-5GHz</span></div>'
 '<div class="row"><span class="k">型号 / IP</span><span class="v">RAX3000Q / 172.10.10.1</span></div>'
 '<div class="row"><span class="k">MAC</span><span class="v mono">4A:15:60:01:0A:01</span></div>'
 '<div class="row"><span class="k">频宽</span><span class="v">160 MHz</span></div></div></div>'
 '<div><div class="box"><div class="bt">2.4G / 5G 速率</div><div class="rows">'
 '<div class="row"><span class="k">2.4G</span><span class="v">574 Mbps · ch6</span></div>'
 '<div class="row"><span class="k">5G</span><span class="v">2402 Mbps · ch149</span></div>'
 '<div class="row"><span class="k">客户端</span><span class="v g">9 在线</span></div></div></div></div>'
 '</div></div>'
 '<div class="card"><h4>射频 <span class="tag">iwinfo</span></h4><div class="rows">'
 '<div class="row"><span class="k">2.4G</span><span class="v">2437 MHz / ch6 · 20 dBm</span></div>'
 '<div class="row"><span class="k">5G</span><span class="v">5745 MHz / ch149 · 24 dBm</span></div>'
 '<div class="row"><span class="k">模式</span><span class="v">IEEE 802.11ax / 11be</span></div>'
 '<div class="row"><span class="k">加密</span><span class="v">WPA2/WPA3-PSK</span></div></div></div>'+PORTS)
ap_right=('<div class="card" style="flex:1;min-height:0;display:flex;flex-direction:column">'
 '<h4>连接用户 <span class="tag">9 在线 · 可滚动</span></h4>'
 '<div class="scroll" style="max-height:20rem"><table class="tbl"><thead><tr>'
 '<th style="width:22%">设备名称</th><th style="width:24%">MAC 地址</th><th style="width:10%">频段</th>'
 '<th style="width:16%">信号</th><th style="width:14%">速率</th><th>在线</th></tr></thead><tbody>'+rows+'</tbody></table></div>'
 '<div class="more" data-nw-more>展开全部 12 条 ▾</div>'
 '<div class="rows hide" style="display:none"><div class="row"><span class="k">历史</span><span class="v dim">3 台离线（近 24h）</span></div></div>'
 '</div>')
ap=page('AP','AP 接入点',TOPL.replace('nwrt-wds-5GHz','nwrt-ap-5GHz').replace('172.10.10.242','172.10.10.1'),
    kpis([('运行状态','正常','AP 模式'),('在线终端','9','2.4G 4 / 5G 5'),('所在频段','5 GHz','信道 149'),
          ('发射功率','24 dBm','iwinfo 真值'),('2.4G 流量','↑0.8 ↓4.2 MB/s','ch6'),('5G 流量','↑2.4 ↓36.6 MB/s','ch149')])
    +'<div class="cols"><div class="col">'+ap_left+'</div><div class="col">'+ap_right+'</div></div>')
ap = ap.replace('@@NAV@@', nav('ap',0,'AP 接入点','6.18.64 · NSS 12.2-156 LOW'))

# ---------- 高级后台 ----------
adv_body=('<div class="sysgrid">'
 '<div class="card"><h4>系统</h4><div class="rows">'
 '<div class="row"><span class="k">主机</span><span class="v">RAX3000Q</span></div>'
 '<div class="row"><span class="k">机型</span><span class="v">NSS·QCN6102</span></div>'
 '<div class="row"><span class="k">固件</span><span class="v">nwrtOS 6.18.64</span></div>'
 '<div class="row"><span class="k">内核</span><span class="v">5.4.213</span></div>'
 '<div class="row"><span class="k">本地时间</span><span class="v mono" data-nw-clock>—</span></div></div></div>'
 '<div class="card"><h4>资源</h4><div class="rows">'
 '<div class="row"><span class="k">CPU</span><span class="v">4% · 负载 0.21</span></div>'
 '<div class="row"><span class="k">内存</span><span class="v">49% · 可用 412 MB</span></div>'
 '<div class="row"><span class="k">存储</span><span class="v">62% · /overlay</span></div>'
 '<div class="row"><span class="k">温度</span><span class="v">51 °C</span></div>'
 '<div class="row"><span class="k">运行</span><span class="v">3天7小时</span></div></div></div>'
 '<div class="card"><h4>网络</h4><div class="rows">'
 '<div class="row"><span class="k">WAN</span><span class="v">172.10.10.1 /24</span></div>'
 '<div class="row"><span class="k">LAN</span><span class="v">br-lan 桥接</span></div>'
 '<div class="row"><span class="k">无线</span><span class="v">2.4G + 5G</span></div>'
 '<div class="row"><span class="k">模式</span><span class="v o">AP 接入点（只读）</span></div>'
 '<div class="row"><span class="k">DNS</span><span class="v mono">172.10.10.1</span></div></div></div>'
 '</div>'
 '<div class="card"><h4>接口流量</h4><div class="rows">'
 '<div class="row"><span class="k">WAN</span><span class="v">↑12.4 ↓36.6 MB/s</span></div>'
 '<div class="row"><span class="k">5G</span><span class="v">↑2.4 ↓36.6 MB/s</span></div></div></div>')
adv_top=('<div class="kv"><span class="k">LuCI</span><span class="v strong">OpenWrt 高级后台</span></div>'
 '<div class="kv"><span class="k">主机</span><span class="v mono">RAX3000Q</span></div>'
 '<div class="kv"><span class="k">时间</span><span class="v mono" data-nw-clock>—</span></div>'+top_right('ADV'))
adv=page('ADV','OpenWrt 高级后台',adv_top, adv_body)
adv = adv.replace('@@NAV@@', nav('adv',2,'OpenWrt','LuCI · 高级后台'))

# ---------- 登录页：标准登录，无模式选择 ----------
login_css = CSS + '''
.login{display:flex;align-items:center;justify-content:center;min-height:calc(100vh - 52px);padding:20px}
.lbox{width:25rem;max-width:92vw;background:var(--nw-card);border:1px solid var(--nw-line);border-radius:14px;
 padding:1.6rem 1.5rem;box-shadow:0 10px 30px rgba(0,0,0,.25)}
.lbox .logo{width:3rem;height:3rem;border-radius:9px;margin:0 auto .7rem;background:linear-gradient(135deg,#3b82f6,#1d4ed8);
 display:flex;align-items:center;justify-content:center;font-size:1.5rem;color:#fff;font-weight:800}
.lbox h1{text-align:center;font-size:1.25rem;margin-bottom:.2rem}
.lbox .sub{text-align:center;font-size:.8rem;color:var(--nw-fg3);margin-bottom:1.1rem;font-family:ui-monospace,Menlo,monospace}
.fl{font-size:.82rem;color:var(--nw-fg2);font-weight:700;margin:.55rem 0 .25rem}
.in2{width:100%;background:var(--nw-card2);border:1px solid var(--nw-line);color:var(--nw-fg);border-radius:7px;
 padding:.5rem .6rem;font-size:1rem}
.in2:focus{outline:none;border-color:var(--nw-blue)}
.bigbtn{width:100%;margin-top:1rem;padding:.55rem;border:0;border-radius:7px;background:var(--nw-blue);color:#fff;
 font-size:1rem;font-weight:800;cursor:pointer}
.rowops{display:flex;justify-content:space-between;align-items:center;margin-top:.6rem;font-size:.8rem;color:var(--nw-fg3)}
.rowops label{display:flex;align-items:center;gap:.3rem;cursor:pointer}
.tip{text-align:center;font-size:.75rem;color:var(--nw-fg3);margin-top:1rem;line-height:1.6}
'''
login=('<html lang="zh-CN" data-nw-skin="dark" data-nw-mode="LOGIN"><head><meta charset="utf-8">'
 '<meta name="viewport" content="width=device-width,initial-scale=1"><title>登录 - nwrtOS</title><style>%s</style></head>'
 '<body><div class="wrap"><aside class="side" style="width:15rem;flex-basis:15rem">'
 '<div class="brand"><b>nwrtOS</b><span>RAX3000Q · NSS</span></div>'
 '<div style="flex:1"></div><div class="foot">nwrtOS · 默认界面</div></aside>'
 '<div class="main"><div class="top"><div class="kv"><span class="v strong">nwrtOS</span></div>'
 '<div class="kv"><span class="k">主机</span><span class="v mono">RAX3000Q</span></div>'
 '<div class="kv"><span class="k">时间</span><span class="v mono" data-nw-clock>—</span></div>'
 '<div class="sp"></div><div class="acts"><button class="btn" data-nw-skinbtn>☾</button></div></div>'
 '<div class="body"><div class="login"><div class="lbox">'
 '<div class="logo">N</div><h1>登录</h1><div class="sub">RAX3000Q · nwrtOS 6.18.64</div>'
 '<div class="fl">用户名</div><input class="in2 mono" value="root">'
 '<div class="fl">密码</div><input class="in2" type="password" placeholder="请输入密码">'
 '<button class="bigbtn" onclick="location.href=\'wds-main.html\'">登 录</button>'
 '<div class="rowops"><label><input type="checkbox" checked> 记住我</label><span>忘记密码？</span></div>'
 '<div class="tip">默认界面：AP / WDS<br>高级后台（LuCI）请在默认界面右上角进入</div>'
 '</div></div></div></div></div><script>%s</script></body></html>') % (login_css, JS)

for name,html in [('wds-main.html',wds_main),('wds-client.html',wds_cli),('ap.html',ap),
                  ('advanced.html',adv),('login.html',login)]:
    open(os.path.join(OUT,name),'w',encoding='utf-8').write(html)
    print('written',name,len(html))
