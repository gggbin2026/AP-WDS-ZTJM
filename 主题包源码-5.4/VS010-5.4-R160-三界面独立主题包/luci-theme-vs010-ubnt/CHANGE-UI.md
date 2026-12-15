# R160 · 改界面速查（只编主题包）

## 三套界面文件（各自单独，互不嵌入）

```
files/www/vs010-ap.html                     ← AP 接入点界面（接入点AP / AP 品牌 / 双频）
files/www/vs010-wds.html                    ← WDS 网桥界面（WDS主·客户端 / WDS Z / 5G 单 VAP）
files/usr/lib/lua/luci/view/themes/vs010-ubnt/  ← 高级后台模板（header/footer/sysauth）
files/www/luci-static/vs010-ubnt/css/      ← 后台皮 + 唯一色板变量
```

## 改色只改一处

`files/www/luci-static/vs010-ubnt/css/vs010-theme.css` 顶部 `html:root{...}` 的
`--vs010-*` 变量区：`--vs010-brand` 主色、`--vs010-nav` 侧栏、`--vs010-card` 卡片、
`--vs010-bg` 底、`--vs010-line` 边框、`--vs010-ok/warn/bad` 语义色。
三套界面都从这里取色；`cascade.css` 首条 `@import url("vs010-theme.css")`，
`html:root` 特异性高于 argon 原版 `:root`，改了一定生效。

🔴 红线：只改颜色/背景/边框/圆角/阴影/字体；不要写 `display/visibility/position/
width/height/float/overflow` 到既有元素（会破坏 argon 响应式，R156 已踩过）。

## 常见改法

| 需求 | 动作 |
|---|---|
| 换个主色 | 改 `--vs010-brand`，重编装包 |
| 改 AP 页标题 / 状态格 | 改 `vs010-ap.html` 的 `<h1>` 与 `AP_ROWS`（组装脚本里对应 `mode_rows`） |
| 改 WDS 页发射模式文案 | 端点 `files/www/cgi-bin/vs010-nwrt-state` 的 `o emit_mode`，页面只显示不猜 |
| 后台去白 / 深色页签 | 改 `css/cascade.css` 末段「R156/R157 归一」或 `ubnt-dark.css` 留档段 |
| 加一个界面页签 | 在对应独立页里加，别往另一套页里塞 |
| 改「常用设置」页 | `admin_vs010/setup.ap.htm` / `setup.wds.htm`（各自单独），装包时钩子按 profile 落 `setup.htm` |

## 三步走

```sh
# ① 改文件
# ② 只编包
sh build.sh <SDK>
# ③ 装机（不用刷机、不用重编固件）
opkg install --force-reinstall /tmp/luci-theme-vs010-ubnt_*.ipk
```

验证：`sh tools/check-theme.py`（离线，检查三界面分离、色板唯一、互进链接、
无死链、钩子不写网络配置、校验和自洽）。
