-- 在 LuCI 系统菜单中挂入 ZTJM 三个界面入口（不改 LuCI 源码）
local dsp = require "luci.dispatcher"
local has = pcall(require, "luci.model.uci")
dsp.append_node(dsp.node("admin", "system"), {
	ztjm = {"500", "ZTJM 无线网桥", function()
		local r = {}
		r.ap  = {"100", "AP 接入点界面",  "ztjm/ap"}
		r.wds = {"200", "WDS 网桥界面",   "ztjm/wds"}
		r.bk  = {"300", "后台界面",       "ztjm/backend"}
		return r
	end}
})
