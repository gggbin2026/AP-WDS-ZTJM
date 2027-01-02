-- R434：仿 UBNT 主题界面（ap / wds）挂 LuCI 菜单（只读展示）；
--   不再注册 admin 独立静态面板，系统后台统一走 /cgi-bin/luci/ 真 LuCI。
module("luci.controller.ztjm", package.seeall)
function index()
	local page = node("ztjm")
	page.target = firstchild(); page.title = "ZTJM"; page.order = 90
	entry({"ztjm", "ap"}, template("ztjm/ap"),    "AP 接入点", 10)
	entry({"ztjm", "wds"}, template("ztjm/wds"),  "WDS 网桥",  20)
end
