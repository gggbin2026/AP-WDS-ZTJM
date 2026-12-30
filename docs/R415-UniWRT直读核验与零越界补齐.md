# R415 · UniWRT Portal 直读核验与零越界补齐

> **口径**：用户直接给出 `https://github.com/ox1d3x3/uniwrt-luci` 的 README 全文（一手资料），要求据此核验并修复优化主题仓。GitHub 网页与 raw 文件在本环境仍被安全策略/直读限制拦截，本轮**唯一新增一手证据就是这份 README 全文**；不臆测对方源码行，凡未取得文件树/Makefile/模板源码的地方一律标「README 声称」。参考的是**接法与机理**，不是改造两固件仓所有东西；R405 架构、R408 装即用、R410 唯一后台、R413 零依赖、R414 薄壳全部不破。

## 一、逐条核验表（UniWRT 机理 → 我们现行实现 → 结论）

| UniWRT README 事实（一手） | 我们现行实现 | 结论 |
|---|---|---|
| "controller-style theme for the OpenWrt LuCI web interface"；仍是 LuCI ucode 主题（header.ut/footer.ut/sysauth.ut、`luci-static/*`、`mediaurlbase`） | 我们是**独立静态界面包**（`/www/luci-static/ztjm/*.htm` + 只读取数 CGI），不注册 `mediaurlbase` | **不照搬**：R405 起是三模式独立界面，不是 LuCI 外壳皮；配置归固件仓 |
| "one small package, zero external requests"；"no web fonts, CDNs, analytics or update checks" | 每模式 11 文件 ≈230KB；CSS 零 `url(`/`@import`；页面/JS 零外部 URL（仅 SVG 命名空间常量）；favicon 内联 data URI；全部请求是 `/cgi-bin/...`、`/ubus`、相对 base | **同款**，本轮补硬护栏（第四节） |
| "every figure on the dashboard comes from your device over ubus" | `ztjm-data` 只读 CGI 出 13 段本机真值：一次 `uci show` 快照 + 接口快照、3s 缓存 + 并发锁；前端 `data-k` 落点、缺能力 `null → --` | **同款「只报设备真值」，不照搬 ubus/rpcd ACL**：引 ubus 会新增 rpcd 依赖与 ACL 面，越 R405 边界 |
| "light, dark and auto modes"；"theme toggle ... remembered per browser and take precedence over the defaults" | head 脚本 `localStorage('ztjm-theme')` 优先、`prefers-color-scheme` 兜底、`try/catch` 不抛错；`wireTheme` 切 `data-theme` 同步 `theme-color`，不重建 DOM | **同款**，本轮补真渲染正反两形态断言 |
| "Assets are versioned per release, so this should only be needed once"（安装/更新后一次硬刷新） | `release.yml` R316 编译副本把全部 `.htm/.ut` 的 `?v=` 改写为自动版本 V；仓内基线 `?v=1.0.1` 不动 | **机制已在，缺契约与提示**：本轮升为硬实桩护栏 + 安装器补一次硬刷新提示 |
| 两种安装都装 exactly same files；standalone 为 Attended Sysupgrade 兼容，`/lib/upgrade/keep.d/uniwrt-standalone`，archive 从同一 .ipk 切出、byte-identical | 我们**只走包安装**（opkg/apk 注册），固件仓把包编进固件 + 普通系统装包；不做 standalone、不写 keep.d | **不照搬**：我们的场景包数据库归属正确；standalone 脱离包数据库会破坏固件仓按模式拉包与升级链 |
| 包安装用 `--allow-untrusted`（GitHub 非签名 feed）；SHA256SUMS 校验 | R408 安装器：URL 装包取 `.sha256` 校验、apk 预置信任锚则零参数、仅未原生签名时显式降级一次并如实打印 | **同款语义**，不照搬 standalone 迁移 |
| `System → UniWRT Theme` 配置页 + `/etc/config/uniwrt`；"Invalid values are ignored and default used"；Network Map 设备名存 `config host` | 我们**无配置层**（R405）：不写 `/etc/config`、不注册 LuCI 菜单页；取数缺能力 → `null → --`，`localStorage` 不可用不抛错 | **不照搬配置层**；**同款降级语义** |
| 安装器可诊断："checks the package database to confirm it is really gone"；CI 有 static QA gate、`tests/test-apply.sh` 用路由器自带 BusyBox/uci/apk 实桩 | 我们 `local-check.sh` + 90+ 护栏已大量用假 opkg/apk/uci 实桩；安装器原来只有"装后自检" | **本轮补齐 `--status` 只读诊断**（第三节） |
| 固件升级/Attended Sysupgrade/主题丢失/菜单缓存清理等排障段 | 固件升级与 sysupgrade 归两个固件仓；我们不注册 LuCI 菜单、无 `mediaurlbase` 主题可丢 | **归固件仓，不照搬、不在本轮扩大** |

