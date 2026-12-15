/* R175-UI-FULL 行为脚本  锚点：NW-R175-MODE-SWITCH / NW-R175-PING-RING / NW-R175-NAV-BIG */
(function(){
'use strict';
var ANCHOR='NW-R175';
function q(s,r){return (r||document).querySelector(s);}
function qa(s,r){return Array.prototype.slice.call((r||document).querySelectorAll(s));}
/* ---- 皮肤：深浅切换 ---- */
function skinGet(){return document.documentElement.getAttribute('data-nw-skin')||'light';}
function skinSet(m){document.documentElement.setAttribute('data-nw-skin',m);
  try{localStorage.setItem('nw-skin',m);}catch(e){}
  qa('.acts .icobtn').forEach(function(b){b.textContent=(m==='dark')?'☾':'☀';});}
function skinInit(){var m='light';try{m=localStorage.getItem('nw-skin')||'light';}catch(e){}
  if(document.documentElement.getAttribute('data-nw-mode')==='WDS'&&!localStorage.getItem('nw-skin'))m='dark';
  skinSet(m);}
/* ---- 锚点1：WDS 主客切换（仅 WDS 页；AP 页绝不挂） ---- */
var IP={M:'172.10.10.242',C:'172.10.10.243'};
function modeGet(){return document.documentElement.getAttribute('data-nw-role')||'M';}
function modeSet(r){
  document.documentElement.setAttribute('data-nw-role',r);
  var pill=q('#wdsRole');
  if(pill){pill.textContent=(r==='M')?'WDS 主':'WDS 客';
    pill.className='pill '+(r==='M'?'on-m':'on-s');}
  var b=q('#btnSwap'); if(b){b.textContent=(r==='M')?'⇄ 转为 WDS 客':'⇄ 转为 WDS 主';}
  var ip=q('[data-nw-ip]'); if(ip){ip.textContent=IP[r];}
  var peer=q('[data-nw-peer]'); if(peer){peer.textContent=(r==='M')?IP.C:IP.M;}
  var tg=q('[data-nw-ping-target]'); if(tg){tg.value=(r==='M')?IP.C:IP.M;}
  try{localStorage.setItem('nw-wds-role',r);}catch(e){}
  document.dispatchEvent(new CustomEvent('nw:wds-role',{detail:{role:r}}));
}
function modeInit(){var r='M';try{r=localStorage.getItem('nw-wds-role')||'M';}catch(e){} modeSet(r);}
/* ---- 锚点2：Ping 环形缓冲（只留 10 条） ---- */
var Ring=(function(){
var MAX=10,buf=[],rows=null,stat={ok:0,bad:0,sum:0,jit:[]};
function el(t,c){var d=document.createElement('div');if(c)d.className=c;d.textContent=t;return d;}
function render(){
  if(!rows)return; rows.innerHTML='';
  buf.forEach(function(r){
    var line=document.createElement('div');line.className='row';
    line.appendChild(el(r.t,'mono'));line.appendChild(el(r.ip,'mono'));
    line.appendChild(el('#'+r.seq));
    var cls=(r.ms==null)?'bad':(r.ms<50?'ok':(r.ms<=150?'wn':'bad'));
    var v=el(r.ms==null?'超时':r.ms+' ms','ms-'+cls);
    line.appendChild(v);line.appendChild(el(r.st||''));rows.appendChild(line);
  });
  var tot=stat.ok+stat.bad;
  set('.pstat .v[data-k="state"]',(stat.bad===0&&stat.ok>0)?'● 通':(stat.ok>0?'● 波动':'● 断'));
  set('.pstat .v[data-k="avg"]',stat.ok?Math.round(stat.sum/stat.ok)+' ms':'—');
  set('.pstat .v[data-k="loss"]',tot?Math.round(stat.bad/tot*100)+'%':'—');
  set('.pstat .v[data-k="jit"]',stat.jit.length>1?Math.round(stat.jit.reduce(function(a,b){return a+b;})/stat.jit.length)+' ms':'—');
}
function set(sel,v){var e=q(sel);if(e)e.textContent=v;}
return{push:function(r){
  buf.push(r);if(buf.length>MAX)buf.shift();
  if(r.ms==null){stat.bad++;}else{stat.ok++;stat.sum+=r.ms;
    if(stat.jit.length){stat.jit.push(Math.abs(r.ms-stat.jit[stat.jit.length-1]));}else{stat.jit.push(0);}
    if(stat.jit.length>MAX)stat.jit.shift();}
  render();},
 clear:function(){buf=[];stat={ok:0,bad:0,sum:0,jit:[]};render();},
 bind:function(node){rows=node;render();},get:function(){return buf;}};
})();
/* ---- 锚点3：导航大字号（防被旧样式覆盖） ---- */
function navBig(){
  var s=document.createElement('style');
  s.setAttribute('data-nw-anchor',ANCHOR+'-NAV-BIG');
  s.textContent='.nav,.main-nav{width:232px!important;flex:0 0 232px!important}'
   +'.nav a,.main-nav a{font-size:15.5px!important;line-height:1.65;padding:11px 18px!important}';
  document.head.appendChild(s);
}
/* ---- 连接用户表：超过 8 行折叠 ---- */
function usersFold(){
  qa('table.users').forEach(function(t){
    var trs=qa('tbody tr',t); if(trs.length<=8)return;
    trs.forEach(function(r,i){if(i>=8)r.style.display='none';});
    if(t.parentNode.querySelector('.nw-users-more'))return;
    var b=document.createElement('button');b.className='nw-users-more';
    b.textContent='展开全部 '+trs.length+' 条 ▾';
    b.onclick=function(){
      var hidden=qa('tbody tr',t).some(function(r){return r.style.display==='none';});
      qa('tbody tr',t).forEach(function(r){r.style.display='';});
      b.textContent=hidden?'收起 ▴':'展开全部 '+trs.length+' 条 ▾';
      if(!hidden)trs.forEach(function(r,i){if(i>=8)r.style.display='none';});
    };
    t.parentNode.insertBefore(b,t.nextSibling);
  });
}
/* ---- 时钟 ---- */
function clock(){
  var e=q('[data-nw-clock] .v,[data-nw-clock]');
  if(!e)return;
  function tick(){var d=new Date();var p=function(n){return n<10?'0'+n:n;};
    e.textContent=d.getFullYear()+'-'+p(d.getMonth()+1)+'-'+p(d.getDate())+' '+p(d.getHours())+':'+p(d.getMinutes())+':'+p(d.getSeconds());}
  tick();setInterval(tick,1000);
}
/* ---- 绑定 ---- */
function bind(){
  qa('[data-nw-skin-toggle]').forEach(function(b){
    b.classList.add('icobtn');b.onclick=function(){skinSet(skinGet()==='dark'?'light':'dark');};});
  var mode=document.documentElement.getAttribute('data-nw-mode');
  if(mode==='WDS'){
    var sw=q('#btnSwap'); if(sw)sw.onclick=function(){modeSet(modeGet()==='M'?'C':'M');};
    modeInit();
  }
  var pr=q('[data-nw-ping-rows]'); if(pr)Ring.bind(pr);
  var cl=q('[data-nw-ping-clear]'); if(cl)cl.onclick=function(){Ring.clear();};
  usersFold();clock();
}
skinInit();
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',bind);else bind();
window.NWR175={ring:Ring,modeSet:modeSet,skinSet:skinSet};
})();
