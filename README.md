# AP-WDS-ZTJM 主题 Feed

## 界面预览（按「满屏 · 自适应 · 不缩放」原则出图）

三张界面图对应本仓库的三套界面，均为 16:9 满屏概念稿：内容铺满画幅、按钮自适应换行、无整体缩放、UBNT 深蓝皮。

### AP 接入点界面

![AP 接入点界面 · 满屏自适应主题预览](docs/预览图/主题预览-AP界面.png)

### WDS 网桥界面

![WDS 网桥界面 · 对端信息五项齐备](docs/预览图/主题预览-WDS界面.png)

「对端信息」卡逐行给出 **对端 MAC · 对端 IP（邻居表）· 距离（RSSI 模型估算）· 信号 RSSI / 均值 · TX / RX 协商速率**，下方「已关联终端」表按 MAC / IP / RSSI / 速率 / 距离列展开。

### 高级后台界面

![高级后台 · 满屏自适应不缩放](docs/预览图/主题预览-高级后台.png)

页签可自动换行、表单输入框铺满所在列、底部按钮完整显示且窄屏自动占满整行，不靠缩放适配。

> 原则细则、5.4/6.18 逐项核查结论、修复项与验收清单见 [docs/满屏自适应不缩放-原则与清单.md](docs/满屏自适应不缩放-原则与清单.md)。以后改主题界面一律按该原则弄。
> 以上为概念效果图，界面文字由生成渲染，不代表实机截图；真机观感以装包后实测为准。

---

两件事，分开说清楚：

1. **编译固件时填仓库地址** → 主题被拉进固件 → 刷机打开 LuCI 就是 ZTJM 界面。
2. **已装系统里点「检查主题更新」**（或开启每半月自动）→ 拉到最新的 `.apk` / `.ipk` 换掉主题界面，不用反复装、不用重启、不用重刷固件。

---

## 一、编译固件：填地址，刷机自带主题

进编译目录：

```sh
echo 'src-git ztjm https://github.com/gggbin2026/AP-WDS-ZTJM.git' >> feeds.conf.default
./scripts/feeds update ztjm          # 每次编译都跑，拉默认分支最新提交
./scripts/feeds install -a -p ztjm
make defconfig                       # 主题 Makefile 里 DEFAULT:=y，自动被选中
make -j$(nproc) V=s
```

关键点：

- `src-git` 是浅克隆（depth 1），`feeds update` 每次重新拉最新提交，**编译出的固件不会是老版本**。
- 主题包带 `DEFAULT:=y`，`make defconfig` 自动勾上，不用进 `menuconfig` 手选。想确认就看 `LuCI → Themes`。
- `root/etc/uci-defaults/30_luci-theme-ap-wds-ztjm` 首次开机把 `luci.main.mediaurlbase` 设为 `/luci-static/ztjm`，所以**刷完机直接就是 ZTJM 界面**，不用去「系统 → 语言和界面」再切一次。
- 产物格式不用管：24.10/5.4 的 SDK 自动出 `.ipk`，25.12/6.18 的 SDK 自动出 `.apk`，共用同一份 Makefile。

## 二、已装系统：点一下更新 / 每半月自动，免重启

### 点一下（按需）

**LuCI 页面**：`系统 → 自定义命令 → 检查主题更新`，点运行，页面直接显示检查结果和输出。这个按钮由 `ztjm-autoupdate` 包通过 UCI `config command` 注册，借的是 LuCI 官方 `luci-app-commands` 入口（24.10 / 25.12 都有）。编译时把 `luci-app-commands` 一起勾上即可。

**SSH 等价命令**（没装 `luci-app-commands` 时用）：

```sh
/usr/bin/ztjm-autoupdate --now     # 检查并更新，输出可读结果
/usr/bin/ztjm-autoupdate --force   # 忽略版本比对，强制重装最新版
```

日志在 `/tmp/ztjm-autoupdate.log`。

### 每半月自动

默认就开着：每月 **1 日、16 日 04:17** 自动检查一次。改周期用 UCI：

```sh
uci set ztjm.autoupdate.interval='halfmonth'   # halfmonth / monthly / weekly / off
uci set ztjm.autoupdate.enabled='1'            # 0 = 关掉自动，手动按钮仍可用
uci commit ztjm
/etc/init.d/ztjm-autoupdate restart
```

### 为什么不用重启

主题本体是纯静态 CSS（`cascade.css`）+ 一个一次性 uci-defaults 脚本，没有常驻服务、没有内核模块。更新脚本做的事：

1. 查 GitHub 最新 Release，按 `apk` / `opkg` 挑对应格式附件；
2. 版本比对，已是最新就直接退出，不重复下载；
3. `apk add --allow-untrusted --force-reinstall` 或 `opkg install --force-reinstall` 覆盖静态资源；
4. 只清 `/tmp/luci-modulecache/*`、`/tmp/luci-indexcache*`，必要时 `luci-reload`，**不 reboot、不重启网络服务**；
5. 提示浏览器 Ctrl+F5 强制刷新一次（手机换个标签重开），因为旧 CSS 可能在浏览器缓存里。

> 唯一需要「刷」的动作是浏览器强刷，设备本身完全不用重启。

## 三、你怎么发新版，闭环才转起来

```
改主题源码 / 改根 VERSION → 推 main
   ↓ release.yml 自动同步 Makefile 版本号 + 打 tag + 出 ipk/apk 挂 Release
   ↓ sync.yml 每 6 小时巡检兜底（漏 tag 就补）
   ↓ 已装设备点「检查主题更新」或等半月巡检
   ↓ 拉到新附件，就地替换主题界面
   ↓ 下次编译固件 feeds update 也自动带上新版
```

