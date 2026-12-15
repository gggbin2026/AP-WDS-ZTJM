# R160 · VS010 三界面独立主题包（`luci-theme-vs010-ubnt`）

**一句话**：以后改界面只编这一个包、装到已刷好的系统里，不用再跑 1 小时的固件编译。

## 1. 这个包里装了什么

| 界面 | 落盘文件 | 独立性 |
|---|---|---|
| ① AP 接入点界面 | `/www/vs010-ap.html` | 发射模式恒「接入点AP」、AP 品牌、双频；不含任何 WDS 文案 |
| ② WDS 网桥界面 | `/www/vs010-wds.html` | 发射模式由端点按 role 给「WDS主 / 客户端」、WDS Z 品牌、5G 单 VAP；不含 AP 文案 |
| ③ 高级后台 | `/www/luci-static/vs010-ubnt/` + `/usr/lib/lua/luci/view/themes/vs010-ubnt/` | LuCI 主题（header/footer/sysauth/cascade.css），同款 UBNT 皮 |

配套：`/www/index.html` 门户（按 `/etc/vs010/profile` 跳转，读不到给两个手动入口，绝不猜）、
`/www/vs010-setup.html` 全功能设置台、`/www/cgi-bin/vs010-nwrt-state` 真值端点、
LuCI 控制器、`admin_vs010/` 视图 + `setup.ap.htm` / `setup.wds.htm` 双模板（安装期按 profile 选一份）。

**互进**：每套页面都有「🔧 高级后台」→ `/cgi-bin/luci/`；高级后台 footer 有
「↩ 返回运行界面」→ `/index.html`；三套同款色板，改一处三处一起变。

## 2. 编译（只编包，不编固件）

```sh
# 把 build.sh 和这个目录放在本机，给一个 OpenWrt SDK 或已 defconfig 的构建树
sh build.sh ~/openwrt-sdk-ipq50xx
# 等价手工版：
cp -a luci-theme-vs010-ubnt <SDK>/package/
cd <SDK> && make package/luci-theme-vs010-ubnt/compile V=s
```

产物在 `bin/packages/.../luci-theme-vs010-ubnt_R160-1_all.ipk`（OpenWrt main / 6.18 线为 `.apk`）。

## 3. 安装到系统（几分钟，不用刷机）

```sh
# 5.4 线（opkg）
scp luci-theme-vs010-ubnt_*.ipk root@172.10.10.241:/tmp/
ssh root@172.10.10.241 'opkg install --force-reinstall /tmp/luci-theme-vs010-ubnt_*.ipk'
# 6.18 / main 线（apk）
ssh root@172.10.10.241 'apk add --allow-untrusted /tmp/luci-theme-vs010-ubnt_*.apk'
```

安装钩子会自动：`uci set luci.main.mediaurlbase=/luci-static/vs010-ubnt`、清 LuCI 缓存、
按 profile 把 `setup.ap.htm` 或 `setup.wds.htm` 落成 `setup.htm`。
**不写** `/etc/config/network|wireless`、**不 reload 网络、不重启 wifi、不改 /etc/vs010/**。
浏览器强刷一次（Ctrl+F5）即可看到新皮；若后台还是旧皮，SSH 执行
`sh /etc/uci-defaults/99-vs010-ubnt-theme`。

## 4. 改哪里（详见 `CHANGE-UI.md`）

| 想改 | 改这个文件 |
|---|---|
| 三套界面的颜色 / 主色 / 卡片 / 边框 | `files/www/luci-static/vs010-ubnt/css/vs010-theme.css`（**唯一改色入口**） |
| AP 页文案 / 布局 / 状态格 | `files/www/vs010-ap.html` |
| WDS 页文案 / 布局 / 状态格 | `files/www/vs010-wds.html` |
| 高级后台皮 | `files/www/luci-static/vs010-ubnt/css/cascade.css`（`ubnt-dark.css` 原文留档） |
| 后台概览 / 状态 / 常用设置页 | `files/usr/lib/lua/luci/view/admin_vs010/*.htm` |
| 门户跳转 / 三界面入口 | `files/www/index.html` |

改完 → `sh build.sh <SDK>` → 装包 → 强刷。**全程不碰固件源码、不跑 Run workflow。**

## 5. 如实边界

- 本包是**界面层**：SSID 出厂值、发射功率、开机链、模式真源 `/etc/vs010/profile`、
  BDF/ART、238 个系统包仍由固件决定，主题包只读不写。
- 主题名口径固定 `/luci-static/vs010-ubnt`；装完后不要再在 LuCI 里手动改主题下拉，
  否则会指到不存在的目录（R158 修过的白屏根因）。
- `setup.ap.htm` / `setup.wds.htm` 是两套独立模板，安装钩子按 profile 选一份复制；
  **不**在一页里 if/else 混显两套。
- `5.4 线用 opkg / .ipk`、`main(6.18) 线用 apk / .apk`：Makefile 两边通用，但
  `.apk` 不执行 `postinst`，所以关键动作同时放在 `/etc/uci-defaults/` 兜底；
  6.18 线未做实机安装验证，先在 5.4 线用通再迁。
- 面板数值全部来自 `/cgi-bin/vs010-nwrt-state` 真值，主题包不伪造端口/流量/SSID。
