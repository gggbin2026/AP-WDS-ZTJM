# R428 · 5.4 内核 AP（RAX3000Q）网口只剩 1 个：定案、主题仓兼容、固件仓真值源要求

> 输入：用户实机口述（无截图）——5.4 内核 AP 模式、RAX3000Q 刷机后，AP 界面有线网卡**只显示一个网口（看着像插网线那个）**，其余 3 个口不显示。
> 本轮：**主题仓改 1 个装机文件**（`ztjm-data` 只读取数 CGI 的 ports 段），出意见单、护栏与消歧；两固件仓零改动。

## 一、先排除两层，再定根因

**① 不是前端过滤。** `ztjm.js` 的 `fillPortCards(d)` 直接 `rows = network.ports || []`，`rows.forEach` 逐行建 `.port-card`，**没有任何 `operstate==='up'` 过滤**；`sig = sigOf(rows)` 是整行真值签名，插拔变化照常重绘。空数组才渲染 `.port-empty` 显示 `--`。所以「3 个未插线的口不显示」只能是 `network.ports` 里本来就只有 1 行。

**② 不是 R416 网口图标 bug。** R416 做的是**两态内联 SVG**（up 绿：水晶头插入 + 网线引出；down 灰：空网口座），两态都出卡片、都画图标；护栏第 126 项真渲染三模式 4 卡 / 3 up 1 down 全过。它影响「图标长什么样」，不影响「出几张卡」。

**③ 真根因在取数口径与 5.4 QSDK 形态不匹配。** 现行 CGI 的 `port_list()` 首选 `/sys/class/net/br-lan/brif/*`，并注释「DSA 下正好是 lan1..lan4」——这套对 **6.18 DSA** 成立。而 **5.4 QSDK 11.5（qca-ssdk / ess-switch）** 的桥成员只有 `eth1` 一条 CPU conduit：用户此前贴回的 5.4 TTL 日志里 `ip a` 只有 `eth0`/`eth1`/`wlan0`/`wlan1`/`br-lan`，`br-lan: port 1(eth1)`，dmesg 是 `ssdk_dt_get_switch_node: ess-switch DT exist!`、`ssdk_switch_register ... Chip version 0x1302` —— **四个用户口在交换芯片内部，不暴露独立 netdev**。于是 `brif` 只有 `eth1` → `PL` 只有一行 → `network.ports` 只有 1 行 → 页面只有 1 张卡。`eth1` 恒 `up`（插网线那个口的感觉由此而来），另外三个口在 sysfs 里根本不存在，不可能被显示出来。

**结论：主题仓 CGI 的"只认 brif 成员"对 6.18 DSA 正确，对 5.4 QSDK 不完整；不是固件把口弄丢了，也不是主题包把口过滤了。**

## 二、主题仓这轮修了什么（不越界、不编造）

`package/ztjm-theme-common/files/www/cgi-bin/ztjm-data` 的 ports 段新增 **`switch_ports_rows()` 只读兼容真值源**：

- 仅当 **桥成员 ≤1 且首个成员是 `eth*` conduit / 为空**（即 5.4 QSDK 单 netdev 形态）时启用；6.18 DSA 的 `lan1..lan4` 形态**完全不走这个分支**，即使误放了状态文件也不覆盖 brif 真值（护栏桩 C 实证）。
- 只读 `/etc/ztjm/switch-ports.status`（由固件仓按机型真值固化并刷新），每行 `name|operstate|speed_mbps|mac`：
  - `name` 限 `[A-Za-z0-9_.@-]` 字符集，非法行跳过；
  - `operstate` 只接受 `up`/`down`，其余归 `unknown` → 页面 `--`；
  - `speed_mbps` 非正整数（含 `-1`/0）一律 `null` → 页面 `--`，绝不渲染 `-1M 全双工`；
  - `mac` 只留十六进制与冒号；**最多 8 行**（防溢出，不补假口）。