改版本号只需动根目录 `VERSION`，不用手改 Makefile、不用手动打包。

## 四、包里有什么

```
package/
├── luci-theme-ap-wds-ztjm/       # 主题本体（DEFAULT:=y，纯静态）
│   ├── Makefile
│   └── files/
│       ├── www/luci-static/ztjm/cascade.css
│       └── root/etc/uci-defaults/30_luci-theme-ap-wds-ztjm
└── ztjm-autoupdate/              # 点一下 / 半月自动 / 免重启
    ├── Makefile
    └── files/
        ├── usr/bin/ztjm-autoupdate
        ├── root/etc/init.d/ztjm-autoupdate
        └── root/etc/uci-defaults/30_ztjm-autoupdate   # 注册 LuCI 按钮
scripts/build-packages.sh          # 本地出包（不用 SDK）
.github/workflows/release.yml      # 双格式发版
.github/workflows/sync.yml         # 版本一致性巡检
```

UCI 可覆盖仓库地址：`uci set ztjm.autoupdate.repo='你的账号/你的仓库'`。

## 五、两个注意点

- Release 包**未签名**，apk 侧安装要 `--allow-untrusted`（脚本已带）。要正式签名就把私钥放 CI Secrets 并在 `mkpkg` 加 `--sign-key`。
- 用 `apk add <文件路径>` 装过之后，包名会被钉进 `/etc/apk/world`，`apk upgrade` 会静默失效；执行一次 `apk add luci-theme-ap-wds-ztjm`（不带路径）解除。自动更新脚本用 `--force-reinstall` 走文件路径，不受影响。

## 六、不编译，直接装现成包（已出好 4 个）

按格式选一对，先主题后更新器：

```sh
# 24.10 / opkg
opkg install /tmp/luci-theme-ap-wds-ztjm_1.0.0-1_all.ipk
opkg install /tmp/ztjm-autoupdate_1.0.0-1_all.ipk

# 25.12 / apk
apk add --allow-untrusted /tmp/luci-theme-ap-wds-ztjm-1.0.0-r1.apk
apk add --allow-untrusted /tmp/ztjm-autoupdate-1.0.0-r1.apk
```

装完就有主题界面 +「检查主题更新」按钮 + 每半月自动。想看到按钮，固件里还要有 `luci-app-commands`（官方包，编译 menuconfig 勾一下即可）。

本地想自己出包：`./scripts/build-packages.sh all`（apk 分支需 apk-tools 3 的 `apk mkpkg`）。


## 界面预览补充与 R162 配置清单（2026-12-15）

上面三张预览图已按《满屏 · 自适应 · 不缩放》原则重出（16:9 满屏、按钮 ≥42px、深色 UBNT、
无 scale/zoom）。本轮新配置清单见仓库根 `配置清单.md`（唯一现行清单），原则细节见
`docs/满屏自适应不缩放-原则与清单.md`。

- **搜索结果小窗已修**：`R162-SCAN-FULLSCREEN` 段让结果区跨满整行、12 条一次铺开可选；
- **WDS 客户端自动 .242**：界面角色联动管理 IP，固件侧 `vs010-apply-config` 消费保存文件并同步运行态；
- **固件编译自动拉本仓库**：5.4 固件 workflow 的 `Pull AP-WDS-ZTJM theme (5.4 kernel · live)`
  编译期浅克隆本仓库，只取 `主题包源码-5.4/resources/` 装进固件树，刷机即最新界面。

## 七、来源与声明（打包自检锚点，请勿删除）

本主题包**来源：网络参考**，参考对象为 **UBNT 界面** 与 **猫主题 1.3**（MaoFan 猫点饭主题，`huladabang/luci-theme-maofan`）的公开介绍与实机截图信息项组织思路；5.4 口径静态资源逐字节取自 5.4 老仓 `gggbin2026/OPNWRT5.4-WDS-AP-RAX3000Q-VS010`。

本仓库**仅供研究**与个人学习、自己编译固件使用，**不得用于商业活动**，**无侵权意思表示**；其他人**下载后请及时删除**。完整声明见 `DISCLAIMER.md`，致谢与「不借鉴」栏见 `CREDITS.md`，逐项对账见 `docs/猫主题1.3-实机截图信息项对账.md`。

口径留痕：曾把「猫主题」误判为 KuCat 酷猫主题，属**历史误判**，已作废并更正为 MaoFan；另设**截图口径防误导**——截图来自另一台设备，其中的机型、网段、速率、温度、核数、运行时间与连接数上限只作示例，不是本仓真值；白底卡片、浅绿胶囊、橙青配色一律不借，本仓保持 UBNT 深蓝。

致谢链接：UBNT 界面风格参考 https://www.ui.com/ ；猫主题 1.3 / MaoFan 猫点饭 https://github.com/huladabang/luci-theme-maofan ；5.4 老仓 https://github.com/gggbin2026/OPNWRT5.4-WDS-AP-RAX3000Q-VS010

---

参考：OpenWrt Feeds https://openwrt.org/zh/docs/guide-developer/feeds ；LuCI 主题注册 https://openwrt.org/zh-cn/doc/howto/themes ；luci-app-commands UCI 写法 https://forum.openwrt.org/t/luci-app-commands-configuration-file/149644
