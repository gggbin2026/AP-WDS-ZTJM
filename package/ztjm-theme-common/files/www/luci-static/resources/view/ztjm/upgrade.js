'use strict';
'require view';

/* R437 · 真系统后台 → LuCI 原生「备份 / 升级固件」页的唯一菜单落点。
   固件仓持续编译的 sysupgrade 固件走这里刷入；本视图只做一次重定向，
   不渲染独立面板、不注册接口、不放按钮、不写 uci、不启服务、零请求/定时器。
   主题是编译期解包进 files/ 的形态（非 opkg/apk 注册包），不触发 Attended Sysupgrade
   的 "Impossible package selection"；保留配置升级由 lib/upgrade/keep.d/ztjm 带回来。 */
location.replace('/cgi-bin/luci/admin/system/flash');

return view.extend({
  render: function() {
    return E('p', { 'class': 'ztjm-upgrade-back' }, _('正在打开系统更新…'));
  }
});