- **无该真值源时保持原口径**：如实只报 `eth1` 那 1 个口，不按机型常量补 3 个假卡、不猜 `lan1..4`、不编造 link 状态。
- 取数链内不新增请求/定时器/常驻/服务；只有文件存在时多一次 `awk` 只读解析；`uci set`/`wifi reload`/写配置一个字没有。三包装机 **仍 11 文件**、零 `DEPENDS`、13 段契约与 37 个 `data-k` 全不破。

**真桩四形态**（假 sysfs + 假状态文件真跑 ports 段）：

| 形态 | 输出 |
|---|---|
| A 5.4 QSDK 单 eth1 + 状态文件 4 行 | 4 口：`lan1/up/1000`、`lan2~4/down/null`，与真值逐字一致 |
| B 5.4 同形态、无状态文件 | 1 口 `eth1/1000/up`，**不补假口** |
| C 6.18 DSA `lan1..4` + 误放状态文件 | 仍走 brif 真值，状态文件不覆盖 |
| D 状态文件含非法名/负 speed/未知 operstate/超 8 行 | 非法行跳过、speed 归 null、operstate 归 unknown、封顶 8 行 |

修好后 AP 页会按状态文件出 **4 张卡**，配合 R416 两态 SVG：插线的 1 张绿插头、未插的 3 张灰空座；`ztjm-data` 每 5s 拉一次，状态文件一刷新，卡片签名变化即重绘。

## 三、固件仓要做的一件事（根修，主题仓不代写配置）

主题仓**不能**凭机型常量补口，所以「5.4 上真正显示 4 个网口」需要固件仓提供可枚举的物理口真值：

1. **编译期按机型真值固化 `/etc/ztjm/switch-ports.status`**：三机型（vs010 / rax3000q / mr3000d-ci）各 4 个用户口，端口名用本仓真实命名（如 `lan1..lan4`），先给出端口清单与初始 `operstate=down`、`speed_mbps=-1`。
2. **让状态是真值而非写死**：用 QSDK 已有能力（`ssdk_sh` 读 port link/speed/duplex，或 `swconfig dev <dev> show` 的 `link: port:N link:up speed:1000baseT`）在开机与链路热插拔时刷新该文件；hotplug/脚本**全在固件仓**，主题仓只读、不注册服务、不写 `/etc/config`、不碰 netifd。
3. **别裁** `swconfig`（5.4 `.config.vs010` 实证 `CONFIG_PACKAGE_swconfig=y`）与 `kmod-qca-ssdk-nohnat`；若 `swconfig list` 在 QSDK 上无 dev，就走 `ssdk_sh` 或板级端口状态真值，不要改成往主题包里塞机型常量。
4. **验收**：`cat /etc/ztjm/switch-ports.status` 四行齐；插线后对应行变 `up` + 真速率；AP 页 4 卡（1 绿 3 灰）、`data-k` 与 13 段不变；拔线后 5s 内回灰。

## 四、请实机贴回这串做最终定案（下一轮可精确对齐）

```sh
ls /sys/class/net/
ls /sys/class/net/br-lan/brif/
brctl show
command -v swconfig; command -v ssdk_sh
swconfig list
swconfig dev switch0 show 2>/dev/null | head -80
cat /etc/ztjm/switch-ports.status 2>/dev/null
```

重点看：`brif` 是不是只有 `eth1`、`swconfig list` 有没有 dev、`ssdk_sh` 在不在。贴回后可按 **真实端口编号与命名** 收口，不用再靠形态推断。

## 五、红线

主题仓不写 `/etc/config`、不起 VAP、不改 netifd/nss-wifi、不注册服务、不猜机型/端口名、不补假口、不编造 link 状态、不做鉴权、不放宽 cookie 安全属性、不删发布侧硬断言。13 段取数 / 零 DEPENDS / 3+3 发布链 / 每包 11 文件 <250KB 全不破。
