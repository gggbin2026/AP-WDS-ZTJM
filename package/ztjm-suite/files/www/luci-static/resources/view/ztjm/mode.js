'use strict';
'require view';

/* R436 · 真系统后台 → 仿 UBNT 模式界面的唯一菜单落点。
   只做一次重定向回根入口 CGI（按 /etc/ztjm/role 真值分流 ap.htm / wds.htm），
   不渲染独立静态面板、不注册接口、不放按钮、不写 uci、不启服务、零请求/定时器。
   LuCI 菜单项由 usr/share/luci/menu.d/ztjm-mode-link.json 的 view 动作挂进 admin 树，
   继承真后台同一套 sysauth；5.4 Lua 与 6.18 ucode 两线同款。 */
location.replace('/cgi-bin/ztjm-entry');

return view.extend({
  render: function() {
    return E('p', { 'class': 'ztjm-mode-back' }, _('正在返回仿 UBNT 模式界面…'));
  }
});
