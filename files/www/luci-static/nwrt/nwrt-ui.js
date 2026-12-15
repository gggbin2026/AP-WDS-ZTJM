/* NWR T Theme R182 — 交互脚本
   无内核依赖，纯浏览器端；真机数据由 iwinfo / nwrt-link 填充到 data-* 节点 */
(function(){
'use strict';
var NS='nw-', KEY='nwrt-theme';

/* 1. 设备时间：顶栏每秒刷新 */
function tick(){
  var el=document.querySelector('.nw-clock'); if(!el) return;
  var d=new Date(), p=function(n){return n<10?'0'+n:''+n};
  el.textContent=d.getFullYear()+'-'+p(d.getMonth()+1)+'-'+p(d.getDate())+
    ' '+p(d.getHours())+':'+p(d.getMinutes())+':'+p(d.getSeconds());
}
setInterval(tick,1000); tick();

/* 2. 深浅切换：写入 localStorage，刷新不丢 */
function applyTheme(t){
  document.documentElement.setAttribute('data-nw-theme',t);
  var b=document.querySelector('.nw-theme-btn');
  if(b) b.textContent = t==='light'?'☾':'☀';
}
function toggleTheme(){
  var cur=document.documentElement.getAttribute('data-nw-theme')||'dark';
  var nxt=cur==='light'?'dark':'light';
  try{localStorage.setItem(KEY,nxt);}catch(e){}
  applyTheme(nxt);
}
document.addEventListener('click',function(e){
  var t=e.target.closest?e.target.closest('.nw-theme-btn'):null;
  if(t){e.preventDefault();toggleTheme();}
});
try{applyTheme(localStorage.getItem(KEY)||'dark');}catch(e){applyTheme('dark');}

/* 3. 模式标记：AP 页不出现 WDS 切换入口；WDS 主/客各 ping 对端 */
function setMode(m){document.documentElement.setAttribute('data-nw-mode',m);}
window.NWRTSetMode=setMode;

/* 4. Ping：默认 主→242 客→241；可手改 IP；可开始/停止 */
var PING={timer:null,running:false,target:'',mode:'wds-master'};
function pingDefault(mode){return mode==='wds-client'?'172.10.10.241':'172.10.10.242';}
function pingRow(t,ms){
  var tr=document.createElement('tr');
  var d=new Date(),p=function(n){return n<10?'0'+n:''+n};
  var cls = ms==null||ms<0 ? ' style="color:var(--nw-bad)"' : '';
  tr.innerHTML='<td>'+p(d.getHours())+':'+p(d.getMinutes())+':'+p(d.getSeconds())+'</td>'+
    '<td>'+t+'</td><td'+cls+'>'+(ms==null||ms<0?'超时':ms+' ms')+'</td>';
  return tr;
}
function pingStart(){
  var box=document.getElementById('nw-ping-body'); if(!box) return;
  var inp=document.getElementById('nw-ping-ip');
  var mode=document.documentElement.getAttribute('data-nw-mode')||'wds';
  var isClient=(document.documentElement.getAttribute('data-nw-role')||'master')==='client';
  PING.target=(inp&&inp.value.trim())||pingDefault(isClient?'wds-client':'wds-master');
  if(inp) inp.value=PING.target;
  PING.running=true; pingRenderState();
  /* 预览页：本地模拟；固件里由 /cgi-bin/luci/rpc/sys ping 替换 */
  if(window.NWRTPingImpl){PING.timer=window.NWRTPingImpl(PING.target,box);return;}
  PING.timer=setInterval(function(){
    if(box.children.length>60) box.removeChild(box.firstChild);
    box.appendChild(pingRow(PING.target,Math.round(1+Math.random()*3)));
    var sc=box.closest('.nw-scroll'); if(sc) sc.scrollTop=sc.scrollHeight;
  },1000);
}
function pingStop(){
  PING.running=false;
  if(PING.timer){clearInterval(PING.timer); if(PING.timer._stop) PING.timer._stop(); PING.timer=null;}
  pingRenderState();
}
function pingRenderState(){
  var s=document.getElementById('nw-ping-state');
  if(s){s.textContent=PING.running?'运行中':'已停止';
        s.className=PING.running?'run':'stop';}
  var b=document.getElementById('nw-ping-toggle');
  if(b) b.textContent=PING.running?'停止':'开始';
}
document.addEventListener('click',function(e){
  var el=e.target.closest?e.target.closest('[data-nw-ping]'):null; if(!el) return;
  e.preventDefault();
  var a=el.getAttribute('data-nw-ping');
  if(a==='start'){ if(PING.running) pingStop(); else pingStart(); }
  else if(a==='stop'){ pingStop(); }
  else if(a==='clear'){ pingStop(); var b=document.getElementById('nw-ping-body');
    if(b) b.innerHTML=''; }
});

/* 5. 信号强度分级：-50优 / -60良 / -70中 / -80弱 / 其余差 */
function sigLevel(dbm){
  if(dbm>=-50) return 5; if(dbm>=-60) return 4;
  if(dbm>=-70) return 3; if(dbm>=-80) return 2; return 1;
}
var LQTXT={5:'优秀',4:'良好',3:'一般',2:'较弱',1:'差'};
function renderSig(){
  document.querySelectorAll('[data-nw-sig]').forEach(function(el){
    var v=parseInt(el.getAttribute('data-nw-sig'),10); if(isNaN(v)) return;
    var lv=sigLevel(v);
    el.className='sig s'+lv;
    el.innerHTML='<i class="dot"></i><i class="bar"></i>'+v+' dBm · '+LQTXT[lv];
  });
}
/* 6. 网口速率着色：≥1000Mbps 绿，<1000 红 */
function renderPorts(){
  document.querySelectorAll('[data-nw-port-rate]').forEach(function(el){
    var v=parseFloat(el.getAttribute('data-nw-port-rate'));
    if(isNaN(v)) return;
    el.classList.add(v>=1000?'g1':'sub1');
    el.textContent = v>=1000 ? (v/1000).toFixed(1)+' Gbps 全双工'
                             : Math.round(v)+' Mbps '+
                               (el.getAttribute('data-nw-duplex')||'全双工');
  });
}
/* 7. WDS 主客切换：仅写标记，真机由 UCI 提交后重启网络 */
window.NWRTSetRole=function(r){
  document.documentElement.setAttribute('data-nw-role',r);
  var box=document.getElementById('nw-ping-body'); if(box) box.innerHTML='';
  var ip=document.getElementById('nw-ping-ip');
  if(ip && !PING.running) ip.value = r==='client'?'172.10.10.241':'172.10.10.242';
  var t=document.getElementById('nw-ping-title');
  if(t) t.textContent='Ping 对端 '+(r==='client'?'172.10.10.241':'172.10.10.242');
};

document.addEventListener('DOMContentLoaded',function(){renderSig();renderPorts();
  var ip=document.getElementById('nw-ping-ip');
  var r=document.documentElement.getAttribute('data-nw-role');
  if(ip && !ip.value) ip.value = r==='client'?'172.10.10.241':'172.10.10.242';
  pingRenderState();});
})();
