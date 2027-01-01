/* ============================================================
 *  ZTJM 主题 · 前端取数引擎   (R254 / R291 稳定性 / R293 低占用与拓扑)
 * ------------------------------------------------------------
 *  【铁律 · 改代码前先读】
 *   1) 本文件与所有 htm 页面 **禁止出现任何硬编码实测值**：
 *      机型 / IP / MAC / 速率 / dBm / 距离 / 坐标 / 温度 / 时长，
 *      一律以 data-k 占位，由后端取真机值填充。
 *   2) 取不到 → 显示 "--"。**严禁回退到示例值**。
 *      历史上就是因为"取不到就填默认值"，页面上才出现编造的
 *      1000Mbps / -58dBm，这是本仓最严重的事故，不要再犯。
 *   3) 无线卡只显示无线协商速率；网口卡只显示网口速率，不串。
 *   4) 距离只在两端坐标都存在时按 haversine 计算；
 *      缺一端即 "--"。禁止用 RSSI 估算距离。
 *
 *  数据来源：GET /www/cgi-bin/ztjm-data  (ztjm-rpcd 提供)
 *  无后端（本地预览）时：全部保持 "--"，不加载任何演示数据。
 *
 *  R291 稳定性口径（不许回退成 setInterval 轮询）：
 *   - 链式 setTimeout：上一次请求彻底完成后才排下一次，杜绝请求堆积；
 *   - 页面隐藏/卸载时停表，回来再续，后台标签不空转；
 *   - 表格按数据签名增量重建，数据不变不动 DOM；
 *   - 时钟只用一个 1s 定时器，基准由最近一次成功响应更新。
 *  R293 上游低占用口径：
 *   - 进度/信号条改 transform:scaleX（GPU 合成），不动 width/left 触发布局重排；
 *   - 链路拓扑复用同一次批量请求的 self/peer/wireless/network 段，
 *     浏览器侧 SVG 矢量绘制，零额外请求、零图片、零图表库；数据签名不变不重绘。
 *  R307 真实值口径：所有信号条/档位/彩条由同一 RSSI 标定线性映射；
 *  距离只在两端坐标（配置/GPS 真值）齐备时按 haversine 算，禁用 RSSI 反推。
 *  R306 上游低占用口径对齐：
 *   - 刷新间隔 uci 可调（3~60s，非法值忽略），随同一次批量响应下发，不改链式排程；
 *   - AP 页增加 uplink 上级路由拓扑，复用同一次批量响应，浏览器侧矢量绘制；
 *   - R323 系统状态改仿 UBNT 汽车仪表盘，指针/数字色/段高亮同源真值；
 *   - R324 取数端点双路径免疫 + LuCI 会话门禁（UI 跳转，不碰口令）。
 * ============================================================ */