## 二、本轮三处零越界补齐

### 1. 版本化资源从「隐式机制」升为硬实桩护栏
`release.yml` 的 sed 改写段（R316）本来就在，但如果哪天正则失配或页面引用改形，装完会吃到旧 CSS 缓存、表现成"装完了还是旧界面"。第 124 项护栏造**假 SDK 树真跑同款 sed**：`?v=` 全等发布版本 V、`Makefile` 的 `PKG_VERSION` 同步改写、仓内 7 页基线 `?v=1.0.1` 不动。这就是 UniWRT "versioned per release, hard refresh only once" 的契约化。

### 2. 安装器 `--status` / `--dry-run` 只读诊断
UniWRT 靠"查包数据库确认"和 static checks 让排障可观测。我们新增一段**在任何写入之前 `exit 0`** 的只读诊断，一次打印：包管理器（apk/opkg）、OpenWrt 版本、已装模式包（只读 `opkg list-installed` / `apk info`）、11 文件 + 2 CGI 可执行、13 段取数 CGI 状态、根入口 302、静态资源版本戳、`uhttpd.main.index_page`。实桩验证 rc=0、关键字段全出、指定工作目录**未被创建**（零副作用）。`--dry-run` 同义；**不做 `--rollback`**——现行三模式包无配置层、无主题切换，回滚即装回另一模式包（一次只装一个）。

### 3. 装完一次硬刷新提示
安装器「装完必读」补 `Ctrl+Shift+R` / `Cmd+Shift+R` 一次硬刷新，并写明"静态资源 `?v=` 跟随发布版本，只需一次，不是每次都要"——与 UniWRT 完全同款，解决"装完显示旧样式"的最后一环。零请求、零定时器、零服务。

## 三、显示逻辑硬断言（用户要的"显示代码逐行核验"，在可读范围内）

- **主题记忆优先**：真渲染两形态 —— `localStorage=light` + 系统 dark → `light`；`localStorage=dark` + 系统 light → `dark`；证明浏览器记忆压过系统偏好。
- **零外部请求**：扫描 7 页 + CSS + JS，除 `http://www.w3.org/2000/svg`（SVG 命名空间常量、非请求）外无任何 `http(s)://`；CSS 零 `url(`/`@import`；JS 的 `fetch`/`x.open` 目标全是本机 `/cgi-bin`、`/ubus` 或相对 `base`。
- **不变量**：三包零 DEPENDS、`PKG_ARCH:=all`、唯一 `setInterval(beat,1000)`、`inflight`、`sigCache`、`focus` 重读、13 段 `data-k` 契约全在位。

## 四、已知能力缺口（如实记录，不在本轮扩大）

共享 JS 仍保留合包时代的 `/cgi-bin/ztjm-role`（kick/speed/ping/passwd/cfg*/reboot/timesync）与 `/ubus` 调用；主题包不装这些端点，点了会 404。R412 已把"随包自动起 iperf3 -s"过期文案清掉并写明"需固件仓提供测速能力：iperf3 与 ubus/CGI 测速端点"。**调用逻辑本轮零改动**，避免把"参考 UniWRT 接法"扩大成改造固件仓或重写工具链。

## 五、边界如实

- 一手证据只有用户贴回的 README 全文；`Makefile`、`header.ut/footer.ut`、`htdocs/luci-static/uniwrt` 文件树、65KB CSS/11KB JS 源码、CI 脚本均**未直读**，报告里凡涉及对方源码行的结论仍沿用上一版对照报告的「README 声称/无法直读核验」标注，不升级为"逐行审计"。
- 本轮只改**安装器（Release 资产，不进装机包）**与护栏/文档/消歧，**装机包 11 文件、CSS/JS、页面、Makefile、发布链零改动**；两固件仓文件零改动。
- 真机复刷未跑；`--status` 与版本化资源、主题记忆、零外部请求均为本环境实桩/真渲染验收。
