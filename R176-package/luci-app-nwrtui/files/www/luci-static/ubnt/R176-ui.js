/* ==========================================================
   R176-UI-FULL  默认界面（AP / WDS）行为脚本
   防删锚点: NW-R176-AUTOSIZE / NW-R176-PORTS / NW-R176-AP-CLEAN
   注: 本文件只做 DOM 整理与展示，不改系统配置；
       模式切换写 UCI 由既有 R172 逻辑负责，这里只做跳转兜底。
   ========================================================== */
(function () {
  'use strict';
  var D = document, R = D.documentElement;
  function qs(s, c) { return (c || D).querySelector(s); }
  function qa(s, c) { return Array.prototype.slice.call((c || D).querySelectorAll(s)); }
  function mode() { return R.getAttribute('data-nw-mode') || (D.body && D.body.getAttribute('data-nw-mode')) || ''; }
  function isAP() { return mode() === 'AP'; }
  function isWDS() { return mode() === 'WDS'; }
  function isLogin() { return mode() === 'LOGIN'; }

  /* ---------- 1. 自适应字号：主区宽度 -> 15~18px ---------- */
  function autosize() {
    var m = qs('.main') || qs('#main') || D.body;
    if (!m) return;
    var w = m.clientWidth || window.innerWidth, fs;
    if (w >= 1500) fs = 18; else if (w >= 1200) fs = 17;
    else if (w >= 1000) fs = 16.25; else if (w >= 820) fs = 15.75; else fs = 15;
    R.style.setProperty('--nw-fs', fs + 'px');
    R.style.setProperty('--nw-fs-top', (fs * 1.03).toFixed(3) + 'px');
    R.style.setProperty('--nw-fs-nav', (fs * 0.969).toFixed(3) + 'px');
    R.style.setProperty('--nw-fs-kpi', (fs * 1.094).toFixed(3) + 'px');
    R.style.setProperty('--nw-fs-row', (fs * 0.969).toFixed(3) + 'px');
    R.style.setProperty('--nw-side-w', (fs * 15).toFixed(1) + 'px');
  }
  autosize();
  window.addEventListener('resize', autosize);
  if (window.ResizeObserver) { try { new ResizeObserver(autosize).observe(qs('.main') || D.body); } catch (e) {} }
  /* NW-R176-AUTOSIZE */

  /* ---------- 2. 时钟 ---------- */
  function pad(n) { return n < 10 ? '0' + n : '' + n; }
  function clk() {
    var d = new Date(), t = d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) +
      ' ' + pad(d.getHours()) + ':' + pad(d.getMinutes()) + ':' + pad(d.getSeconds());
    qa('[data-nw-clock]').forEach(function (n) { n.textContent = t; });
  }
  clk(); setInterval(clk, 1000);

  /* ---------- 3. 深浅切换（AP / WDS / 高级后台 都要有） ---------- */
  function applySkin(s) {
    R.setAttribute('data-nw-skin', s);
    try { localStorage.setItem('nw-skin', s); } catch (e) {}
    qa('[data-nw-skinbtn]').forEach(function (b) { b.textContent = s === 'light' ? '☀' : '☾'; b.title = s === 'light' ? '切换深色' : '切换浅色'; });
  }
  try { var s0 = localStorage.getItem('nw-skin'); if (s0) applySkin(s0); } catch (e) {}
  if (!R.getAttribute('data-nw-skin')) applySkin('dark');

  /* ---------- 4. 有线网口面板：从 iwinfo/bridge 已渲染数据克隆兜底 ---------- */
  function ports() {
    if (qs('[data-nw-ports]')) return;
    var host = qs('.cols .col') || qs('.card') || qs('.main');
    if (!host || isLogin()) return;
    var box = D.createElement('div');
    box.className = 'card'; box.setAttribute('data-nw-ports', '1'); box.setAttribute('data-nw-r176', '1');
    box.innerHTML = '<h4>有线网口 <span class="tag">交换机 · VLAN 透传</span></h4>' +
      '<div class="nw-ports"><div class="port down"><div class="pn">—</div><div class="pl"><i style="width:0%"></i></div>' +
      '<div class="ps">等待 nwrt-link 填充</div></div></div>';
    host.appendChild(box);
  }
  ports();
  /* NW-R176-PORTS */

  /* ---------- 5. AP 页净化：不显示任何 WDS 内容 ---------- */
  function cleanAP() {
    if (!isAP()) return;
    qa('[data-nw-wds],[data-nw-pingpanel],[data-nw-geo],.nw-wds-only').forEach(function (n) { n.style.display = 'none'; });
    qa('.kpi').forEach(function (k) {
      var t = qs('.t', k);
      if (t && /WDS\s*状态/i.test(t.textContent)) { t.textContent = '运行状态'; k.classList.add('nw-kpi-wdsstatus'); }
    });
    qa('*').forEach(function () {});
    D.title = D.title.replace(/WDS\s*[\/|·]?\s*/ig, '').replace(/^\s*·\s*/, '') || 'AP 接入点';
  }
  cleanAP();
  /* NW-R176-AP-CLEAN */

  /* ---------- 6. 重复状态条只留顶栏一处 ---------- */
  function dedupe() {
    var bars = qa('[data-nw-modebar],[data-nw-statusbar],.nw-modebar');
    if (bars.length > 1) bars.slice(1).forEach(function (n) { n.setAttribute('data-nw-r174-dup', '1'); n.style.display = 'none'; });
  }
  dedupe();

  /* ---------- 7. 互通：默认界面 ⇄ 高级后台；AP ⇄ WDS 不互通 ---------- */
  var ADV = '/cgi-bin/luci/admin/status/overview';
  var BACK = { AP: '/ap.html', WDS: '/wds-main.html' };
  D.addEventListener('click', function (e) {
    var sk = e.target.closest('[data-nw-skinbtn]');
    if (sk) { applySkin(R.getAttribute('data-nw-skin') === 'light' ? 'dark' : 'light'); return; }
    var av = e.target.closest('[data-nw-adv]');
    if (av) { location.href = av.getAttribute('data-nw-adv-url') || ADV; return; }
    var bk = e.target.closest('[data-nw-back]');
    if (bk) { location.href = bk.getAttribute('data-nw-back-url') || BACK[mode()] || '/'; return; }
    /* AP 模式下点“转 WDS”一律拦截 */
    var sw = e.target.closest('[data-nw-modebtn]');
    if (sw && isAP()) { e.preventDefault(); e.stopPropagation(); return false; }
    var mr = e.target.closest('[data-nw-more]');
    if (mr) {
      var box = mr.parentNode;
      qa('.hide', box).forEach(function (n) { n.style.display = ''; });
      mr.style.display = 'none';
    }
  });

  /* ---------- 8. 登录页：移除模式选择块 ---------- */
  if (isLogin()) {
    qa('.nw-mode-entry,.nw-mode-card,[data-nw-modepick],[data-nw-wds]').forEach(function (n) { n.remove(); });
  }

  /* ---------- 9. 顶栏缺失字段兜底补全（含系统时间） ---------- */
  function topbar() {
    var t = qs('.nw-top,.top'); if (!t || isLogin()) return;
    if (!qs('[data-nw-clock]', t)) {
      var kv = D.createElement('div'); kv.className = 'kv';
      kv.innerHTML = '<span class="k">时间</span><span class="v mono" data-nw-clock>—</span>';
      var acts = qs('.acts', t); if (acts) t.insertBefore(kv, acts); else t.appendChild(kv);
    }
    var acts = qs('.acts', t);
    if (acts && !qs('[data-nw-skinbtn]', acts)) {
      var b = D.createElement('button'); b.className = 'btn'; b.setAttribute('data-nw-skinbtn', '');
      b.textContent = R.getAttribute('data-nw-skin') === 'light' ? '☀' : '☾';
      acts.insertBefore(b, acts.firstChild);
    }
    if (acts && !qs('[data-nw-adv]', acts) && !isLogin()) {
      var a = D.createElement('button'); a.className = 'btn'; a.setAttribute('data-nw-adv', ''); a.textContent = '⚙ 高级后台';
      acts.appendChild(a);
    }
    if (acts && isWDS() && !qs('[data-nw-modebtn]', acts)) {
      var m = D.createElement('button'); m.className = 'btn'; m.setAttribute('data-nw-modebtn', ''); m.textContent = '⇄ 转为 WDS 客';
      acts.insertBefore(m, qs('[data-nw-skinbtn]', acts) || acts.firstChild);
    }
    clk();
  }
  topbar();

  /* MutationObserver：LuCI 页面异步渲染后再扫一遍 */
  if (window.MutationObserver) {
    var mo = new MutationObserver(function () { dedupe(); if (isAP()) cleanAP(); });
    mo.observe(D.body || R, { childList: true, subtree: true });
    setTimeout(function () { mo.disconnect(); }, 15000);
  }
})();