(function () {
  'use strict';

  /* R324 取数端点双路径免疫（真机 5.4 实测数值全 '--' 的主题仓侧根治）：
   * uhttpd home=/www 时 CGI 的 HTTP 路径就是 /cgi-bin/ztjm-data；
   * 旧硬编码 /www/cgi-bin/ztjm-data 会落到 /www/www/... → 404。
   * 主路径失败则同一 pull 内换回退路径再试一次（旧固件仓 www/www 转发口径仍兼容），
   * 不再依赖固件仓 harden 脚本改源码，也不新增定时器/轮询周期。 */
  var API = '/cgi-bin/ztjm-data';
  var API_ALT = '/www/cgi-bin/ztjm-data';
  var NA = '--';
  var pollMs = 5000;        /* R306：默认 5s；由 system.poll_interval(3~60s) 覆盖，非法值忽略回默认 */
  var PING_MS = 1000;          /* R297：Ping 窗口每秒 1 个包，链式排程不堆积 */
  var PING_MAX = 120;          /* 结果表最多 120 行，超出滚动丢弃最旧 */
  var pingRunning = false, pingTimer = null, pingSeq = 0;
  var pingRtts = [], pingSent = 0, pingLost = 0;
  var timerClock = null, timerPoll = null, timerTick = null;
  var inflight = false, stopped = false;
  var bootEpoch = null;      /* 后端给出的设备开机时刻(epoch) */
  var clockBase = 0, clockT0 = 0, clockDev = false;
  var lastData = null;       /* 最近一次成功数据：本地走秒与连接时长都用它 */
  var currentModeLabel = NA;   /* R304：设备信息卡角色标签复用模式真值 */
  var sigCache = {};         /* 表格数据签名：不变就不重建 DOM */
  var domCache = null;       /* 静态节点集合，启动后只查一次 */
  var mapEls = null;         /* 拓扑节点集合，启动后只查一次 */
  var upEls = null;          /* R306 AP 上联拓扑节点集合，启动后只查一次 */

  /* ---------- 4a. R324 登录门禁 ----------
   * 静态 .htm 不经 LuCI sysauth，直接访问会"进后台不要密码"。
   * 这里只做 UI 层跳转：检测不到 LuCI 的 sysauth 会话 cookie 就跳到本仓登录页
   * （R364：登录页带 redir 回 ZTJM 系统后台，不再跳 LuCI 原生后台），
   * 口令校验仍由 LuCI 标准 sysauth 负责；主题仓不存口令、不写 hash、不做鉴权。
   * 登录页可通过 data-no-auth 关闭门禁（供固件仓自定义入口）。 */
  /* R373：6.18 ucode LuCI 是 sysauth_http + HttpOnly，document.cookie 读不到。
     取数 CGI 的 system.authed 由服务端判 HTTP_COOKIE，是权威会话真值；
     只有该字段缺失（旧包/半包）才回退本地 document.cookie 双名探测。 */
  function ztjmAuthed(d) {
    var S = (d && d.system) || {};
    if (S.authed === true) return true;
    if (S.authed === false) return false;
    try { return /(?:^|;\s*)sysauth(?:_http)?=/.test(document.cookie); }
    catch (e) { return false; }
  }
  function ztjmData() { return (typeof window !== 'undefined' && window.ZTJM_DATA) || null; }
  /* ---------- R379 · /cgi-bin/luci 路径纠偏 ----------
   * 6.18 ucode LuCI 登录成功后可能停在 /cgi-bin/luci，而该路径被 LuCI dispatcher
   * 渲染成 ztjm/ap 模板（截图 DevTools：luci 200 + cascade.css/ztjm.js + body
   * data-ztjm-scope="ap"），于是"点系统后台 → 登录 → 又回 AP 界面"。
   * 只在本页确实由 LuCI 入口 URL 渲染时纠一次偏，交回唯一判定入口 CGI；
   * 已纠过就停在本页，绝不形成新回环。零新增请求 / 定时器 / 常驻。 */
  function ztjmLuciPathGuard() {
    try {
      if (document.documentElement.hasAttribute('data-no-auth')) return;
      if (location.pathname !== '/cgi-bin/luci') return;
      var k = 'ztjm-luci-guard';
      if (sessionStorage.getItem(k) === '1') { sessionStorage.removeItem(k); return; }
      sessionStorage.setItem(k, '1');
      location.replace('/cgi-bin/ztjm-entry?admin=1');
    } catch (e) {}
  }
  /* R413 真修：登录门禁不再在 boot 时靠 document.cookie 猜登录态。
     6.18 ucode LuCI 的 sysauth_http 是 HttpOnly，document.cookie 恒空；
     而首拉 ztjm-data 尚未回来时 ztjmData() 为 null → 旧 requireLogin 必然把
     「已登录」误判成「未登录」并弹到登录页（真渲染实桩：authed=true 仍落 login.htm）。
     权威真值 system.authed 由取数 CGI 判 HTTP_COOKIE 后随首次响应下发，
     故门禁判定推迟到 fill(d) → authGate(d)，零新增请求 / 定时器 / 常驻。 */
  function authGate(d) {
    if (document.documentElement.hasAttribute('data-no-auth')) return;
    /* R384：输 IP 默认就是模式页，只读展示、免登录；仅系统后台页要 sysauth。 */
    try {
      var _scope = (document.body && document.body.getAttribute('data-ztjm-scope')) || '';
      if (_scope && _scope !== 'admin') return;
    } catch (e) {}
    var S = (d && d.system) || {}, authed;
    if (S.authed === true || S.authed === false) authed = S.authed;
    else authed = ztjmAuthed(null);   /* 旧包 CGI 无 authed 字段：回退本地 cookie 双名探测 */
    var k = 'ztjm-login-redirect';
    if (authed) { try { sessionStorage.removeItem(k); } catch (e) {} return; }
    /* R423：6.18 ucode LuCI 的 sysauth_http 是 path=/cgi-bin/luci/ + HttpOnly，
       取数 CGI /cgi-bin/ztjm-data 不在该 path 下 → HTTP_COOKIE 收不到 → authed=false。
       这不是"未登录"，是 cookie 作用域形态。login.htm 只在 LuCI 登录成功
       （302/opaqueredirect，已签发 sysauth_http）后写 ztjm-authed=1；据此放行，
       且不删标记（旧逻辑删 ztjm-login-redirect 后下一轮 pull 又弹登录页）。
       标记随标签页会话失效、进登录页与失败分支都清，不绕过 sysauth 校验。
       零新增请求 / 定时器 / 常驻，不动固件仓配置。 */
    try {
      if (sessionStorage.getItem('ztjm-authed') === '1') return;
    } catch (e) {}
    try {
      /* R363/R364：只跳一次，避免「登录页 → 入口 → 再跳」每轮重定向的刷新循环 */
      if (sessionStorage.getItem(k) === '1') { sessionStorage.removeItem(k); return; }
      sessionStorage.setItem(k, '1');
      location.replace('/luci-static/ztjm/login.htm');
    } catch (e) {}
  }
  function requireLogin() {
    ztjmLuciPathGuard();
    if (document.documentElement.hasAttribute('data-no-auth')) return;
    try {
      var d = ztjmData();
      if (d) authGate(d);   /* 本地预览 / 服务端注入：已有真值即刻判，不误弹 */
    } catch (e) {}
    /* 无注入真值时不做判定，等首次取数响应的 system.authed（见 authGate） */
  }

  /* ---------- 4a-2. R359 后台登录闸（AP/WDS 界面"能改能存"的前提） ----------
   * 用户口径：想在 AP 或 WDS 模式里修改，必须先登录过系统后台；保存不了时明确
   * 告诉用户需先正确登录系统后台。两道：① LuCI sysauth 会话 cookie（与 requireLogin 同口径）
   * ② 本次会话进过后台（sessionStorage 标记，后台页 boot 时写）。
   * 闸只管"写/存/切换"类动作；读类（13 段取数、cfgget、测速/Ping）一律不拦，
   * 零新增请求 / 定时器 / 常驻，提示只复用既有输出区。 */
  var GATE_MSG = '本界面任何修改保存，需先正确登录系统后台后才能修改和保存。';
  function adminAuthed() {
    try {
      if (document.documentElement.hasAttribute('data-no-auth')) return true;
      if (ztjmAuthed(ztjmData())) return true;
    } catch (e) {}
    return false;
  }
  function markAdmin() {
    try {
      if (document.body && document.body.getAttribute('data-ztjm-scope') === 'admin')
        sessionStorage.setItem('ztjm-admin-ok', '1');
    } catch (e) {}
  }
  function gateAllow() {
    try { return adminAuthed() && sessionStorage.getItem('ztjm-admin-ok') === '1'; }
    catch (e) { return adminAuthed(); }
  }
  function gateDeny(out) {
    if (out) { out.textContent = GATE_MSG; out.className = 'cfg-out is-err'; }
    var t = $('[data-tool-out]');
    if (t && t !== out) t.textContent = GATE_MSG;
    return false;
  }
  function gateReply(d, out) {
    if (d && d.need_admin_login) { gateDeny(out); return true; }
    return false;
  }

  /* ---------- 工具 ---------- */
  function $(s, r) { return (r || document).querySelector(s); }
  function $$(s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); }
  function nodes() {
    if (!domCache) domCache = {
      k: $$('[data-k]'), meter: $$('[data-meter]'), uptime: $$('[data-uptime]'),
      bar: $$('[data-bar]'), linkstate: $$('[data-linkstate]'),
      gauge: $$('[data-gauge]'),
      modeLabel: $$('[data-mode-label]'), modePill: $$('[data-mode-pill]'),
      pingIp: $('[data-ping-ip]'), pingStart: $('[data-ping-start]'),
      pingStop: $('[data-ping-stop]'), pingOut: $('[data-ping-out]'),
      pingStat: $('[data-ping-stat]')
    };
    return domCache;
  }
  /* 轻量签名：只序列化参与表格渲染的字段，不引第三方库 */
  function sigOf(o) {
    /* R307 修真隐患：旧版 catch 用 Math.random() 当签名，一旦 stringify 失败会
       每次返回不同值 → 表格每轮全量重建，既抖动又抬高占用。改确定性回退。 */
    try { return JSON.stringify(o === undefined ? null : o); } catch (e) { return 'unserializable'; }
  }

  /* 空值归一：undefined/null/''/'null'/'unknown'/NaN → NA */
  function v(x) {
    if (x === undefined || x === null) return NA;
    if (typeof x === 'string') {
      var t = x.trim().toLowerCase();
      if (t === '' || t === 'null' || t === 'none' || t === 'unknown' || t === 'n/a') return NA;
      return x;
    }
    if (typeof x === 'number' && !isFinite(x)) return NA;
    return x;
  }
  function txt(el, val) { if (el) el.textContent = v(val); }

  /* ---------- 1. 单一主心跳（R339 性能收敛） ----------
   * 旧版时钟 clockTick 与连接时长各占一个 1s setInterval（两个常驻定时器）；
   * 现合并为唯一 timerBeat：一次 1s 心跳同时刷新时钟与连接时长，
   * 常驻定时器减半、回调次数减半、隐藏页/pagehide 只需停一个表。
   * 链式 setTimeout 拉取（timerPoll）与 inflight 闸口径不变，绝不回退成轮询。
   */
  /* R393：用户点「同步浏览器时间」后，5s 轮询不得再用设备 epoch 覆盖显示。 */
var clockUserOverride = false;
function bindTimeSync() {
  var b = document.getElementById('btnSyncBrowserTime');
  if (!b) return;
  b.addEventListener('click', function () {
    var e = Math.floor(Date.now() / 1000);
    fetch('/cgi-bin/ztjm-role?timesync=1&epoch=' + e, { credentials: 'same-origin' })
      .then(function (r) { return r.json(); })
      .then(function (j) {
        if (!j || !j.ok) { b.textContent = '同步失败（需先登录系统后台）'; return; }
        clockUserOverride = true; clockDev = false; clockT0 = Date.now();
        var src = document.getElementById('timeSrc');
        if (src) { src.textContent = '浏览器时间（已写入设备）'; src.dataset.src = 'browser'; }
        b.textContent = '已同步浏览器时间';
      })
      .catch(function () { b.textContent = '同步失败（需先登录系统后台）'; });
  });
}
document.addEventListener('DOMContentLoaded', bindTimeSync);
/* R395 · 文件传输入口能力探测（两内核同款）
 * 固件仓各自选包，主题仓不硬编造插件页面：DOMContentLoaded 时按候选路径
 * 串行轻量探测一次（最多 4 个 GET，命中即停），命中才显示系统后台入口。
 * R411：改由首次取数 finish() 触发（不再 DOMContentLoaded 立即发），避免 LuCI CGI
 *   慢响应时探测与首屏 ztjm-data 抢 uhttpd 连接；单条超时 2500→1200ms。
 * R403 第 4 条：5.4 QSDK 官方 feed 无 luci-app-filetransfer，本仓固化快照
 *   .config.vs010 是 CONFIG_PACKAGE_luci-app-opkg=y，软件管理页自带上传软件包；
 *   放末尾 → 6.18 命中第 1 条即停零额外请求，5.4 前三条 404 后由第 4 条兜住。
 * 零轮询、零新增定时器、零常驻；探测失败保持隐藏，不报错不刷屏。 */
var ZTJM_FILETRANSFER_PATHS = [
  '/cgi-bin/luci/admin/system/filetransfer',
  '/cgi-bin/luci/admin/system/filetransfer/',
  '/cgi-bin/luci/admin/filetransfer',
  '/cgi-bin/luci/admin/system/package-manager'
];
function bindFileTransfer() {
  var b = document.getElementById('ztjmFileTransfer'), st = document.getElementById('ztjmAdvState');
  function state(msg, ok) {
    if (!st) return;
    st.textContent = msg;
    if (st.classList) st.classList.toggle('is-ok', !!ok);
  }
  if (!b) return;
  var i = 0;
  function probe() {
    if (i >= ZTJM_FILETRANSFER_PATHS.length) {
      state('设置能力未就绪：固件仓需提供 luci-app-opkg（软件包管理）或文件传输页，命中后本入口才可用；本页不写 uci、不改配置。', false);
      return;
    }
    var u = ZTJM_FILETRANSFER_PATHS[i++], x = new XMLHttpRequest();
    x.timeout = 1200;
    x.onreadystatechange = function () {
      if (x.readyState !== 4) return;
      if (x.status === 200) {
        b.href = u; b.style.display = '';
        state('设置能力已就绪：' + u + '（固件仓提供的 LuCI 标准组件，本页只做入口、不写 uci）', true);
        return;
      }
      probe();
    };
    x.onerror = x.ontimeout = function () { probe(); };
    try { x.open('GET', u, true); x.send(); } catch (e) { probe(); }
  }
  probe();
}
/* R411：能力探测让首屏 —— 不抢 DOMContentLoaded 上首次 ztjm-data 的连接。
   由 pull() 的 finish() 在首拉（成功/失败/超时/备用端点皆覆盖）后触发一次，
   幂等标记保证整页只跑一次；零定时器、零轮询、零常驻、零新增请求周期。 */
var fileTransferDone = false;
function fireFileTransfer() {
  if (fileTransferDone) return;
  fileTransferDone = true;
  safeStep('filetransfer', bindFileTransfer);
}

/* R395：boot 接线分段容错 —— 任一段因环境差异抛错，后续按钮接线照样挂上。
 * 此前 boot() 是裸串行，requireLogin/markAdmin/ensureClock 任一异常会让
 * wireTabsAndConfig() 等全部不执行，表现为「按钮很多但点不开 / 像卡死」。 */
function safeStep(name, fn) {
  try { fn(); } catch (e) {
    try { if (window.console && console.warn) console.warn('[ZTJM] step ' + name + ' skipped: ' + e); } catch (e2) {}
  }
}


function clockTick() {
    var elT = $('#devTime'), elU = $('#devUp');
    if (!elT) return;
    var now = clockDev ? clockBase + Math.floor((Date.now() - clockT0) / 1000)
                       : Math.floor(Date.now() / 1000);
    elT.textContent = fmtClock(now);
    if (elU && clockDev) elU.textContent = fmtDur(now - bootEpoch);
  }
  function uptimeTick() {   /* 连接时长本地走秒，随主心跳同频 */
    var d = lastData || {}, W = d.wireless || {}, P = d.peer || {};
    nodes().uptime.forEach(function (el) {
      var s = el.dataset.uptime;
      var ep = (s === 'link') ? W.link_since : (s === 'peer' ? P.link_since : bootEpoch);
      if (ep) el.textContent = fmtDur(Math.floor(Date.now() / 1000) - Number(ep));
    });
  }
  function mirrorClock() {   /* R410：后台第二时钟镜像并入唯一主心跳，不再另起 1s setInterval */
    var a = $('#devTime'), b = $('#devTime2'), sa = $('#timeSrc'), sb = $('#timeSrc2');
    if (a && b) b.textContent = a.textContent;
    if (sa && sb) sb.textContent = sa.textContent;
  }
  function beat() { clockTick(); uptimeTick(); mirrorClock(); }
  function ensureClock() {
    if (timerClock) return;
    beat();
    timerClock = setInterval(beat, 1000);   /* 全页唯一 1s 常驻表 */
  }
  function syncClock(d) {
    var src = $('#timeSrc');
    if (clockUserOverride) {
      if (src) { src.textContent = '浏览器时间（已写入设备）'; src.dataset.src = 'browser'; }
      clockDev = false;
      ensureClock();
      return true;
    }
    if (d && d.time && isFinite(d.time.epoch)) {
      bootEpoch = Number(d.time.epoch) - (Number(d.time.uptime_s) || 0);
      clockBase = Number(d.time.epoch);
      clockT0 = Date.now();
      clockDev = true;
      if (src) { src.textContent = '设备时间'; src.dataset.src = 'dev'; }
      ensureClock();
      return true;
    }
    clockDev = false;
    if (src) { src.textContent = '本地时间（未连设备）'; src.dataset.src = 'local'; }
    ensureClock();
    return false;
  }
  function fmtClock(ep) {
    var d = new Date(ep * 1000), p = function (n) { return n < 10 ? '0' + n : '' + n; };
    return d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate()) +
      ' ' + p(d.getHours()) + ':' + p(d.getMinutes()) + ':' + p(d.getSeconds());
  }
  function fmtDur(s) {
    s = Math.max(0, Math.floor(s || 0));
    var d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600),
      m = Math.floor(s % 3600 / 60), ss = s % 60;
    if (d > 0) return d + '天' + h + '时' + m + '分';
    if (h > 0) return h + '时' + m + '分';
    if (m > 0) return m + '分' + ss + '秒';
    return ss + '秒';
  }

  /* ---------- 2. 运行模式标识 ----------
   * 只认后端 wireless.mode；取值仅三种展示：
   *   ap            → "AP"
   *   wds-ap / wds-main / main / bridge-ap  → "WDS 主模式"
   *   wds-sta / wds-client / station / client → "WDS 客户端"
   * 后端没给就不猜，显示 "--"。
   */
  var MODE_MAP = [
    { re: /^(wds[-\s_]?(ap|main|master)|main|bridge[-\s_]?ap)$/i, label: 'WDS 主模式', short: 'WDS 主端' },
    { re: /^(wds[-\s_]?(sta|client|slave)|sta|station|client)$/i, label: 'WDS 客户端', short: 'WDS 客户端' },
    { re: /^(ap|master|access[-\s_]?point)$/i, label: 'AP', short: 'AP' }
  ];
  function applyMode(mode) {
    var hit = null, key = String(v(mode) === NA ? '' : mode).trim();
    for (var i = 0; i < MODE_MAP.length; i++) if (MODE_MAP[i].re.test(key)) { hit = MODE_MAP[i]; break; }
    var label = hit ? hit.label : NA;
    currentModeLabel = label;
    nodes().modeLabel.forEach(function (el) { el.textContent = label; });
    nodes().modePill.forEach(function (el) {
      var on = hit && el.dataset.modePill === hit.label;
      el.classList.toggle('is-on', !!on);
      el.setAttribute('aria-pressed', on ? 'true' : 'false');
    });
    /* R407：系统后台页（data-ztjm-scope=admin）保持「ZTJM · 系统后台」标题，
       不被模式胶囊改写成「ZTJM · AP / WDS 主模式」，避免登录回流被误认成又回模式页 */
    var _adm = document.body && document.body.getAttribute('data-ztjm-scope') === 'admin';
    if (hit && !_adm) document.title = document.title.split(' · ')[0] + ' · ' + hit.label;
    return label;
  }

  /* ---------- 3a. R307 信号标定（唯一真值来源） ----------
   * 三色分段边界、游标位置、遮罩、数值颜色、客户端信号彩条宽度、
   * 当前档位高亮，全部由**同一个真实 RSSI** 经同一线性映射得出。
   * RSSI_MIN/MAX 是信号条刻度（标定，-95~-35 dBm），
   * RSSI_BAD/GOOD 是档位阈值，二者共同决定三段的真实边界：
   *   红 bad : -95 ~ -75 dBm → 0    ~ 33.333%
   *   黄 warn: -75 ~ -65 dBm → 33.333 ~ 50%
   *   绿 good: -65 ~ -35 dBm → 50    ~ 100%
   * 这些是显示刻度与阈值，不是实测值；实测值只来自 station dump 的 signal。
   */
  var RSSI_MIN = -95, RSSI_MAX = -35, RSSI_BAD = -75, RSSI_GOOD = -65;
  function rssiPct(n) {
    return Math.max(0, Math.min(100, (n - RSSI_MIN) / (RSSI_MAX - RSSI_MIN) * 100));
  }
  function rssiTone(n) {
    return n >= RSSI_GOOD ? 'good' : (n >= RSSI_BAD ? 'warn' : 'bad');
  }

  /* ---------- 3. 信号条 ---------- */
  function paintMeter(box, rssi) {
    if (!box) return;
    var fill = $('.meter-fill', box), cur = $('.meter-cursor', box),
      num = $('.meter-val', box), track = $('.meter-track', box);
    var n = (rssi === undefined || rssi === null || rssi === '' || isNaN(rssi)) ? null : Number(rssi);
    if (num) num.textContent = n === null ? NA : (Math.round(n * 10) / 10 + ' dBm');
    if (!track) return;
    /* R307：段边界与游标同源，由同一标定算出，保证三色条不是"虚假长条" */
    if (track.style && track.style.setProperty) {
      track.style.setProperty('--seg-bad', rssiPct(RSSI_BAD).toFixed(3) + '%');
      track.style.setProperty('--seg-good', rssiPct(RSSI_GOOD).toFixed(3) + '%');
    }
    if (n === null) {
      track.classList.add('is-na');
      track.dataset.tone = 'na';
      box.dataset.tone = 'na';
      if (track.style && track.style.setProperty) track.style.setProperty('--pct', '50%');
      if (cur) cur.style.left = '';
      if (fill) fill.style.transform = 'scaleX(0)';
      return;
    }
    track.classList.remove('is-na');
    var pct = rssiPct(n), tone = rssiTone(n);
    /* R307 修真 bug：旧版只在 data-tone==='auto' 时算一次，之后永不更新，
       信号掉档后数值颜色与游标档位长期不符；现**每次采样都重算**。 */
    track.dataset.tone = tone;
    box.dataset.tone = tone;
    if (fill) fill.style.transform = 'scaleX(' + (pct / 100).toFixed(4) + ')';
    if (track.style && track.style.setProperty) track.style.setProperty('--pct', pct.toFixed(1) + '%');
    if (cur) cur.style.left = '';
  }

  /* ---------- 4. 距离：仅两端坐标齐备才算，禁用 RSSI 估算 ---------- */
  function haversineKm(a, b) {
    if (!a || !b) return null;
    var la1 = Number(a.lat), lo1 = Number(a.lon), la2 = Number(b.lat), lo2 = Number(b.lon);
    if ([la1, lo1, la2, lo2].some(function (x) { return !isFinite(x); })) return null;
    var R = 6371, dLa = (la2 - la1) * Math.PI / 180, dLo = (lo2 - lo1) * Math.PI / 180;
    var h = Math.sin(dLa / 2) * Math.sin(dLa / 2) +
      Math.cos(la1 * Math.PI / 180) * Math.cos(la2 * Math.PI / 180) *
      Math.sin(dLo / 2) * Math.sin(dLo / 2);
    return 2 * R * Math.asin(Math.sqrt(h));
  }

  /* R305：客户端显示行 = 无线站点(links) + 桥 FDB 判为有线的 DHCP 租约。
   * 有线行只带 mac/host/ip/link_type 真值，速率/信号/字节等无源字段留 null → 显示 --，不编造。 */
  function clientRows(d) {
    var L = (d && d.links) || [], LS = (d && d.leases) || [], out = [], i, r;
    for (i = 0; i < L.length; i++) {
      r = L[i]; out.push({ mac: r.mac, host: r.host, ip: r.ip, band: r.band,
        rate_mbps: r.rate_mbps, connected_s: r.connected_s,
        rx_bytes: r.rx_bytes, tx_bytes: r.tx_bytes, rssi: r.rssi,
        link_type: r.link_type || 'wireless' });
    }
    for (i = 0; i < LS.length; i++) {
      r = LS[i];
      if (r && r.link_type === 'wired') out.push({ mac: r.mac, host: r.host, ip: r.ip,
        band: null, rate_mbps: null, connected_s: null,
        rx_bytes: null, tx_bytes: null, rssi: null, link_type: 'wired' });
    }
    return out;
  }
  /* ---------- 5a. R323 仿 UBNT 汽车仪表盘 ----------
   * 统一「紧张度」口径：所有仪表弧段绿 0~60 / 黄 60~85 / 红 85~100（段边界由
   * GAUGE_GOOD / GAUGE_BAD 两个常量定义，与 SVG 路径 75.451,18.447 / 104.55,43.3 同源）。
   * 指针角度、大数字颜色、当前段亮边、副文全部由同一个真实百分比算出，
   * 不是装饰条；缺值 → null → --、指针隐藏、段不高亮，绝不编造。
   * CPU/内存/存储使用率直接取 system 段真值；剩余内存仪表大数字是
   * MemAvailable 真值(MB)，指针按「已用率 = 100 - 剩余/总量」真值换算
   * （与 mem_pct 同口径自洽），这样两表都符合"低绿 / 中黄 / 高红"；磁盘与剩余内存表已按同页去重删除。 */
  var GAUGE_GOOD = 60, GAUGE_BAD = 85;
  function gaugeTone(p) {
    if (p === null) return 'na';
    return p < GAUGE_GOOD ? 'good' : (p < GAUGE_BAD ? 'warn' : 'bad');
  }
  function gaugePct(v) {
    var n = Number(v);
    return (v === undefined || v === null || isNaN(n)) ? null : Math.max(0, Math.min(100, n));
  }
  function paintGauges(S) {
    S = S || {};
    var total = Number(S.mem_total_mb), avail = Number(S.mem_avail_mb);
    var haveMem = (S.mem_total_mb !== undefined && S.mem_total_mb !== null && !isNaN(total)
                   && total > 0 && S.mem_avail_mb !== undefined && S.mem_avail_mb !== null
                   && !isNaN(avail) && avail >= 0);
    $$('[data-gauge]').forEach(function (g) {
      var k = g.dataset.gauge, p = null, val = NA, sub = NA;
      if (k === 'cpu') { p = gaugePct(S.cpu_pct); if (p !== null) { val = Math.round(p) + '%'; sub = '相邻采样真增量'; } }
      else if (k === 'mem') { p = gaugePct(S.mem_pct); if (p !== null) { val = Math.round(p) + '%'; sub = haveMem ? ('已用 / 总量 ' + Math.round(total) + ' MB') : '已用 / 总量'; } }
      else if (k === 'disk') { p = gaugePct(S.disk_pct); if (p !== null) { val = Math.round(p) + '%'; sub = 'overlay 真值'; } }
      else if (k === 'avail' && haveMem) {
        /* 大数字显示剩余 MB 真值；指针按已用率（剩余反向）落点 */
        p = 100 - Math.min(100, avail / total * 100);
        val = String(Math.round(avail));
        sub = 'MB / ' + Math.round(total) + ' MB · 剩余 ' + Math.round(100 - p) + '%';
      }
      var tone = gaugeTone(p);
      g.dataset.tone = tone;
      g.dataset.cur = (tone === 'na') ? 'none' : tone;
      var nd = $('[data-gauge-needle]', g);
      if (nd) nd.setAttribute('transform', 'rotate(' + (p === null ? -90 : (-90 + p * 1.8)).toFixed(2) + ' 60 66)');
      txt($('[data-gauge-val]', g), val);
      txt($('[data-gauge-sub]', g), sub);
    });
  }

  /* ---------- 5. 填充 data-k 占位 ---------- */
  function fill(d) {
    d = d || {};
    var W = d.wireless || {}, S = d.system || {}, N = d.network || {},
      P = d.peer || {}, L = d.links || [], I = d.interfaces || [];
    var C = nodes();
    lastData = d;

    applyMode(W.mode);
    var ok = syncClock(d);

    C.k.forEach(function (el) {
      var k = el.dataset.k, val = null;
      var seg = k.split('.');
      if (seg[0] === 'wireless') val = W[seg[1]];
      else if (seg[0] === 'system') val = S[seg[1]];
      else if (seg[0] === 'network') val = N[seg[1]];
      else if (seg[0] === 'peer') val = P[seg[1]];
      else if (seg[0] === 'self') val = (d.self || {})[seg[1]];
      else if (seg[0] === 'w24') val = ((d && d.w24) || {})[seg[1]];
      if (val === undefined || val === null) return;   /* 保留 HTML 里的 -- */
      if (typeof val === 'object') { if (seg[2]) txt(el, val[seg[2]]); }
      else txt(el, val);
    });

    C.meter.forEach(function (box) {
      var src = box.dataset.meter;
      /* peer 卡显示的是本端 station dump 实测到的对端链路信号（真值），非猜测 */
      paintMeter(box, src.indexOf('peer') === 0 ? P.rssi : W.rssi);
    });

    var sc = (d.self || {}).coord, pc = P.coord;
    txt($('#selfCoord'), fmtCoord(sc));
    txt($('#peerCoord'), fmtCoord(pc));
    var km = (sc && pc) ? haversineKm(sc, pc) : null;
    txt($('#linkDist'), km === null ? NA : (km < 1 ? (Math.round(km * 1000) + ' m') : (km.toFixed(2) + ' km')));

    /* 连接时长：用后端给的 since(epoch) 或 uptime_s */
    C.uptime.forEach(function (el) {
      var s = el.dataset.uptime;
      var ep = (s === 'link') ? W.link_since : (s === 'peer' ? P.link_since : bootEpoch);
      if (!ep) { txt(el, W.link_uptime || NA); return; }
      el.textContent = fmtDur(Math.floor(Date.now() / 1000) - Number(ep));
    });

    /* 表格：数据签名相同则跳过重建，避免长时间运行 DOM 反复抖动 */
    var tinfo = sampleTraffic(d);
    paintTraffic(tinfo);
    fillHero(d);
    sampleClients(d);
    fillClients(clientRows(d));
    paintSparks();
    fillClientMeta(d);
    ztjmCache(d); fillPortCards(d);
    fillTable('#tblIfaces', I, ['name', 'proto', 'ip', 'mac', 'rx', 'tx']);
    fillTable('#tblRoutes', d.routes || [], ['dst', 'gw', 'dev', 'metric']);
    fillTable('#tblLeases', d.leases || [], ['mac', 'ip', 'host', 'expire']);
    fillLog(d.log || []);

    C.bar.forEach(function (el) {
      var k = el.dataset.bar, pct = null;
      if (k === 'cpu') pct = S.cpu_pct; else if (k === 'mem') pct = S.mem_pct; else if (k === 'load') pct = S.load_pct;
      else if (k === 'disk') pct = S.disk_pct; else if (k === 'temp') pct = S.temp_pct;
      else if (k === 'quality') pct = W.quality_pct; else if (k === 'capacity') pct = W.capacity_pct;
      pct = (pct === undefined || pct === null || isNaN(pct)) ? null : Math.max(0, Math.min(100, Number(pct)));
      el.style.transform = 'scaleX(' + ((pct === null ? 0 : pct) / 100).toFixed(4) + ')';
      var wrap = el.closest ? el.closest('.bar') : null;
      if (wrap) wrap.classList.toggle('is-na', pct === null);
      var lab = $('[data-barval="' + k + '"]');
      if (lab) lab.textContent = pct === null ? NA : (Math.round(pct) + '%');
    });

    paintGauges(S);   /* R323：同一响应内填仪表盘，不新增请求/定时器 */

    C.linkstate.forEach(function (el) {
      var on = W.associated;
      el.dataset.state = (on === true) ? 'up' : (on === false ? 'down' : 'na');
      txt($('[data-linkstate-txt]'), on === true ? '已连接' : (on === false ? '未连接' : NA));
    });

    document.body.dataset.haveData = ok ? '1' : '0';
    authGate(d);   /* R413：首拉权威会话真值判门禁，HttpOnly 已登录不再被误弹登录页 */
    paintMap(d);
    paintUplink(d);
    applyPoll(d);
    pwdApply(pwdFromSystem(S));   /* R357：随同一次批量响应刷新，未改就一直提示 */
  }
  /* ---------- 5b. 链路拓扑（R293） ----------
   * 只复用 fill(d) 已拿到的那一次批量响应；不发起任何新请求。
   * 静态 SVG 骨架在 HTML 里，这里只改文本与 is-up 类；签名相同直接跳过。
   */
  function paintMap(d) {
    var box = $('#ztjmMap'); if (!box) return;
    if (!mapEls) mapEls = {
      rate: $('#mapRate'), ssid: $('#mapSsid'), self: $('#mapSelf'),
      peer: $('#mapPeer'), ports: $('#mapPorts'), state: $('#mapState')
    };
    var W = (d && d.wireless) || {}, S = (d && d.self) || {},
        P = (d && d.peer) || {}, N = (d && d.network) || {},
        ports = N.ports || [];
    var key = sigOf([W.rate_mbps, W.ssid, W.associated,
                     S.hostname, S.ip, P.ip, P.mac, ports.length]);
    if (sigCache.map === key) return;
    sigCache.map = key;
    var rate = v(W.rate_mbps);
    txt(mapEls.rate, rate === NA ? NA : rate + ' Mbps');
    txt(mapEls.ssid, W.ssid);
    txt(mapEls.self, S.hostname || S.ip || null);
    txt(mapEls.peer, P.ip || P.mac || null);
    txt(mapEls.ports, ports.length ? ports.length + ' 口' : NA);
    var up = W.associated === true;
    box.classList.toggle('is-up', !!up);
    txt(mapEls.state, up ? '链路已连接' : (W.associated === false ? '链路未连接' : NA));
  }

  /* ---------- 5c. AP 上联拓扑（R306） ----------
   * 借鉴 UniWRT Portal / CleanX：AP 模式下把上级路由画成 uplink，并标出上联网口。
   * 复用 fill(d) 已拿到的同一次批量响应；静态 SVG 骨架在 HTML 里，
   * 浏览器侧只改文本与 is-up 类，零额外请求、零图片、零图表库；签名相同直接跳过。
   * 上联网口 / 网关 IP 由后端从默认路由取真值，取不到显示 --，不猜、不编造。
   */
  function paintUplink(d) {
    var box = $('#uplinkMap'); if (!box) return;
    if (!upEls) upEls = {
      dev: $('#upDev'), gw: $('#upGw'), self: $('#upSelf'),
      clients: $('#upClients'), state: $('#upState')
    };
    var N = (d && d.network) || {}, S = (d && d.self) || {},
        L = (d && d.links) || [], G = S.hostname || S.ip || null;
    var key = sigOf([N.uplink_dev, N.uplink_ip, G, L.length]);
    if (sigCache.uplink === key) return;
    sigCache.uplink = key;
    txt(upEls.dev, N.uplink_dev);
    txt(upEls.gw, N.uplink_ip);
    txt(upEls.self, G);
    txt(upEls.clients, L.length ? L.length + ' 台' : NA);
    var up = !!(N.uplink_dev && v(N.uplink_dev) !== NA);
    box.classList.toggle('is-up', up);
    txt(upEls.state, up ? '上联已连接' : NA);
  }

  function fmtCoord(c) {
    if (!c) return NA;
    var la = Number(c.lat), lo = Number(c.lon);
    if (!isFinite(la) || !isFinite(lo)) return NA;
    var s = la.toFixed(6) + ', ' + lo.toFixed(6);
    return (c.alt !== undefined && c.alt !== null && isFinite(Number(c.alt))) ? s + ' · ' + Math.round(c.alt) + ' m' : s;
  }
  /* ---------- 5a. 连接用户（R297：站名/MAC/频率/速率/时长/退出） ----------
   * 数据全部来自 station dump + DHCP 租约反查；缺失显示 --，绝不编造。
   * 退出按钮用 tbody 上的一次事件委托，不逐行绑定、不重建监听。 */
  function fmtDur(s) {
    s = Math.floor(Number(s));
    if (!isFinite(s) || s < 0) return NA;
    var d = Math.floor(s / 86400), h = Math.floor((s % 86400) / 3600),
        m = Math.floor((s % 3600) / 60), q = s % 60;
    return d ? (d + '天' + h + '时') : (h ? (h + '时' + m + '分') : (m ? (m + '分' + q + '秒') : q + '秒'));
  }
  /* R298：累计字节 → 人类可读；空值一律 --，不估算 */
  function fmtBytes(n) {
    if (n === null || n === undefined || n === '' || isNaN(Number(n))) return NA;
    var v = Number(n), u = ['B', 'KB', 'MB', 'GB', 'TB'], i = 0;
    while (v >= 1024 && i < u.length - 1) { v /= 1024; i++; }
    return (i === 0 ? v : (v < 10 ? v.toFixed(2) : (v < 100 ? v.toFixed(1) : Math.round(v)))) + ' ' + u[i];
  }
  /* R298：频段按颜色区分（5G / 2.4G / 6G），CSS 用 data-band 着色 */
  function bandKey(b) {
    if (b === '5 GHz') return '5g';
    if (b === '2.4 GHz') return '2g';
    if (b === '6 GHz') return '6g';
    return '';
  }
  /* ---------- R303：统一组件的真实值逻辑 ----------
   * 实时上传/下载速率：复用每 5s 同一次批量响应里 traffic 段的网口累计字节，
   * 用相邻两次的字节增量与时间差换算真实 Mbps（下载=rx_bytes、上传=tx_bytes，
   * 与 WAN 视角一致）。折线只画真实采样点；不足 2 点不画线、零速率平线，
   * 零额外请求、不编造历史。三页共用这一套组件与逻辑。 */
  var TRAFFIC_POINTS = 30;
  var trafficPrev = null, trafficDl = [], trafficUl = [];
  function fmtRate(x) {
    if (x === null || x === undefined || isNaN(x)) return NA;
    var n = Number(x);
    return n < 0.1 ? n.toFixed(2) : (n < 100 ? n.toFixed(1) : Math.round(n));
  }
  function sampleTraffic(d) {
    var T = (d && d.traffic) || {}, now = Date.now();
    var rx = (T.rx_bytes === null || T.rx_bytes === undefined || isNaN(Number(T.rx_bytes))) ? null : Number(T.rx_bytes);
    var tx = (T.tx_bytes === null || T.tx_bytes === undefined || isNaN(Number(T.tx_bytes))) ? null : Number(T.tx_bytes);
    var dl = null, ul = null;
    if (trafficPrev && now > trafficPrev.t && rx !== null && tx !== null &&
        trafficPrev.rx !== null && trafficPrev.tx !== null) {
      var sec = (now - trafficPrev.t) / 1000;
      dl = Math.max(0, (rx - trafficPrev.rx) * 8 / (sec * 1000000));
      ul = Math.max(0, (tx - trafficPrev.tx) * 8 / (sec * 1000000));
      trafficDl.push(dl); trafficUl.push(ul);
      if (trafficDl.length > TRAFFIC_POINTS) { trafficDl.shift(); trafficUl.shift(); }
    }
    trafficPrev = { t: now, rx: rx, tx: tx };
    return { dl: dl, ul: ul, ifname: T._if };
  }
  function flowPoints(arr, max) {
    if (!arr || arr.length < 2 || !(max > 0)) return '';
    var out = [], i, x, y;
    for (i = 0; i < arr.length; i++) {
      x = (i / (arr.length - 1) * 720).toFixed(1);
      y = (152 - arr[i] / max * 140).toFixed(1);
      out.push(x + ',' + y);
    }
    return out.join(' ');
  }
  function paintTraffic(info) {
    var dl = info.dl, ul = info.ul, i;
    $$('[data-traffic]').forEach(function (el) {
      var x = el.dataset.traffic === 'dl' ? dl : ul;
      el.textContent = x === null ? NA : fmtRate(x);
    });
    var max = 0, lines = $$('[data-flow-line]');
    for (i = 0; i < trafficDl.length; i++) {
      if (trafficDl[i] > max) max = trafficDl[i];
      if (trafficUl[i] > max) max = trafficUl[i];
    }
    lines.forEach(function (el) {
      var arr = el.getAttribute('data-flow-line') === 'dl' ? trafficDl : trafficUl;
      var pts = (max > 0) ? flowPoints(arr, max)
        : (arr.length >= 2 ? '0,' + 152 + ' 720,' + 152 : '');
      if (el.setAttribute) el.setAttribute('points', pts);
    });
    txt($('[data-flow-axis]'), info.ifname ? (info.ifname + ' · ' + trafficDl.length + ' 点') : NA);
  }
  /* R304 参考图「方位 62° ENE」：由双方坐标真值算大圆初始方位，不编造 */
  function bearingText(a, b) {
    if (!a || !b) return NA;
    var la = Number(a.lat) * Math.PI / 180, lb = Number(b.lat) * Math.PI / 180,
        dl = (Number(b.lon) - Number(a.lon)) * Math.PI / 180;
    if (!isFinite(la) || !isFinite(lb) || !isFinite(dl)) return NA;
    var y = Math.sin(dl) * Math.cos(lb),
        x = Math.cos(la) * Math.sin(lb) - Math.sin(la) * Math.cos(lb) * Math.cos(dl),
        deg = (Math.atan2(y, x) * 180 / Math.PI + 360) % 360;
    var dirs = ['N','NNE','NE','ENE','E','ESE','SE','SSE','S','SSW','SW','WSW','W','WNW','NW','NNW'];
    return '方位 ' + Math.round(deg) + '° ' + dirs[Math.round(deg / 22.5) % 16];
  }
  /* R304 统一状态条 + 参考布局设备信息占位：全部读同一次响应真值，取不到 -- */
  function fillHero(d) {
    var W = ((d && d.wireless) || {}), S = ((d && d.self) || {}), P = ((d && d.peer) || {}),
        L = (d && d.links) || [], sc = S.coord, pc = P.coord;
    /* 顶部四宫格 / 设备信息大标题的补充真值 */
    $$('[data-dev-online]').forEach(function (el) { txt(el, clientRows(d).length); });
    $$('[data-dev-self-ip]').forEach(function (el) { txt(el, S.ip); });
    $$('[data-dev-peer-ip]').forEach(function (el) { txt(el, P.ip); });
    $$('[data-dev-dist]').forEach(function (el) {
      var km = (sc && pc) ? haversineKm(sc, pc) : null;
      txt(el, km === null ? NA : (km < 1 ? (Math.round(km * 1000) + ' m') : (km.toFixed(2) + ' km')));
    });
    $$('[data-dev-bear]').forEach(function (el) { txt(el, bearingText(sc, pc)); });
    /* WDS 设备信息双卡（参考图布局） */
    $$('[data-dev-card-host]').forEach(function (el) { txt(el, S.hostname); });
    $$('[data-dev-card-model]').forEach(function (el) { txt(el, S.model); });
    $$('[data-dev-card-ip]').forEach(function (el) { txt(el, S.ip); });
    $$('[data-dev-card-mac]').forEach(function (el) { txt(el, S.mac); });
    $$('[data-dev-coord]').forEach(function (el) { txt(el, fmtCoord(sc)); });
    $$('[data-dev-peer-coord]').forEach(function (el) { txt(el, fmtCoord(pc)); });
    $$('[data-dev-role]').forEach(function (el) { txt(el, currentModeLabel); });
    $$('[data-dev-peer]').forEach(function (el) {
      txt(el, W.associated === true ? '已连接' : (W.associated === false ? '未连接' : NA));
    });
    /* 顶栏状态胶囊按真实关联状态 */
    $$('[data-dev-cap]').forEach(function (el) {
      var up = W.associated === true;
      el.textContent = (document.body.dataset.page === 'wds')
        ? (up ? 'WDS 就绪' : 'WDS 未连接')
        : (up ? 'AP 在线' : 'AP 离线');
      el.classList.toggle('is-neutral', !up);
    });
    /* WDS 桥接状态格：频段/信道/频宽/发射/噪声/SNR 全真值，菲涅尔余限无源恒 -- */
    function lk(sel, val) { $$(sel).forEach(function (el) { txt(el, val); }); }
    var band = (isFinite(W.freq_mhz) && Number(W.freq_mhz) > 0)
      ? (Number(W.freq_mhz) < 3000 ? '2.4GHz' : (Number(W.freq_mhz) < 6000 ? '5GHz' : '6GHz')) : NA;
    $$('[data-lk-state]').forEach(function (el) {
      txt(el, W.associated === true ? '已连接' : (W.associated === false ? '未连接' : NA));
      el.classList.toggle('is-up', W.associated === true);
    });
    lk('[data-lk-band]', (band === NA || v(W.channel) === NA) ? NA : band + ' · ch' + W.channel);
    lk('[data-lk-ht]', (W.ht_mhz === null || W.ht_mhz === undefined) ? NA : W.ht_mhz + ' MHz');
    lk('[data-lk-tx]', (W.txpower === null || W.txpower === undefined) ? NA : W.txpower + ' dBm');
    lk('[data-lk-noise]', (W.noise === null || W.noise === undefined) ? NA : W.noise + ' dBm');
    lk('[data-lk-snr]', (W.snr_db === null || W.snr_db === undefined) ? NA : W.snr_db + ' dB');
  }
  /* R304/R372/R373 网口卡片：按后端桥成员真值行数渲染（无硬上限）；真实 <1G 标红、取不到速率显示 --、已连接恒绿、不显示 MAC */
    /* R373：批量响应挂一份到 window 供会话门禁读（同一份对象，零新增请求） */
  function ztjmCache(d) { try { window.ZTJM_DATA = d || null; } catch (e) {} }
  /* R416 · 有线网口两态图标（参考经典 RJ45 网口座线描造型）
     内联 SVG 常量、零外部图片/零新增文件/零新增请求/零定时器；
     up = 水晶头已插进网口 + 网线引出（绿），down = 空网口座（灰），未知 = 空座（灰）。
     只按 ztjm-data 的 network.ports[].operstate 真值选形态，绝不编造连接状态。 */
  var PORT_SOCKET = '<rect x="6" y="8" width="36" height="26" rx="3" fill="none" stroke="currentColor" stroke-width="1.8"/>' +
    '<path d="M11.5 12v6 M15.1 12v6 M18.7 12v6 M22.3 12v6 M25.9 12v6 M29.5 12v6 M33.1 12v6 M36.7 12v6" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"/>' +
    '<path d="M6 25h9v3h4v3h10v-3h4v-3h9" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round"/>';
  var PORT_PLUG = '<rect x="15" y="31" width="18" height="14" rx="2" fill="none" stroke="currentColor" stroke-width="1.8"/>' +
    '<path d="M19 31v-2l2-2h6l2 2v2" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round"/>' +
    '<path d="M19 38h10" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/>' +
    '<path d="M24 45v10" stroke="currentColor" stroke-width="3.4" stroke-linecap="round"/>';
  function portIconSvg(st) {
    return '<svg class="port-svg" viewBox="0 0 48 56" aria-hidden="true" focusable="false">' +
      PORT_SOCKET + (st === 'up' ? PORT_PLUG : '') + '</svg>';
  }
