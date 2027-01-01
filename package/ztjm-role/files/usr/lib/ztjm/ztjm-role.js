/* ztjm-role 按钮接线 —— 防御式：任何异常都不外抛，绝不带崩主题页面
 * 用法：HTML 里加属性即可，不用写 JS
 *   <button data-ztjm-role="master">WDS 主模式</button>
 *   <button data-ztjm-role="client">WDS 客户端</button>
 *   <button data-ztjm-role="ap">AP 接入点</button>
 *   R334 作用域：<body data-ztjm-scope="admin|wds|ap">；
 *   admin 允许全部三按钮，wds 只允许 master/client，ap 不允许任何切换。
 *   越权按钮即便误写进 HTML 也不会绑定（fail-closed），提示去系统后台。
 *   <a data-ztjm-goto="admin">系统后台</a>
 *   <a data-ztjm-goto="wds">WDS 界面</a>
 *   <a data-ztjm-goto="ap">AP 界面</a>
 *   <button data-ztjm-confirm>确认连接正常</button>
 *   R295 搜索上游 WDS 组：
 *   <button data-ztjm-scan>搜索无线 / WDS 组</button>
 *   <div data-ztjm-scan-list></div>
 *   <input data-ztjm-ssid> <input data-ztjm-key type="password">
 *   <input data-ztjm-syspass type="password">（R297：保存前必须输入系统登录密码）
 * R298：搜索结果每行显示 SSID / MAC / 设备型号 / 信号值；扫描完成自动把最像 WDS 组
 *       的一条填入 SSID 输入框（中文 SSID 按值透传，不做字符集转换）。
 *   <button data-ztjm-join>填入密码并切换为 WDS 客户端</button>
 *   <script src="/luci-static/ztjm/js/ztjm-role.js"></script>
 * R359：切换 / 加入 / 确认等"修改并保存"类动作，必须先登录过系统后台
 *       （sysauth 会话 + 本次会话进过后台标记）；未登录明确提示，
 *       不发任何 ubus / CGI 请求；扫描、站点选择、界面跳转等读类动作不受影响。
 */
