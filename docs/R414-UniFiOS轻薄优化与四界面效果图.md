# R414 · 参考 UniFiOS / 高热度主题的「薄壳」机理：界面优化 + 四界面效果图

> **口径**：按用户要求，参考 UniFiOS 风格主题（UniWRT Portal、CleanX）与其它高下载量/轻量界面（UnTangled、netui、KuCat、Argon、Aurora、Bootstrap、MaoFan 反例）的**安装、运行、显示逻辑与显示代码**，用来**优化主题仓自己的界面**：更漂亮、更轻薄。**只改主题仓的现行 CSS 与三包后台页**，两固件仓文件零改动；R405「一个模式一个包 / 无切换 / 无配置层」、R408 装即用、R410 唯一后台、R413 零运行期依赖全部不破。机理来源与交叉验证见 `../高下载量主题仓库_安装运行显示机理对照.md`（仓库内副本见本仓 `修改日志.md` R413 补记）。

## 一、学到的机理（不照搬功能，只学接法）

| 参考 | 可借鉴的显示/运行逻辑 | 我们不照搬的 |
|---|---|---|
| UniWRT Portal / CleanX | 纯静态资源由 uhttpd 直出；无 webfont / CDN / telemetry；一次请求批量取多类数据、**仅可见 tab 才刷**、计算在浏览器；极淡视觉层 | `mediaurlbase` 主题注册、`uci-defaults`/`postinst`、standalone 脱离包数据库、Full 版 conntrack 会计与流量地图 |
| UnTangled / netui | 无 daemon、无常驻；`UCI never cached` + focus 重读；路径级 ACL；初始 ~103/180KB gzip | rpcd/ubus 全套控制面、agent、测速、安装器功能（我们只读取数 CGI + 13 段契约） |
| KuCat / Argon / Aurora | 视觉层次、深浅色、构建期 minify/tree-shaking、`.ut` 源码发布避字节码不兼容 | 远程壁纸、背景视频、复杂动画、配置插件耦合（增加首屏与合成成本） |
| Bootstrap 官方 | 兼容基线与最小视觉壳：细边、克制阴影、系统字体栈 | 不是实时仪表盘样本 |
| MaoFan（反例） | /tmp 驻留、低频落盘、降级兜底 | `maofan-collector` 常驻 daemon、STUN 二进制 —— 纯主题不该付这代价 |

一句话：**丝滑来自少做工作**（薄静态壳 + 一次批量真值 + 浏览器侧差分），不是动画更多、不是再挂服务。

## 二、本轮真修的两处

### 1. 现行 CSS 追加「R414 UniFiOS 轻薄层」（约 60 行覆盖，零结构改动）

- **撤掉 R350 两层 1100px / 900px 径向微光** → `body{background:var(--ui-bg);background-image:none}`，纯色底滚动不重绘大面积渐变层，这是可归因的真实减负；
- **细边 + 极淡阴影 + 8px 圆角 + 卡片内距 14→12px + 侧栏项 42→38px + 顶栏 56→52px**，同等信息密度更薄（UniFiOS 式干净灰/白底）；
- **蓝色 accent 细条**（`.uf-side a.is-on` / `.uf-side-btn.is-on` `inset 2px 0 0`）替代整块高亮，选中态更轻；
- **撤掉按钮 hover 的 `translateY(-1px)`**，仅 160ms 颜色过渡，少合成层/位移重绘；
- 顶栏、侧栏、长表、日志、拓扑、仪表盘补 `contain:layout paint`，局部重排隔离；`will-change:auto` 不预建合成层；
- 深浅两套 `--ui-*` 新变量切换，**文字/标签色 `--uf-tx`/`--uf-tx2`/`--uf-label` 一字未动**，≥4.5:1 对比度口径不破；`prefers-reduced-motion` 仍在；**零 `url(`、零 `@import`、零 `backdrop-filter`/`filter:blur`、零新增动画、零新增请求/定时器/常驻/外部字体**。

### 2. 后台顶栏说明条根修（三包 `admin.htm`）

R409/R410 消歧时把两段长 `<p class="uf-note">` 塞进了 `.uf-top-r`（`flex-wrap:wrap`），顶栏固定 52px 后**长文溢出、压住 ZTJM logo** —— 真渲染截图可见顶部那行叠字。本轮把两段原样移入 `<main>` 顶部的 `.uf-notice` 信息条（淡 accent 底 + 细左边线），顶栏只留 logo / 主题开关 / 角色 / 时钟。**文案一字未删**（消歧口径与护栏断言不变），只是归位；纯 CSS 信息条，零 JS、零请求。

## 三、四界面效果图（现行源码真渲染，1440 宽全页）

| 文件 | 内容 |
|---|---|
| `docs/screenshots/R414-AP界面-深色.png` | `ztjm-theme-ap` AP 界面：双频状态 / 仪表盘 / 客户端表 / 网口 / 工具，侧栏只与系统后台互进 |
| `docs/screenshots/R414-WDS主界面-深色.png` | `ztjm-theme-wds-master` WDS 主：本端 .241 / 对端 .242、单个只读模式胶囊 |
| `docs/screenshots/R414-WDS客界面-深色.png` | `ztjm-theme-wds-client` WDS 客：本端 .242 / 对端 .241 |
| `docs/screenshots/R414-系统后台-深色.png` | 唯一仿 UBNT OpenWrt 高级后台：六页签、归属说明条、只读真值 |

由 `scripts/render-r414-screenshots.py` 用**现行页面 + 现行 CSS/JS + 13 段模拟真值**在 Chromium 真渲染全页截图（非手绘非臆造）：四页 `body-bg-image=none`、`pageerror=无`，卡片数 7/8/8/12。图中数值为渲染演示数据，实际界面走 `ztjm-data` 只读取数、取不到显示 `--`。

## 四、不变量核验（第 123 项护栏）

11 文件 / 三包零 DEPENDS / `PKG_ARCH:=all` / 13 段一次 `uci show` 快照 / 唯一 `setInterval(beat,1000)` / `inflight` 闸 / 隐藏页停表 / `sigCache` / 3~60s 链式取数 / `window.focus` 即时重读 / 六页签 `data-tab↔data-pane` / 无内联定时器 / R410 唯一后台 / R411 探测让首屏 —— **逐项断言全过**。真渲染 smoke：`body-bg-image=none`、顶栏 52px、信息条可见且消歧文案在页面可见、六页签 6/6、`setInterval=1`、无 JS 报错。

## 五、边界如实

- 本轮是**显示层 + 一处页面归位**优化，未动取数 CGI、JS 运行链、Makefile、包结构、发布链；两固件仓文件零改动，挂起的 R412（精简优化/有线无线/桥接/满速）不扩大、不追加固件仓改造单。
- 参考项目 GitHub 网页直读被安全策略拦截，机理来自可核实的一手 README / 官方 Wiki / 论坛原帖与对照报告；未逐行审计对方前端源码，不声称对方具体 DOM diff 实现。
- 真机复刷未跑；「更轻薄」的可归因点是纯色底、细边、少合成层、`contain` 隔离与说明条归位，不是新增框架或削减固件功能。