function fillPortCards(d) {
    var box = $('#portGrid'); if (!box) return;
    var rows = (((d && d.network) || {}).ports) || [];
    var sig = sigOf(rows);
    if (sigCache['#portGrid'] === sig) return;
    sigCache['#portGrid'] = sig;
    box.textContent = '';
    if (!rows.length) {
      var e = document.createElement('div'); e.className = 'port-empty'; e.textContent = NA;
      box.appendChild(e); return;
    }
    rows.forEach(function (r) {
      var c = document.createElement('div'), el, i, vals,
          sp = (r.speed_mbps === null || r.speed_mbps === undefined || isNaN(Number(r.speed_mbps)) || Number(r.speed_mbps) <= 0) ? null : Number(r.speed_mbps);
      c.className = 'port-card';
      /* R416：图标在文字之前，形态只取 operstate 真值；固定 SVG 常量不含取数内容 */
      var ic = document.createElement('div'); ic.className = 'port-icon';
      var st = r.operstate === 'up' ? 'up' : (r.operstate === 'down' ? 'down' : '');
      if (st) ic.setAttribute('data-state', st);
      ic.innerHTML = portIconSvg(st);
      c.appendChild(ic);
      vals = [['port-name', v(r.name)],
              ['port-speed', sp === null ? NA : ((sp >= 1000 ? (sp / 1000).toFixed(1) + 'G' : sp + 'M') + ' 全双工')],
              ['port-state', r.operstate === 'up' ? '已连接' : (r.operstate === 'down' ? '未连接' : NA)]];
      for (i = 0; i < vals.length; i++) {
        el = document.createElement('div'); el.className = vals[i][0];
        el.textContent = vals[i][1];
        if (i === 1 && sp !== null && sp < 1000) el.setAttribute('data-low', '1');
        if (i === 2 && r.operstate === 'up') el.setAttribute('data-state', 'up');
        if (i === 2 && r.operstate === 'down') el.setAttribute('data-state', 'down');
        c.appendChild(el);
      }
      box.appendChild(c);
    });
  }
  /* R303 主题切换：沿用 head 的 localStorage 契约，只切 data-theme，不重建 DOM */
  function wireTheme() {
    var btn = $('[data-theme-toggle]'), d = document.documentElement;
    if (!btn || !d || !d.getAttribute) return;
    function sync() {
      var t = d.getAttribute('data-theme') === 'light' ? 'light' : 'dark';
      btn.textContent = t === 'light' ? '☀' : '☾';
      /* R398：地址栏配色跟随深浅色（静态 meta 已给深色初值，切换时只改属性、零重绘） */
      var m = document.querySelector ? document.querySelector('meta[name="theme-color"]') : null;
      if (m && m.setAttribute) m.setAttribute('content', t === 'light' ? '#f4f6f8' : '#20242b');
    }
    sync();
    btn.addEventListener('click', function () {
      var t = d.getAttribute('data-theme') === 'light' ? 'dark' : 'light';
      d.setAttribute('data-theme', t);
      try { localStorage.setItem('ztjm-theme', t); } catch (e) {}
      sync();
    });
  }

  /* ---------- R302：客户端卡借鉴 MaoFan 布局并丰富（字段不减反增） ----------
   * 迷你波形只画真实采样：复用每 5s 同一次批量响应里的 rx/tx 累计字节，
   * 用相邻两次的字节增量与时间差换算成真实 Mbps（下载=AP 发出 tx_bytes，
   * 上传=AP 收到 rx_bytes），零额外请求、不编造历史；不足 2 个采样点不画线。
   * 在线/离线按 station dump 与 DHCP 租约真值比对，租约读不到就不报离线数。 */
  var CLIENT_SAMPLES = 12;
  var clientSamples = {};
  function sampleClients(d) {
    var L = (d && d.links) || [], now = Date.now(), seen = {};
    L.forEach(function (r) {
      var mac = String(r.mac || '').toLowerCase(); if (!mac) return;
      seen[mac] = 1;
      var c = clientSamples[mac] || (clientSamples[mac] = { t: 0, rx: null, tx: null, dl: [], ul: [] });
      var rx = (r.rx_bytes === null || r.rx_bytes === undefined || isNaN(Number(r.rx_bytes))) ? null : Number(r.rx_bytes);
      var tx = (r.tx_bytes === null || r.tx_bytes === undefined || isNaN(Number(r.tx_bytes))) ? null : Number(r.tx_bytes);
      if (c.t && now > c.t && rx !== null && tx !== null && c.rx !== null && c.tx !== null) {
        var sec = (now - c.t) / 1000;
        var ul = Math.max(0, (rx - c.rx) * 8 / (sec * 1000000));
        var dl = Math.max(0, (tx - c.tx) * 8 / (sec * 1000000));
        c.ul.push(ul); c.dl.push(dl);
        if (c.ul.length > CLIENT_SAMPLES) { c.ul.shift(); c.dl.shift(); }
      }
      c.t = now; c.rx = rx; c.tx = tx;
    });
    Object.keys(clientSamples).forEach(function (k) { if (!seen[k]) delete clientSamples[k]; });
  }
  function sparkPts(arr) {
    if (!arr || arr.length < 2) return '';
    var max = 0, i;
    for (i = 0; i < arr.length; i++) if (arr[i] > max) max = arr[i];
    if (max <= 0) return '0,16 48,16'; /* 真实零速率：平线，不画假波峰 */
    var out = [];
    for (i = 0; i < arr.length; i++) {
      out.push((i / (arr.length - 1) * 48).toFixed(1) + ',' + (18 - arr[i] / max * 15).toFixed(1));
    }
    return out.join(' ');
  }
  function makeSpark(dir, mac) {
    var svg, pl, NS = 'http://www.w3.org/2000/svg';
    try {
      if (document.createElementNS) {
        svg = document.createElementNS(NS, 'svg'); pl = document.createElementNS(NS, 'polyline');
      } else { svg = document.createElement('svg'); pl = document.createElement('polyline'); }
      svg.setAttribute('class', 'cl-spark'); svg.setAttribute('data-dir', dir);
      svg.setAttribute('data-spark', mac + '|' + dir); svg.setAttribute('viewBox', '0 0 48 20');
      pl.setAttribute('points', ''); svg.appendChild(pl);
    } catch (e) { return null; }
    return svg;
  }
  /* 波形单独更新，不重建表格：sig 相同跳过重建时趋势仍能随真实采样前进 */
  function paintSparks() {
    var els = document.querySelectorAll ? document.querySelectorAll('[data-spark]') : [];
    for (var i = 0; i < els.length; i++) {
      var key = String(els[i].getAttribute ? els[i].getAttribute('data-spark') : '');
      var q = key.split('|'), c = clientSamples[q[0]];
      var pl = els[i].querySelector ? els[i].querySelector('polyline') : null;
      if (pl && pl.setAttribute) pl.setAttribute('points', c ? sparkPts(q[1] === 'dl' ? c.dl : c.ul) : '');
    }
  }
  function fillClientMeta(d) {
    var L = (d && d.links) || [], R = clientRows(d), LS = (d && d.leases) || [], on = {}, off = 0, wired = 0, i, m;
    for (i = 0; i < L.length; i++) { m = String(L[i].mac || '').toLowerCase(); if (m) on[m] = 1; }
    for (i = 0; i < LS.length; i++) {
      m = String(LS[i].mac || '').toLowerCase();
      /* R305：FDB 判为有线或 station dump 已关联的租约都在线，只有 offline 真值算离线 */
      if (m && !on[m] && LS[i].link_type !== 'wired' && LS[i].link_type !== 'wireless') off++;
    }
    txt($('[data-cl-on]'), R.length);
    txt($('[data-cl-off]'), LS.length ? off : NA); /* 无租约真值不编造离线数 */
    txt($('[data-cl-total]'), R.length);
    /* R304 底部统计：共 N 条 · 2.4G x 台 · 5G y 台 · 6G z 台（按 links 真值） */
    var b2 = 0, b5 = 0, b6 = 0;
    for (i = 0; i < L.length; i++) {
      var b = String((L[i] && L[i].band) || '');
      if (b.indexOf('2.4') === 0) b2++; else if (b.indexOf('5') === 0) b5++;
      else if (b.indexOf('6') === 0) b6++;
    }
    txt($('[data-cl-b2]'), b2); txt($('[data-cl-b5]'), b5); txt($('[data-cl-b6]'), b6);
    for (i = 0; i < R.length; i++) if (R[i].link_type === 'wired') wired++;
    txt($('[data-cl-wired]'), wired);
  }
  function wireClients() {
    /* R304：客户端一律用滚动容器查看未显示行，不再有展开按钮 */
    var more = $('[data-cl-more]'), card = $('#clientsCard');
    if (!more || !card) return;
    var open = false;
    more.addEventListener('click', function () {
      open = !open;
      if (card.classList.toggle) card.classList.toggle('is-open', open);
      var a = $('[data-cl-more-a]'), b = $('[data-cl-more-b]'), c = $('[data-cl-more-c]');
      if (a) a.hidden = open; if (b) b.hidden = open; if (c) c.hidden = !open;
    });
  }

  function fillClients(rows) {
    var tb = $('#tblClients'); if (!tb) return;
    var body = tb.tagName === 'TBODY' ? tb : $('tbody', tb); if (!body) return;
    var sig = sigOf(rows);
    if (sigCache['#tblClients'] === sig) return;
    sigCache['#tblClients'] = sig;
    body.textContent = '';
    if (!rows || !rows.length) {
      var tr0 = document.createElement('tr');
      tr0.innerHTML = '<td colspan="10" class="td-na">' + NA + '</td>';
      body.appendChild(tr0); return;
    }
    rows.slice(0, 50).forEach(function (r) {
      var tr = document.createElement('tr'), td, i, mac = String(r.mac || '').toLowerCase();
      var kind = r.link_type === 'wired' ? 'wired' : 'wireless';
      tr.setAttribute('data-kind', kind);
      /* 0 设备：接入类型图标（无线波纹/有线电脑）+ 名称/IP 双行，两类不同色 */
      td = document.createElement('td'); td.className = 'cl-td-dev'; td.setAttribute('data-host', v(r.host));
      var dev = document.createElement('div'); dev.className = 'cl-dev'; dev.setAttribute('data-kind', kind);
      var ico = document.createElement('span'); ico.className = 'cl-ico'; ico.setAttribute('data-kind', kind);
      var t = document.createElement('div'); t.className = 'cl-dev-t';
      var n = document.createElement('span'); n.className = 'cl-dev-n'; n.textContent = v(r.host);
      var sub = document.createElement('span'); sub.className = 'cl-dev-s';
      sub.textContent = v(r.ip) === NA ? v(r.mac) : v(r.ip);
      t.appendChild(n); t.appendChild(sub); dev.appendChild(ico); dev.appendChild(t); td.appendChild(dev);
      tr.appendChild(td);
      /* 1 MAC（原字段保留） */
      td = document.createElement('td'); td.textContent = v(r.mac); tr.appendChild(td);
      /* 2 所属射频：无线为频段真值（带波纹小图标）；有线为「有线」+ 电脑小图标，独立着色 */
      td = document.createElement('td');
      var bd = document.createElement('span'); bd.className = 'cl-band';
      var bkey = kind === 'wired' ? 'wired' : (bandKey(r.band) || '');
      if (bkey) bd.setAttribute('data-band', bkey);
      var bi = document.createElement('span'); bi.className = 'cl-band-ico';
      var bt = document.createElement('span'); bt.textContent = kind === 'wired' ? '有线' : v(r.band);
      bd.appendChild(bi); bd.appendChild(bt); td.appendChild(bd);
      td.setAttribute('data-band', bkey);
      tr.appendChild(td);
      /* 3 速率 / 4 连接时长 / 5 上传 / 6 下载 / 7 信号 / 8 累计流量 */
      var vals = [
        (r.rate_mbps === null || r.rate_mbps === undefined ? NA : r.rate_mbps + ' Mbps'),
        (r.connected_s === null || r.connected_s === undefined ? NA : fmtDur(r.connected_s)),
        fmtBytes(r.rx_bytes), fmtBytes(r.tx_bytes),
        (r.rssi === null || r.rssi === undefined ? NA : r.rssi + ' dBm'),
        ((r.rx_bytes === null || r.tx_bytes === null || r.rx_bytes === undefined || r.tx_bytes === undefined)
          ? NA : fmtBytes(Number(r.rx_bytes) + Number(r.tx_bytes)))
      ];
      for (i = 0; i < vals.length; i++) {
        td = document.createElement('td');
        if (i === 2 || i === 3) { /* 上传 / 下载：双色真实采样波形 + 数值 */
          var dir = i === 2 ? 'ul' : 'dl';
          var flow = document.createElement('span'); flow.className = 'cl-flow';
          flow.setAttribute('data-dir', dir);
          var sp = makeSpark(dir, mac); if (sp) flow.appendChild(sp);
          var num = document.createElement('b'); num.textContent = vals[i];
          flow.appendChild(num); td.appendChild(flow);
        } else if (i === 4 && r.rssi !== null && r.rssi !== undefined) {
          /* R304 参考图：信号列按 RSSI 真值分档彩条，不编造档位 */
          /* R307：彩条宽度与档位由同一个真实 RSSI 标定得出（不再用 4 档近似） */
          var num = Number(r.rssi), tone = rssiTone(num), w = rssiPct(num);
          var sig = document.createElement('span'); sig.className = 'cl-sig';
          sig.setAttribute('data-tone', tone);
          var bar = document.createElement('span'); bar.className = 'cl-sig-bar';
          var fill = document.createElement('i');
          fill.style.width = w.toFixed(1) + '%';
          bar.appendChild(fill);
          var st = document.createElement('span'); st.textContent = vals[i];
          sig.appendChild(st); sig.appendChild(bar); td.appendChild(sig);
        } else { td.textContent = vals[i]; }
        tr.appendChild(td);
      }
      /* 9 操作：退出按钮（原字段保留） */
      td = document.createElement('td'); td.className = 'cl-td-act';
      var b = document.createElement('button');
      b.type = 'button'; b.className = 'uf-btn uf-btn-sm'; b.textContent = '退出';
      b.setAttribute('data-kick', (v(r.mac) === NA || kind === 'wired') ? '' : String(r.mac));
      if (v(r.mac) === NA || kind === 'wired') b.disabled = true;  /* 有线用户不在 station dump，无踢除真值 */
      td.appendChild(b); tr.appendChild(td);
      body.appendChild(tr);
    });
  }

  function kickOne(mac) {
    if (!mac) return;
    try {
      var x = new XMLHttpRequest();
      x.open('POST', '/ubus', true);
      x.setRequestHeader('Content-Type', 'application/json');
      x.timeout = 8000;
      x.send(JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'call',
        params: ['ztjm', 'kick', { mac: mac }] }));
    } catch (e) {}
    try {
      var y = new XMLHttpRequest();
      y.open('GET', '/cgi-bin/ztjm-role?kick=1&mac=' + encodeURIComponent(mac), true);
      y.send(null);
    } catch (e) {}
  }

  /* ---------- 5c-1. 桥接链路测速（R300 / R412 口径） ----------
   * 界面只发起一次测速请求：ubus ztjm.speed → 1.2s 未回自动走 CGI 兜底，
   * 由 speedBusy/done 闸防连点堆积；只显示真值，绝不编造 Mbps。
   * R412：R405 起主题包**不装 iperf3、不起服务端、不提供 ubus/CGI 测速端点**
   *   （R397 的「随包自动起 iperf3 -s」是合包引擎时代归档口径，已作废）。
   *   测速能力由固件仓编译期固化：iperf3 二进制 + 服务端监听 + 等价
   *   `/ubus` 的 ztjm.speed 或 `/cgi-bin/ztjm-role?speed=1` 端点；缺能力时
   *   明确提示固件仓需补，不假装测过、不写 uci、不装二进制。 */
  var speedBusy = false;
  function speedOnce() {
    if (speedBusy) return;
    speedBusy = true;
    var out = $('[data-tool-out]'), ipEl = $('[data-ping-ip]');
    var ip = ipEl ? String(ipEl.value || '').trim() : '', done = false;
    if (out) out.textContent = '测速中…（单次 3 秒单流，测本端 ↔ 对端无线桥接链路）';
    function finish(d) {
      if (done) return;
      done = true; speedBusy = false;
      if (!out) return;
      if (!d || d.ok === false) {
        out.textContent = '测速：' + (d && d.err ? d.err : '未取到结果（需固件仓提供测速能力：iperf3 与 ubus/CGI 测速端点）');
      } else {
        /* R327：真值兜底，任何字段缺失都不显示 undefined */
        var peerIp = ((lastData || {}).peer || {}).ip || NA;
        var tip = d.ip || (ipEl && ipEl.value ? ipEl.value : peerIp);
        out.textContent = '桥接链路测速：' + d.mbps + ' Mbps'
          + (d.rx_mbps !== null && d.rx_mbps !== undefined ? ' · 接收 ' + d.rx_mbps + ' Mbps' : '')
          + (d.tx_mbps !== null && d.tx_mbps !== undefined ? ' · 发送 ' + d.tx_mbps + ' Mbps' : '')
          + '（' + (d.tool || '测速工具') + ' ' + (d.secs || 3) + ' 秒单流，目标 ' + tip + '；留空自动取对端）';
      }
    }
    try {
      var x = new XMLHttpRequest();
      x.open('POST', '/ubus', true);
      x.setRequestHeader('Content-Type', 'application/json');
      x.timeout = 10000;
      x.onreadystatechange = function () {
        if (x.readyState === 4) {
          try { var r = JSON.parse(x.responseText); finish((r.result || [])[1] || null); }
          catch (e) { finish(null); }
        }
      };
      x.ontimeout = function () { finish(null); };
      x.send(JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'call',
        params: ['ztjm', 'speed', { ip: ip }] }));
    } catch (e) {}
    try {
      setTimeout(function () {
        if (done) return;
        var y = new XMLHttpRequest();
        y.open('GET', '/cgi-bin/ztjm-role?speed=1&ip=' + encodeURIComponent(ip), true);
        y.timeout = 10000;
        y.onreadystatechange = function () {
          if (y.readyState === 4) {
            try { finish(JSON.parse(y.responseText)); } catch (e) { finish(null); }
          }
        };
        y.ontimeout = function () { finish(null); };
        y.send(null);
      }, 1200);
    } catch (e) {}
  }

  /* ---------- 5c. 工具菜单（R297：参考 airOS 的 Tools 下拉，全中文） ----------
   * 只做说明与页内定位，绝不假装具备 UBNT 专有的天线对准/发现/airView 等功能。 */
  function wireTools() {
    /* R327：只保留 3 个真能点开使用的工具；UBNT 专有/无真值来源的 4 个空按钮已删，
       不留"点了只弹说明"的假入口。survey→扫描入口、ping→Ping 窗口并聚焦输入框、
       speed→speedOnce 真实单次测速。 */
    var msg = {
      survey: '站点扫描：本页「搜索上游 WDS 组」即为扫描入口，点「搜索无线 / WDS 组」即可。',
      ping: 'Ping：已打开本页「Ping 窗口」，点「开始」即测对端延时、抖动与丢包。',
      speed: '测速：点即测本端↔对端无线桥接链路（单次 3 秒真值；需固件仓固化 iperf3 与测速端点，主题包不装不编造）。'
    };
    var els = $$('[data-tool]');
    els.forEach(function (b) {
      b.addEventListener('click', function () {
        var k = b.getAttribute('data-tool'), out = $('[data-tool-out]');
        if (k === 'speed') { speedOnce(); return; }
        if (out) out.textContent = msg[k] || '工具说明暂缺';
        if (k === 'survey') {
          var sc = $('.ztjm-scan') || $('[data-ztjm-scan]');
          if (sc && sc.scrollIntoView) sc.scrollIntoView();
        } else if (k === 'ping') {
          var pw = $('#pgWin'); if (pw && pw.scrollIntoView) pw.scrollIntoView();
          var ipEl = $('[data-ping-ip]'); if (ipEl && ipEl.focus) ipEl.focus();
        }
      });
    });
  }

  /* ---------- 5b. Ping 窗口（R297：观察桥接延时/干扰） ----------
   * 点「开始」才发请求；ubus 优先 + 1.2s CGI 兜底；链式 setTimeout，
   * 页面隐藏停表、在途请求不并发；不常驻、不轮询数据接口之外的东西。 */
  function pingRow(seq, rtt, ok) {
    var C = nodes(), body = C.pingOut, box = body ? body.closest('.uf-scroll') : null;
    if (!body) return;
    var atBottom = !box || (box.scrollHeight - box.scrollTop - box.clientHeight < 40);
    var tr = document.createElement('tr');
    var ep = clockDev ? clockBase + Math.floor((Date.now() - clockT0) / 1000) : Math.floor(Date.now() / 1000);
    var hms = fmtClock(ep).slice(-8);
    var ip = (C.pingIp && C.pingIp.value) ? C.pingIp.value : (((lastData || {}).peer || {}).ip || NA);
    [String(seq), hms, ip, (rtt === null || rtt === undefined ? NA : Number(rtt).toFixed(2) + ' ms'),
      (ok ? '可达' : '超时/丢包')].forEach(function (t) {
      var td = document.createElement('td'); td.textContent = t; tr.appendChild(td);
    });
    if (!ok) tr.lastChild.dataset.tone = 'bad';
    body.appendChild(tr);
    while (body.children.length > PING_MAX) body.removeChild(body.firstChild);
    if (atBottom && box) box.scrollTop = box.scrollHeight;   /* 用户翻看历史时不抢滚动条 */
  }
  function pingStat() {
    var C = nodes(), el = C.pingStat;
    if (!el) return;
    var n = pingRtts.length, avg = 0, jit = 0, i;
    for (i = 0; i < n; i++) avg += pingRtts[i];
    avg = n ? avg / n : null;
    if (n > 1) { for (i = 1; i < n; i++) jit += Math.abs(pingRtts[i] - pingRtts[i - 1]); jit /= (n - 1); }
    var loss = pingSent ? Math.round(pingLost * 100 / pingSent) : 0;
    el.textContent = '已发 ' + pingSent + ' · 丢包 ' + loss + '% · 平均 '
      + (avg === null ? NA : avg.toFixed(2) + ' ms') + ' · 抖动 '
      + (n > 1 ? jit.toFixed(2) + ' ms' : NA);
  }
  function pingValid(ip) {
    var a = String(ip || '').split('.');
    if (a.length !== 4) return false;
    return a.every(function (x) { return /^\d+$/.test(x) && Number(x) <= 255; });
  }
  function pingTick() {
    if (!pingRunning || document.hidden === true) { pingSchedule(); return; }
    var C = nodes(), ip = C.pingIp ? String(C.pingIp.value || '').replace(/^\s+|\s+$/g, '') : '';
    if (!pingValid(ip)) { pingStop(); return; }
    pingSeq++; pingSent++;
    var seq = pingSeq, done = false;
    function fin(d) {
      if (!done) { done = true; }
      else return;
      var rtt = (d && d.rtt_ms !== null && d.rtt_ms !== undefined) ? Number(d.rtt_ms) : null;
      var ok = !!(d && d.ok === true && rtt !== null && !isNaN(rtt));
      if (ok) pingRtts.push(rtt); else pingLost++;
      if (pingRtts.length > PING_MAX) pingRtts.shift();
      pingRow(seq, ok ? rtt : null, ok);
      pingStat();
      pingSchedule();
    }
    try {
      var x = new XMLHttpRequest();
      x.open('POST', '/ubus', true);
      x.setRequestHeader('Content-Type', 'application/json');
      x.timeout = 4000;
      x.onreadystatechange = function () {
        if (x.readyState !== 4) return;
        if (x.status === 200) {
          try {
            var r = JSON.parse(x.responseText);
            var d = (r && r.result && r.result.length >= 2) ? r.result[1] : r;
            if (d && d.ok === true) fin(d);   /* 让 1.2s 的 CGI 兜底去处理失败 */
          } catch (e) {}
        }
      };
      x.onerror = function () {};
      x.send(JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'call',
        params: ['ztjm', 'ping', { ip: ip }] }));
    } catch (e) { fin(null); }
    /* ubus 不通 1.2s 后走 CGI 兜底；两者都被 fin 的 done 闸收口，不会双算 */
    setTimeout(function () {
      if (done) return;
      try {
        var y = new XMLHttpRequest();
        y.open('GET', '/cgi-bin/ztjm-role?ping=1&ip=' + encodeURIComponent(ip), true);
        y.timeout = 4000;
        y.onreadystatechange = function () {
          if (y.readyState !== 4) return;
          try { fin(JSON.parse(y.responseText)); } catch (e) { fin(null); }
        };
        y.onerror = function () { fin(null); };
        y.send(null);
      } catch (e) { fin(null); }
    }, 1200);
    /* 最终保底：ubus/CGI 都不回包也不能让链式排程停摆 */
    setTimeout(function () { if (!done) fin(null); }, 3500);
  }
  function pingSchedule() {
    if (pingTimer) clearTimeout(pingTimer);
    if (!pingRunning) return;
    pingTimer = setTimeout(pingTick, PING_MS);
  }
  function pingStop() {
    pingRunning = false;
    if (pingTimer) clearTimeout(pingTimer);
    pingTimer = null;
    var C = nodes();
    if (C.pingStart) C.pingStart.disabled = false;
    if (C.pingStop) C.pingStop.disabled = true;
    pingStat();
  }
  function pingStart() {
    var C = nodes();
    var ip = C.pingIp ? String(C.pingIp.value || '').replace(/^\s+|\s+$/g, '') : '';
    if (!pingValid(ip)) {
      /* 未填时自动取对端 IP：优先后端 peer.ip，再按角色推算 */
      var d = lastData || {}, p = (d.peer || {}).ip, w = (d.wireless || {}).mode;
      if (p && pingValid(p)) ip = p;
      else if (w === 'wds-sta') ip = '172.10.10.241';
      else if (w === 'wds-ap') ip = '172.10.10.242';
      if (C.pingIp) C.pingIp.value = ip;
    }
    if (!pingValid(ip)) return;
    pingRunning = true; pingSeq = 0; pingSent = 0; pingLost = 0; pingRtts = [];
    if (C.pingOut) C.pingOut.textContent = '';
    if (C.pingStart) C.pingStart.disabled = true;
    if (C.pingStop) C.pingStop.disabled = false;
    pingTick();
  }
  function wirePing() {
    var C = nodes();
    if (C.pingStart) C.pingStart.addEventListener('click', pingStart);
    if (C.pingStop) C.pingStop.addEventListener('click', pingStop);
    var body = C.pingOut;
    if (body) body.addEventListener('click', function (ev) {
      var t = ev.target;
      if (t && t.getAttribute && t.getAttribute('data-kick') !== null) {
        kickOne(t.getAttribute('data-kick'));
      }
    });
    /* 连接用户表的退出按钮也用一次委托 */
    var cl = $('#tblClients');
    if (cl) cl.addEventListener('click', function (ev) {
      var t = ev.target;
      if (t && t.getAttribute && t.getAttribute('data-kick') !== null) {
        kickOne(t.getAttribute('data-kick'));
      }
    });
    document.addEventListener('visibilitychange', function () {
      if (document.hidden === true && pingRunning) {
        if (pingTimer) clearTimeout(pingTimer); pingTimer = null;
      } else if (document.hidden === false && pingRunning) pingSchedule();
    });
  }

  function fillTable(sel, rows, cols) {
    var tb = $(sel); if (!tb) return;
    var body = tb.tagName === 'TBODY' ? tb : $('tbody', tb); if (!body) return;
    var sig = sigOf(rows);
    if (sigCache[sel] === sig) return;
    sigCache[sel] = sig;
    body.textContent = '';
    if (!rows || !rows.length) {
      var tr = document.createElement('tr');
      tr.innerHTML = '<td colspan="' + cols.length + '" class="td-na">' + NA + '</td>';
      body.appendChild(tr); return;
    }
    rows.slice(0, 50).forEach(function (r) {
      var tr = document.createElement('tr');
      cols.forEach(function (c) {
        var td = document.createElement('td');
        var val = r[c];
        if (c === 'rssi' && val !== undefined && val !== null) {
          td.textContent = Math.round(val) + ' dBm';
          td.dataset.tone = val >= -65 ? 'good' : (val >= -75 ? 'warn' : 'bad');
        } else td.textContent = v(val);
        tr.appendChild(td);
      });
      body.appendChild(tr);
    });
  }
  function fillLog(rows) {
    var body = $('#tblLog tbody') || $('#logBox'); if (!body) return;
    var sig = sigOf(rows);
    if (sigCache.log === sig) return;
    sigCache.log = sig;
    body.textContent = '';
    if (!rows || !rows.length) {
      var d = document.createElement('div');
      d.className = 'td-na'; d.textContent = NA; body.appendChild(d); return;
    }
    rows.slice(0, 200).forEach(function (r) {
      var el = document.createElement('div');
      el.className = 'logline';
      el.textContent = (typeof r === 'string') ? r : ((r.time || '') + ' ' + (r.msg || ''));
      body.appendChild(el);
    });
  }

  /* ---------- 6. 拉取：链式 setTimeout，杜绝并发堆积 ---------- */
  function failed() {
    /* R357：取数失败保留上次密码待改提示（不改就一直提示），不清空页面 */
    syncClock(null); applyMode(null);
    document.body.dataset.haveData = '0';
  }
  function pull() {
    if (stopped || inflight || (document.hidden === true)) { schedule(); return; }
    inflight = true;
    var done = false, alt = false;
    var x = new XMLHttpRequest();
    var finish = function () {
      if (done || stopped) return;
      done = true; inflight = false; schedule();
      fireFileTransfer();   /* R411：首拉收尾后才发能力探测，不抢首屏连接 */
    };
    /* R324：主/备端点只在同一 pull 内切换一次，不叠加请求周期 */
    var send = function () {
      var base = alt ? API_ALT : API;
      x.open('GET', base + '?_=' + Date.now(), true);
      try { x.send(); } catch (e) { if (!retry()) { failed(); finish(); } }
    };
    var retry = function () {
      if (!alt) { alt = true; send(); return true; }
      return false;
    };
    x.timeout = 4000;
    x.onreadystatechange = function () {
      if (x.readyState !== 4 || done) return;
      if (x.status === 200) {
        try { fill(JSON.parse(x.responseText)); finish(); }
        catch (e) { if (!retry()) { failed(); finish(); } }
      } else if (!retry()) { failed(); finish(); }
    };
    x.onerror = x.ontimeout = function () { if (!retry()) { failed(); finish(); } };
    send();
  }
  /* ---------- 6a. 刷新间隔（R306） ----------
   * 借鉴 UniWRT Portal 的 netmap_interval：uci 可配 3~60 秒，非法值忽略回默认 5s。
   * 只改下一次链式 setTimeout 的间隔，不改"一次请求 + inflight 闸 + 隐藏页停表"口径，
   * 不新增定时器、不新增请求、不新增 uci 读取（值随同一次批量响应返回）。
   */
  function applyPoll(d) {
    var s = d && d.system ? Number(d.system.poll_interval) : 0;
    var ms = (isFinite(s) && s >= 3 && s <= 60) ? Math.round(s) * 1000 : 5000;
    if (ms !== pollMs) pollMs = ms;
  }

  function schedule() {
    if (timerPoll) clearTimeout(timerPoll);
    if (stopped) return;
    timerPoll = setTimeout(pull, pollMs);
  }
  function pause() {
    stopped = true;
    if (timerPoll) { clearTimeout(timerPoll); timerPoll = null; }
  }
  function resume() {
    if (!stopped) return;
    stopped = false;
    schedule();
  }

  /* ---------- 7. 启动 ---------- */
  /* ---------- 4a2. R357 默认密码持久提示 ----------
   * 三项真值随同一次 13 段批量响应的 system 段下发；不改哪项一直显示哪项。
   * 不新增定时器/请求/常驻；签名相同只跳过 DOM 写入，取数失败也不清空提示。 */
  var pwdSig = '';
  function pwdApply(f) {
    var g = $('[data-pwd-guard]'); if (!g) return;
    var m = { sys: !!(f && f.sys), wifi: !!(f && f.wifi), wds: !!(f && f.wds) };
    var sig = (m.sys ? '1' : '0') + (m.wifi ? '1' : '0') + (m.wds ? '1' : '0');
    if (sig === pwdSig) return;
    pwdSig = sig;
    var n = (m.sys ? 1 : 0) + (m.wifi ? 1 : 0) + (m.wds ? 1 : 0);
    if (n) { g.hidden = false; g.classList.add('is-on'); }
    else { g.hidden = true; g.classList.remove('is-on'); }
    $$('[data-pwd-item]').forEach(function (el) {
      if (el.classList) el.classList.toggle('is-pending', !!m[el.dataset.pwdItem]);
    });
    var c = $('[data-pwd-count]'); if (c) c.textContent = '待改 ' + n + ' 项';
  }
  function pwdFromSystem(S) {
    return { sys: !!(S && S.need_passwd_change), wifi: !!(S && S.need_wifi_passwd_change),
      wds: !!(S && S.need_wds_passwd_change) };
  }
  function pwdSave() {
    var cur = $('[data-pwd-cur]'), nw = $('[data-pwd-new]'), cf = $('[data-pwd-confirm]');
    var out = $('[data-pwd-out]');
    if (!cur || !nw || !cf) return;
    if (!nw.value || nw.value !== cf.value) {
      if (out) { out.textContent = '两次输入的新密码不一致'; out.className = 'cfg-out is-err'; } return;
    }
    if (!gateAllow()) { gateDeny(out); return; }
    var body = 'cur=' + encodeURIComponent(cur.value) + '&new=' + encodeURIComponent(nw.value) +
      '&confirm=' + encodeURIComponent(cf.value);
    if (out) { out.textContent = '提交中…'; out.className = 'cfg-out'; }
    try {
      var x = new XMLHttpRequest();
      x.open('POST', '/cgi-bin/ztjm-role?passwd=1', true);
      x.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
      x.timeout = 12000;
      x.onreadystatechange = function () {
        if (x.readyState !== 4) return;
        var d = {}; try { d = JSON.parse(x.responseText); } catch (e) {}
        if (d.ok) {
          cur.value = ''; nw.value = ''; cf.value = '';
          if (out) { out.textContent = d.msg || '系统登录密码已修改'; out.className = 'cfg-out is-ok'; }
          pwdApply(d.passwd_flags);
        } else if (!gateReply(d, out) && out) { out.textContent = '失败：' + (d.err || '未取到结果'); out.className = 'cfg-out is-err'; }
      };
      x.ontimeout = function () { if (out) { out.textContent = '提交超时，请重试'; out.className = 'cfg-out is-err'; } };
      x.send(body);
    } catch (e) {}
  }

  /* ---------- 4b. R328 配置编辑：出厂值写死、可改可存、未保存红色徽标 ----------
   * cfgget/cfgsave/reboot 只在点击时按需请求，不进 13 段批量响应、不新增定时器。
   * dirty 计数、同段提示全在浏览器侧算；保存后提示重启，绝不静默生效。 */
  var cfgOrig = {}, cfgLoaded = false, cfgSaving = false;
  function cfgEls() {
    return { badge: $('[data-cfg-dirty]'), form: $('[data-cfg-save]'),
      inputs: $$('[data-cfg-key]'), hint: $('[data-cfg-net-hint]'),
      out: $('[data-cfg-out]'), reboot: $('[data-cfg-reboot]') };
  }
  function cfgDirtyCount() {
    var C = cfgEls(), n = 0;
    C.inputs.forEach(function (el) {
      var k = el.dataset.cfgKey;
      if (cfgOrig[k] !== undefined && el.value !== cfgOrig[k]) n++;
      if (el.classList) el.classList.toggle('is-dirty', cfgOrig[k] !== undefined && el.value !== cfgOrig[k]);
    });
    return n;
  }
  function cfgBadge(n) {
    var b = cfgEls().badge;
    if (!b) return;
    b.textContent = '未保存 ' + n + ' 条';
    /* R385：红徽即"重启前未保存"警示，title 直接点明会丢失、点它去保存 */
    try { b.title = n > 0 ? ('⚠ 还有 ' + n + ' 条未保存修改：重启或离开会丢失，点击前往保存') : '配置已全部保存'; } catch (e) {}
    if (b.classList) b.classList.toggle('is-on', n > 0);
    else b.style.display = n > 0 ? 'inline-flex' : 'none';
  }
  /* ---------- R385 · 重启前未保存设置：标红并拦截，防止配置丢失 ----------
   * 触发点：①「保存后重启设备」按钮；② 关页/刷新/跳走的 beforeunload。
   * 只复用既有红徽 / 输入框 is-dirty / cfg-out.is-err 三处标红，不新增请求、
   * 定时器或常驻进程；未保存数由 cfgDirtyCount() 现场算，绝不静默重启。 */
  function cfgUnsavedGuard() {
    var C = cfgEls(), n = cfgDirtyCount();
    if (!n) return false;
    cfgBadge(n);
    if (C.out) {
      C.out.textContent = '⚠ 还有 ' + n + ' 条未保存修改：现在重启会丢失这些设置，请先点「保存」再重启（红色输入框即未保存项）';
      C.out.className = 'cfg-out is-err';
    }
    return true;
  }
  /* R386：给 ztjm-role.js 的「切换模式并重启」复用同一道防丢闸（零新增请求/定时器） */
  try { window.ztjmCfgUnsavedGuard = cfgUnsavedGuard; } catch (e) {}
  function ip2int(s) {
    var a = String(s || '').split('.');
    if (a.length !== 4) return null;
    for (var i = 0; i < 4; i++) { if (!/^\d+$/.test(a[i]) || Number(a[i]) > 255) return null; }
    return ((Number(a[0]) * 256 + Number(a[1])) * 256 + Number(a[2])) * 256 + Number(a[3]);
  }
  function cfgNetHint() {
    var C = cfgEls(), get = function (k) { var e = $('[data-cfg-key="' + k + '"]'); return e ? e.value : ''; };
    if (!C.hint) return;
    var devIp = get('ip_ap') || get('ip_master'), mask = get('mask'), gw = get('gw');
    var xi = ip2int(devIp), xm = ip2int(mask);
    var changed = ['ip_master','ip_client','ip_ap','mask','gw'].some(function (k) {
      var e = $('[data-cfg-key="' + k + '"]'); return e && cfgOrig[k] !== undefined && e.value !== cfgOrig[k];
    });
    if (!changed || xi === null || xm === null) { C.hint.classList.remove('is-on'); return; }
    var net = (xi & xm) >>> 0, ex = (net + 100) >>> 0;
    if (ex === xi) ex = (net + 101) >>> 0;
    var exIp = [(ex >>> 24) & 255, (ex >>> 16) & 255, (ex >>> 8) & 255, ex & 255].join('.');
    C.hint.textContent = '⚠ 管理网段将改变：请把电脑 IP 设为与设备同段，例如 ' + exIp +
      '，掩码 ' + mask + '，网关 ' + gw + '；否则会 ping 不通管理页。保存后重启再生效。';
    C.hint.classList.add('is-on');
  }
  function cfgFill(d) {
    var C = cfgEls();
    cfgOrig = {}; C.inputs.forEach(function (el) {
      var k = el.dataset.cfgKey, v = (d && d.keys && d.keys[k] !== undefined) ? String(d.keys[k]) : '';
      el.value = v; cfgOrig[k] = v;
    });
    cfgLoaded = true;
    if (C.out) { C.out.textContent = '已读取出厂/用户配置，共 ' + C.inputs.length + ' 项可改'; C.out.className = 'cfg-out'; }
    cfgBadge(0); cfgNetHint();
  }
  function cfgLoad() {
    if (cfgLoaded || !cfgEls().form) return;
    try {
      var x = new XMLHttpRequest();
      x.open('GET', '/cgi-bin/ztjm-role?cfgget=1', true);
      x.timeout = 8000;
      x.onreadystatechange = function () {
        if (x.readyState === 4) {
          try { var d = JSON.parse(x.responseText); cfgFill(d.ok ? d : null); }
          catch (e) { if (cfgEls().out) cfgEls().out.textContent = '配置读取失败，可稍后重试'; }
        }
      };
      x.ontimeout = function () { if (cfgEls().out) cfgEls().out.textContent = '配置读取超时'; };
      x.send(null);
    } catch (e) {}
  }
  function cfgSave() {
    var C = cfgEls();
    if (!gateAllow()) { gateDeny(C.out); return; }
    if (cfgSaving || !cfgLoaded) return;
    var n = cfgDirtyCount(), body = [];
    if (!n) { cfgBadge(0); if (C.out) { C.out.textContent = '没有未保存的修改'; C.out.className = 'cfg-out'; } return; }
    C.inputs.forEach(function (el) {
      var k = el.dataset.cfgKey;
      if (cfgOrig[k] !== undefined && el.value !== cfgOrig[k])
        body.push(encodeURIComponent(k) + '=' + encodeURIComponent(el.value));
    });
    cfgSaving = true;
    if (C.out) { C.out.textContent = '保存中…'; C.out.className = 'cfg-out'; }
    try {
      var x = new XMLHttpRequest();
      x.open('POST', '/cgi-bin/ztjm-role?cfgsave=1', true);
      x.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
      x.timeout = 12000;
      x.onreadystatechange = function () {
        if (x.readyState !== 4) return;
        cfgSaving = false;
        var d = {}; try { d = JSON.parse(x.responseText); } catch (e) {}
        if (d.ok) {
          /* 当前输入框就是用户提交的值：直接固化为新基线，清 is-dirty，不重拉不回滚 */
          cfgOrig = {}; C.inputs.forEach(function (el) {
            cfgOrig[el.dataset.cfgKey] = el.value;
            if (el.classList) el.classList.remove('is-dirty');
          });
          cfgBadge(0);
          if (d.passwd_flags) pwdApply(d.passwd_flags);   /* R357：改掉密码即时消项，不用等下次心跳 */
          if (C.out) { C.out.textContent = '已保存 ' + d.changed + ' 项，请重启后生效'; C.out.className = 'cfg-out is-ok'; }
          if (C.reboot) C.reboot.classList.add('is-on');
          if (d.net_changed && d.net_hint && C.hint) { C.hint.textContent = '⚠ ' + d.net_hint; C.hint.classList.add('is-on'); }
        } else if (!gateReply(d, C.out)) {
          if (C.out) { C.out.textContent = '保存失败：' + (d.err || '未取到结果'); C.out.className = 'cfg-out is-err'; }
          cfgBadge(n);
        }
      };
      x.ontimeout = function () { cfgSaving = false; if (C.out) { C.out.textContent = '保存超时，未保存项仍在'; C.out.className = 'cfg-out is-err'; } cfgBadge(n); };
      x.send(body.join('&'));
    } catch (e) { cfgSaving = false; }
  }
  function wireTabsAndConfig() {
    /* 通用页签（此前无任何 JS 接线，点了不切页） */
    $$('[data-tab]').forEach(function (b) {
      b.addEventListener('click', function () {
        var t = b.dataset.tab;
        $$('[data-tab]').forEach(function (x) { x.classList.toggle('is-on', x === b); });
        $$('[data-pane]').forEach(function (p) { p.classList.toggle('is-on', p.dataset.pane === t); });
        if (t === 'cfg') cfgLoad();
      });
    });
    /* 右上角徽标：非后台页点击回后台配置页 */
    var badge = cfgEls().badge;
    if (badge) badge.addEventListener('click', function () {
      if (!cfgEls().form) {
        if (!gateAllow()) { var o = $('[data-tool-out]'); if (o) o.textContent = GATE_MSG; }
        window.location.href = '/luci-static/ztjm/admin.htm?tab=cfg'; return;
      }
      var t = $('[data-tab="cfg"]'); if (t && t.click) t.click();
    });
    /* 输入即算未保存条数 + 同段提示 */
    $$('[data-cfg-key]').forEach(function (el) {
      el.addEventListener('input', function () { var n = cfgDirtyCount(); cfgBadge(n); cfgNetHint(); });
      el.addEventListener('change', function () { var n = cfgDirtyCount(); cfgBadge(n); cfgNetHint(); });
    });
    var sv = cfgEls().form; if (sv) sv.addEventListener('click', cfgSave);
    /* R385：离开/刷新页面前，有未保存项就先标红并弹原生挽留提示（无新增定时器） */
    try {
      window.addEventListener('beforeunload', function (ev) {
        try {
          if (cfgDirtyCount() > 0) {
            cfgBadge(cfgDirtyCount());
            var msg = '还有未保存的配置修改，离开会丢失，请先点「保存」';
            if (ev.preventDefault) ev.preventDefault();
            ev.returnValue = msg;
            return msg;
          }
        } catch (e) {}
      });
    } catch (e) {}
    /* R357：提示框"去修改"直达后台配置页；系统密码表单按需提交（不进批量响应） */
    var go = $('[data-pwd-go]');
    if (go) go.addEventListener('click', function () {
      if (!cfgEls().form) {
        if (!gateAllow()) { var o2 = $('[data-tool-out]'); if (o2) o2.textContent = GATE_MSG; }
        window.location.href = '/luci-static/ztjm/admin.htm?tab=cfg'; return;
      }
      var t = $('[data-tab="cfg"]'); if (t && t.click) t.click();
    });
    var ps = $('[data-pwd-save]'); if (ps) ps.addEventListener('click', pwdSave);
    var rb = cfgEls().reboot;
    if (rb) rb.addEventListener('click', function () {
      if (!gateAllow()) { gateDeny(cfgEls().out); return; }
      /* R385：重启前先把未保存项标红并拦下，绝不带着脏配置重启 */
      if (cfgUnsavedGuard()) return;
      if (!window.confirm('已保存的配置将在重启后生效，确定现在重启设备吗？')) return;
      try { var x = new XMLHttpRequest(); x.open('POST', '/cgi-bin/ztjm-role?reboot=1', true); x.send(''); } catch (e) {}
      if (cfgEls().out) { cfgEls().out.textContent = '正在重启…'; cfgEls().out.className = 'cfg-out'; }
    });
    /* 从其它页带 ?tab=cfg 进来直接打开配置页 */
    if (window.location.search.indexOf('tab=cfg') >= 0) {
      var t = $('[data-tab="cfg"]'); if (t && t.click) t.click();
    }
  }

  function boot() {
    safeStep('requireLogin', requireLogin);        /* R324：无 LuCI 会话跳登录页，口令仍由 LuCI 校验 */
    safeStep('markAdmin', markAdmin);              /* R359：进过后台 = 本次会话允许在 AP/WDS 界面修改并保存 */
    safeStep('initial', function () {
      applyMode(null); syncClock(null);           /* 先全部置 --，不闪假值 */
      nodes().meter.forEach(function (b) { paintMeter(b, null); });
      ensureClock();                             /* R339：唯一 1s 主心跳 */
    });
    safeStep('visibility', function () {
      document.addEventListener('visibilitychange', function () {
        if (document.hidden) pause(); else resume();
      });
      if (window.addEventListener) {
        window.addEventListener('pagehide', function () {
          pause();
          if (timerClock) { clearInterval(timerClock); timerClock = null; }
        });
        /* R413 · 取经 netui「UCI never cached: re-read on window focus」：
         * 同 tab 从别的窗口切回（document.hidden 不变、不触发 visibilitychange）时
         * 走既有 pull() 即时重读一次；pull 自带 stopped/inflight/hidden 闸与
         * schedule() 先清后设唯一 timerPoll，不新增定时器、不新增请求周期、零常驻。 */
        window.addEventListener('focus', function () {
          if (document.hidden || stopped) return;
          pull();
        });
      }
    });
    safeStep('tabs', wireTabsAndConfig);
    safeStep('tools', wireTools);
    safeStep('clients', wireClients);
    safeStep('theme', wireTheme);
    safeStep('ping', wirePing);
    safeStep('pull', pull);                      /* 首次立即拉一次，之后由 schedule() 串行排 */
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
  else boot();
})();