(function () {
	'use strict';
	if (window.__ztjmRoleWired) return;      // 防重复加载
	window.__ztjmRoleWired = true;

	var API_ROLE = '/cgi-bin/ztjm-role';
	/* R301：当前选中的上游 AP（含 BSSID/信道/频点），用于加入后锁定主端 */
	var selected = null;
	var UBUS = '/ubus';
	/* R334：按钮作用域白名单，按页面 body 的 data-ztjm-scope（兼容 data-page）取 */
	var ALLOWED = { admin: ['master', 'client', 'ap'], wds: ['master', 'client'], ap: [] };
	var SCOPE = safe(function () {
		return (document.body.getAttribute('data-ztjm-scope')
			|| document.body.getAttribute('data-page') || '');
	}) || '';
	var PAGES = { admin: '/cgi-bin/luci/admin/ztjm/role', wds: '/cgi-bin/luci/admin/ztjm/wds', ap: '/cgi-bin/luci/admin/ztjm/ap' };

	/* R386 切换提示（用户拍板）：切换即自动保存该模式并自动重启一次使其生效；
	 * 所有"生效条件 / 新真实 IP / 局域网 DHCP"都前置到本 confirm，避免切完 IP 变了
	 * 用户当前页失联、看不到任何提示。IP 与出厂配置真值（R384）严格一致。 */
	var IP_AP_MASTER = '172.10.10.241/22', IP_CLIENT = '172.10.10.242/22';
	var PC_SAME = '管理电脑请设 172.10.10.10~250、掩码 255.255.252.0、网关 172.10.10.241';
	var COMMON = '切换后会自动保存该模式（写入配置），并自动重启一次使其生效；'
		+ '重启后再输入 IP 即进入对应模式界面。\n\n';
	var TIP_CLIENT = '切换到 WDS 客户端模式后，本机真实 IP 变为 ' + IP_CLIENT + '。\n\n'
		+ PC_SAME + '，然后用 http://172.10.10.242 访问管理页。\n'
		+ '无线会断开重连约 1~2 分钟（WDS 正常现象）。\n\n'
		+ COMMON + '确定立即切换并重启生效？';
	var TIP_MASTER = '切换到 WDS 主模式后，本机 IP 为 ' + IP_AP_MASTER + '。\n'
		+ PC_SAME + '。无线会重连 1~2 分钟。\n\n' + COMMON + '确定立即切换并重启生效？';
	var TIP_AP = '切换到 AP 模式后，本机 IP 为 ' + IP_AP_MASTER + '，双频 SSID 开启。\n'
		+ '⚠ 局域网需有 DHCP 服务：AP 模式本机不发 DHCP（出厂关闭 DHCP 服务端），'
		+ '需由上游路由 / 主路由提供 DHCP，终端才能自动获得地址；'
		+ '本机固定 172.10.10.241/22，管理电脑可设同段或由局域网 DHCP 分配。\n\n'
		+ COMMON + '确定立即切换并重启生效？';
	var TIP_JOIN = '将先校验系统登录密码，通过后才把选中的上游 SSID 写入 /etc/config/ztjm 并强制重灌 WDS 客户端模板。\n'
		+ '搜索选中的上游会同时锁定其 BSSID、信道与频点，不靠自动乱扫，直接按主端频率建链通信。\n'
		+ '只改过 SSID 就无线密码留空（保留原密码）；上游改过密码就填新无线密码。\n'
		+ '本机真实 IP 为 ' + IP_CLIENT + '，' + PC_SAME + '，用 http://172.10.10.242 访问。\n'
		+ '无线会重连 1~2 分钟；加入后仍需在系统后台确认连接正常。确定连接？';

	function safe(fn) { try { return fn(); } catch (e) { return undefined; } }

	/* ---------- R359 后台登录闸（与 ztjm.js 同口径） ---------- */
	var GATE_MSG = '本界面任何修改保存，需先正确登录系统后台后才能修改和保存。';
	function adminAuthed() {
		/* R385：与 ztjm.js / ztjm-role CGI 同口径。6.18 ucode LuCI 的 sysauth_http
		   是 HttpOnly，document.cookie 读不到；以取数 CGI 的 system.authed 服务端
		   会话真值为权威（window.ZTJM_DATA 由主心跳写入，零新增请求），
		   再回退本地 cookie 双名探测。否则「修改设置都能保存」在 6.18 会失效。 */
		try {
			if (document.documentElement.hasAttribute('data-no-auth')) return true;
			if (window.ZTJM_DATA && window.ZTJM_DATA.system
				&& window.ZTJM_DATA.system.authed === true) return true;
			if (/(?:^|;\s*)sysauth(?:_http)?=/.test(document.cookie)) return true;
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
	function gateDeny() { toast(GATE_MSG, true); return false; }
	markAdmin();   /* 后台页加载即标记"本次会话已登录后台" */

	function toast(msg, isErr) {
		return safe(function () {
			var d = document.createElement('div');
			d.textContent = msg;
			d.style.cssText = 'position:fixed;left:50%;top:24px;transform:translateX(-50%);z-index:99999;'
				+ 'padding:10px 18px;border-radius:4px;font-size:13px;max-width:86%;line-height:1.6;'
				+ 'background:' + (isErr ? '#a4262c' : '#2d7d46') + ';color:#fff;box-shadow:0 3px 10px rgba(0,0,0,.35)';
			document.body.appendChild(d);
			setTimeout(function () { safe(function () { d.remove(); }); }, isErr ? 6000 : 3200);
		});
	}

	/* ubus 优先，失败走 CGI 兜底（不依赖 ACL） */
	function callRole(mode, cb) {
		if (!gateAllow()) { gateDeny(); return; }
		var done = false;
		function fin(r) { if (!done) { done = true; cb(r); } }
		safe(function () {
			var x = new XMLHttpRequest();
			x.open('POST', UBUS, true);
			x.setRequestHeader('Content-Type', 'application/json');
			x.timeout = 8000;
			x.onreadystatechange = function () {
				if (x.readyState !== 4) return;
				if (x.status === 200) {
					try { fin(JSON.parse(x.responseText)); } catch (e) { fin(null); }
				} else { fin(null); }
			};
			x.onerror = function () { fin(null); };
			x.send(JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'call',
				params: ['ztjm', 'role', { mode: mode }] }));
		});
		setTimeout(function () {
			if (done) return;
			safe(function () {
				var y = new XMLHttpRequest();
				y.open('GET', API_ROLE + '?mode=' + encodeURIComponent(mode), true);
				y.timeout = 10000;
				y.onreadystatechange = function () {
					if (y.readyState !== 4) return;
					try { fin(JSON.parse(y.responseText)); } catch (e) { fin({ ok: y.status === 200, fallback: true }); }
				};
				y.onerror = function () { fin({ ok: false, err: 'network' }); };
				y.send(null);
			});
		}, 1200);
	}

	/* R295 通用 ubus→CGI 兜底：ubus 优先，1.2s 没回就走 CGI（不依赖 ACL） */
	function ubusData(r) {
		if (!r) return null;
		if (r.result && r.result.length >= 2) return r.result[1];
		return r;
	}
	function rpc(method, params, fallbackUrl, cb, fallbackBody) {
		var done = false;
		function fin(r) { if (!done) { done = true; cb(ubusData(r)); } }
		safe(function () {
			var x = new XMLHttpRequest();
			x.open('POST', UBUS, true);
			x.setRequestHeader('Content-Type', 'application/json');
			x.timeout = 8000;
			x.onreadystatechange = function () {
				if (x.readyState !== 4) return;
				if (x.status === 200) {
					try { fin(JSON.parse(x.responseText)); } catch (e) { fin(null); }
				} else { fin(null); }
			};
			x.onerror = function () { fin(null); };
			x.send(JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'call',
				params: ['ztjm', method, params] }));
		});
		setTimeout(function () {
			if (done) return;
			safe(function () {
				var y = new XMLHttpRequest();
				y.open(fallbackBody ? 'POST' : 'GET', fallbackUrl, true);
				if (fallbackBody) y.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
				y.timeout = 10000;
				y.onreadystatechange = function () {
					if (y.readyState !== 4) return;
					try { fin(JSON.parse(y.responseText)); } catch (e) { fin(null); }
				};
				y.onerror = function () { fin(null); };
				y.send(fallbackBody || null);
			});
		}, 1200);
	}

	/* 扫描结果只用 textContent 渲染，SSID 再怪也不会 XSS */
	function renderScan(d) {
		var box = safe(function () { return document.querySelector('[data-ztjm-scan-list]'); });
		if (!box) return;
		safe(function () { while (box.firstChild) box.removeChild(box.firstChild); });
		var list = (d && d.aps) || [], i, empty, rowsArr = [];
		if (!d || d.ok === false) {
			empty = document.createElement('span');
			empty.textContent = '扫描失败：请确认 iwinfo 可用，或稍后重试';
			safe(function () { box.appendChild(empty); });
			return;
		}
		if (!list.length) {
			empty = document.createElement('span');
			empty.textContent = '未搜到无线，可再点一次搜索';
			safe(function () { box.appendChild(empty); });
			return;
		}
		for (i = 0; i < list.length && i < 32; i++) {
			(function (ap) {
				/* R295：row/left/mid/meta 必须是 IIFE 内局部，不能用外层 var，
				   否则所有行的点击回调都闭包到最后一行的 row，高亮会串行。 */
				var row = document.createElement('button'),
					left = document.createElement('span'),
					mid = document.createElement('span'),
					meta = document.createElement('span'), tag;
				row.type = 'button';
				row.className = 'zs-item';
				left.className = 'zs-ssid';
				left.textContent = ap.ssid || '(隐藏 SSID)';
				/* R298：MAC + 设备型号（取不到显示 --，不猜 OUI/机型） */
				mid.className = 'zs-mid';
				mid.textContent = 'MAC ' + (ap.mac || ap.bssid || '--')
					+ ' · 型号 ' + (ap.model || '--');
				meta.className = 'zs-meta';
				meta.textContent = (ap.signal === null || ap.signal === undefined ? '--' : ap.signal + ' dBm')
					+ ' · ch' + (ap.channel === null || ap.channel === undefined ? '--' : ap.channel)
					+ (ap.freq_mhz === null || ap.freq_mhz === undefined ? '' : ' · ' + ap.freq_mhz + 'MHz')
					+ ' · ' + (ap.encryption || '--');
				if (ap.wds_hint) {
					tag = document.createElement('span');
					tag.className = 'zs-tag';
					tag.textContent = '疑似 WDS 组';
					left.appendChild(tag);
				}
				safe(function () { row.appendChild(left); row.appendChild(mid); row.appendChild(meta); });
				row.addEventListener('click', function (ev) {
					ev.preventDefault();
					safe(function () {
						var si = document.querySelector('[data-ztjm-ssid]');
						var ki = document.querySelector('[data-ztjm-key]');
						if (si) si.value = ap.ssid || '';
						if (ki) { ki.value = ''; ki.focus(); }
						selected = ap;
						var on = document.querySelectorAll('.zs-item.is-on'), j;
						for (j = 0; j < on.length; j++) on[j].classList.remove('is-on');
						row.classList.add('is-on');
					});
					toast('已填入「' + (ap.ssid || '') + '」，上游改过密码就填新密码，没改就留空');
				});
				safe(function () { box.appendChild(row); });
				rowsArr.push(row);
			})(list[i]);
		}
		/* R298：扫描后自动填入最像 WDS 组的那条（没有就取信号最强的第一条），
		   中文 SSID 直接按值赋给 input.value，不经编码/解码，天然可识别。 */
		safe(function () {
			var pick = null, k;
			for (k = 0; k < list.length; k++) { if (list[k].wds_hint) { pick = list[k]; break; } }
			if (!pick && list.length) pick = list[0];
			if (!pick || !pick.ssid) return;
			var si = document.querySelector('[data-ztjm-ssid]');
			if (si) si.value = pick.ssid;
			selected = pick;
			var idx = 0;
			for (k = 0; k < list.length; k++) { if (list[k] === pick) { idx = k; break; } }
			if (rowsArr[idx]) rowsArr[idx].classList.add('is-on');
		});
	}

	function scanNow() {
		toast('正在搜索附近无线 / WDS 组…');
		rpc('scan', {}, API_ROLE + '?scan=1', renderScan);
	}

	function joinNow() {
		if (!gateAllow()) { gateDeny(); return; }
		var si = safe(function () { return document.querySelector('[data-ztjm-ssid]'); });
		var ki = safe(function () { return document.querySelector('[data-ztjm-key]'); });
		var pi = safe(function () { return document.querySelector('[data-ztjm-syspass]'); });
		var ssid = si ? String(si.value || '').replace(/^\s+|\s+$/g, '') : '';
		var key = ki ? String(ki.value || '') : '';
		var syspass = pi ? String(pi.value || '') : '';
		if (!ssid) { toast('请先点「搜索无线 / WDS 组」并选中上游，或手填 SSID', true); return; }
		if (!syspass) { toast('保存前必须输入系统登录密码（不是无线密码）', true); return; }
		if (!safe(function () { return window.confirm(TIP_JOIN); })) return;
		toast('正在校验系统密码并写入 SSID…');
		/* R301：把扫描选中的 BSSID / 信道 / 频点一起下发，引擎写入 ztjm 后由
		   wireless_client 锁 bssid + radio.channel，wifi reload 即按主端频率建链。 */
		var bssid = selected ? (selected.mac || selected.bssid || '') : '';
		var ch = (selected && selected.channel !== null && selected.channel !== undefined) ? String(selected.channel) : '';
		var fq = (selected && selected.freq_mhz !== null && selected.freq_mhz !== undefined) ? String(selected.freq_mhz) : '';
		rpc('join', { ssid: ssid, key: key, syspass: syspass, bssid: bssid, channel: ch, freq_mhz: fq },
			API_ROLE + '?join=1&ssid=' + encodeURIComponent(ssid) + '&key=' + encodeURIComponent(key)
				+ '&bssid=' + encodeURIComponent(bssid) + '&channel=' + encodeURIComponent(ch)
				+ '&freq=' + encodeURIComponent(fq),
			function (r) {
				if (r && (r.ok === true || r.result)) {
					toast('已切换，请在 30 秒内点「确认连接正常」');
					setTimeout(function () { safe(function () { location.reload(); }); }, 2500);
				} else if (r && r.need_admin_login) {
					gateDeny();
				} else {
					toast('未保存：系统密码不正确或无法校验（需 openssl passwd）', true);
				}
			}, 'syspass=' + encodeURIComponent(syspass));
	}

	/* ---------- R386 切换即自动保存 + 自动重启生效 ----------
	 * 引擎 apply() 已把 uci / 无线 / IP / 主机名 / role 落盘（= 自动保存该模式），
	 * 但「点完就生效」还差重启：网络与无线运行态要开机收敛一次。
	 * 流程：切换前过 R385 防丢闸（有未保存设置标红拦下）→ 引擎切换 →
	 * 解除 30s 回滚看门狗 → 一次性延时发重启（不新增常驻/轮询定时器）。 */
	function unsavedBlocked() {
		try {
			var g = window.ztjmCfgUnsavedGuard;
			if (typeof g === 'function' && g()) {
				toast('⚠ 还有未保存的设置：切换后会自动重启，请先点「保存」再切换（红色输入框即未保存项）', true);
				return true;
			}
		} catch (e) {}
		return false;
	}
	function rebootToApply(mode) {
		var tip = mode === 'client'
			? '模式已自动保存，正在重启生效。重启后请用 http://172.10.10.242 访问 WDS 客户端界面（管理电脑需与 172.10.10.0/22 同段）'
			: '模式已自动保存，正在重启生效。重启后请用 http://172.10.10.241 访问对应模式界面';
		toast(tip);
		try {
			/* 与 ztjm.js「保存后重启设备」同口径：POST + CGI admin_gate */
			setTimeout(function () {
				safe(function () {
					var x = new XMLHttpRequest();
					x.open('POST', API_ROLE + '?reboot=1', true);
					x.send('');
				});
			}, 1500);
		} catch (e) {}
	}

	function confirmNow() {
		if (!gateAllow()) { gateDeny(); return; }
		safe(function () {
			var x = new XMLHttpRequest();
			x.open('POST', UBUS, true);
			x.setRequestHeader('Content-Type', 'application/json');
			x.send(JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'call', params: ['ztjm', 'confirm', {}] }));
		});
		safe(function () {
			var y = new XMLHttpRequest();
			y.open('GET', API_ROLE + '?confirm=1', true);
			y.send(null);
		});
		toast('已确认，回滚已解除');
	}

	function wire() {
		safe(function () {
			var i, els = document.querySelectorAll('[data-ztjm-role]');
			for (i = 0; i < els.length; i++) {
				els[i].addEventListener('click', function (ev) {
					ev.preventDefault();
					var m = this.getAttribute('data-ztjm-role');
					var ok = ALLOWED[SCOPE] || [], j, permit = false;
					for (j = 0; j < ok.length; j++) { if (ok[j] === m) { permit = true; break; } }
					if (!permit) {
						toast('此页面不允许该切换（AP/WDS 互切只在系统后台）', true);
						return;
					}
					if (!gateAllow()) { gateDeny(); return; }
					/* R386：要自动重启，先保证没有未保存设置（标红防丢，与 R385 同闸） */
					if (unsavedBlocked()) return;
					var tip = m === 'client' ? TIP_CLIENT : (m === 'master' ? TIP_MASTER : (m === 'ap' ? TIP_AP : '确定切换模式？'));
					if (!safe(function () { return window.confirm(tip); })) return;
					toast('正在自动保存该模式并准备重启生效…');
					callRole(m, function (r) {
						if (r && (r.ok === true || r.result)) {
							/* 引擎 apply() 已落盘 = 自动保存该模式；先解除 30s 回滚看门狗，
							   再自动重启一次让运行态与根入口分流真正生效。 */
							confirmNow();
							rebootToApply(m);
						} else if (r && r.need_admin_login) {
							gateDeny();
						} else {
							toast('切换失败（未重启）：请检查 rpcd/ACL，或改用命令行 ztjm-role ' + m, true);
						}
					});
				});
			}
		});
		safe(function () {
			var i, els = document.querySelectorAll('[data-ztjm-goto]');
			for (i = 0; i < els.length; i++) {
				els[i].addEventListener('click', function (ev) {
					ev.preventDefault();
					var p = PAGES[this.getAttribute('data-ztjm-goto')];
					if (p) safe(function () { location.href = p; });
				});
			}
		});
		safe(function () {
			var i, els = document.querySelectorAll('[data-ztjm-scan]');
			for (i = 0; i < els.length; i++) {
				els[i].addEventListener('click', function (ev) { ev.preventDefault(); scanNow(); });
			}
		});
		safe(function () {
			var i, els = document.querySelectorAll('[data-ztjm-join]');
			for (i = 0; i < els.length; i++) {
				els[i].addEventListener('click', function (ev) { ev.preventDefault(); joinNow(); });
			}
		});
		safe(function () {
			var i, els = document.querySelectorAll('[data-ztjm-confirm]');
			for (i = 0; i < els.length; i++) {
				els[i].addEventListener('click', function (ev) { ev.preventDefault(); confirmNow(); });
			}
		});
	}

	if (document.readyState === 'loading') {
		document.addEventListener('DOMContentLoaded', function () { safe(wire); });
	} else { safe(wire); }
})();
