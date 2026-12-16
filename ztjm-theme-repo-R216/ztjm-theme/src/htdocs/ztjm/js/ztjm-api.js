/* =============================================================
   ZTJM 取数字段层 —— 效果图字段 → 设备真值
   原则（R206 / R215）：只显示真实读数；取不到一律 '—'，
        绝不回落演示占位数值。
   兼容：5.4 / 6.18 内核旧浏览器（无 fetch 时用 XHR），
        25.x 同样走这套 CGI，不依赖 LuCI 前端。
   ============================================================= */
(function (root) {
  'use strict';

  var NA = '—';

  /* —— 传输：优先 fetch，降级 XHR —— */
  function get(url) {
    return new Promise(function (resolve, reject) {
      if (root.fetch) {
        fetch(url, { credentials: 'same-origin', cache: 'no-store' })
          .then(function (r){ return r.ok ? r.json() : Promise.reject(r.status); })
          .then(resolve, reject);
        return;
      }
      var x = new XMLHttpRequest();
      x.open('GET', url, true);
      x.setRequestHeader('Accept', 'application/json');
      x.onreadystatechange = function () {
        if (x.readyState !== 4) return;
        if (x.status >= 200 && x.status < 300) {
          try { resolve(JSON.parse(x.responseText)); }
          catch (e) { reject(e); }
        } else { reject(x.status); }
      };
      x.send(null);
    });
  }

  /* —— 取值工具：任何一层缺失都返回 NA —— */
  function pick(o, path) {
    if (!o) return NA;
    var ks = path.split('.'), v = o;
    for (var i = 0; i < ks.length; i++) {
      if (v === null || v === undefined) return NA;
      v = v[ks[i]];
    }
    return (v === null || v === undefined || v === '') ? NA : v;
  }
  function num(v, unit, digits) {
    if (v === NA || v === null || isNaN(v)) return NA;
    var n = Number(v);
    return (digits ? n.toFixed(digits) : String(n)) + (unit || '');
  }

  /* —— 信号三档：全站唯一阈值，勿在页面另写 —— */
  function sigLevel(dbm) {
    var n = Number(dbm);
    if (isNaN(n)) return 'na';
    if (n >= -55) return 'good';
    if (n >= -65) return 'mid';
    return 'bad';
  }

  var API = {
    NA: NA,
    get: get,
    pick: pick,
    num: num,
    sigLevel: sigLevel,

    /* 系统：型号 / IP / 运行时长 / 时间 / 负载 */
    system: function () {
      return get('/cgi-bin/ztjm/system').then(function (d) {
        return {
          board:     pick(d, 'board'),
          hostname:  pick(d, 'hostname'),
          lanip:     pick(d, 'lanip'),
          uptime:    pick(d, 'uptime'),
          localtime: pick(d, 'localtime'),
          load:      pick(d, 'load'),
          cpu:       pick(d, 'cpu'),
          mem:       pick(d, 'mem')
        };
      });
    },

    /* 无线：5G / 2.4G 射频卡（频段·信道·频率·带宽·信号·发射） */
    radios: function () {
      return get('/cgi-bin/ztjm/radio').then(function (d) {
        return (d && d.radios) ? d.radios : [];
      });
    },

    /* 已连接用户：单元格只放数值，单位在表头 */
    associates: function () {
      return get('/cgi-bin/ztjm/assoc').then(function (d) {
        return (d && d.list) ? d.list : [];
      });
    },

    /* 网桥：桥接状态 + 本端 + 对等（含链路距离/方位/时长/角色） */
    bridge: function () {
      return get('/cgi-bin/ztjm/bridge').then(function (d) {
        return d || {};
      });
    },

    /* 有线网口：按本机实际物理端口数量渲染 */
    ports: function () {
      return get('/cgi-bin/ztjm/ports').then(function (d) {
        return (d && d.ports) ? d.ports : [];
      });
    },

    /* Ping：默认目标按模式 242 / 241 / 网关 */
    ping: function (host) {
      return get('/cgi-bin/ztjm/ping?host=' + encodeURIComponent(host || ''));
    },

    /* —— 信号条组件：页面只准调这个，不许自造 —— */
    renderSig: function (dbm) {
      var lv = sigLevel(dbm);
      var pct = lv === 'na' ? 0 : Math.max(4, Math.min(100, Math.round((Number(dbm) + 100) * 2)));
      var val = (lv === 'na') ? NA : (Number(dbm) + ' dBm');
      return '<span class="ztjm-sig" data-level="' + lv + '">' +
               '<span class="ztjm-sig-label">信号值</span>' +
               '<span class="ztjm-sig-val">' + val + '</span>' +
               '<span class="ztjm-sig-track"><i class="ztjm-sig-fill" style="width:' + pct + '%"></i></span>' +
             '</span>';
    },

    /* 主题：浅/深只切 html[data-ztjm-theme]，不动布局 */
    theme: {
      KEY: 'ztjm-theme',
      get: function () {
        try { return localStorage.getItem(this.KEY) || 'dark'; } catch (e) { return 'dark'; }
      },
      set: function (m) {
        document.documentElement.setAttribute('data-ztjm-theme', m);
        try { localStorage.setItem(this.KEY, m); } catch (e) {}
      },
      toggle: function () {
        var n = this.get() === 'dark' ? 'light' : 'dark';
        this.set(n); return n;
      }
    }
  };

  root.ZTJM = API;
})(window);
