-- ZTJM 三界面 LuCI 入口。旧 entry() 签名，5.4/6.18 需 luci-compat。
module("luci.controller.ztjm", package.seeall)

function index()
	if not nixio.fs.access("/www/ztjm/index.html") then return end

	entry({"admin", "ztjm"},            firstchild(),       "ZTJM 无线网桥", 60).dependent = false
	entry({"admin", "ztjm", "ap"},      template("ztjm_ap"),   "AP 界面",  1)
	entry({"admin", "ztjm", "wds"},     template("ztjm_wds"),  "WDS 界面", 2)
	entry({"admin", "ztjm", "backend"}, alias("admin"),        "后台界面", 3)
	entry({"admin", "ztjm", "about"},   template("ztjm_about"),"关于",     9)
end
