# R420 · 刷机后 admin 密码错误：TTL 诊断 / 临时用法 / 固件仓根修意见

> 主题仓零改动。本文只出意见，不往主题包里加任何配置文件、口令初始化或鉴权逻辑。
> 适用范围：5.4 QSDK 与 6.18 ucode 两个内核、AP / WDS 主 / WDS 客三模式，登录链同源。

## 一、先说清楚：TTL 下「查看密码」查不到明文

OpenWrt 的 root 口令只以 **hash** 存在 `/etc/shadow`，系统不保存明文、**明文不可逆**，hash 也不可逆推。
所以 TTL 能看的是「口令状态与算法前缀」，不是密码本身。[citation:48]

```sh
grep '^root:' /etc/shadow
```

| 看到的形态 | 含义 | 下一步 |
|---|---|---|
| `root:$1$xxxx:...` | MD5-crypt，busybox 默认可生成/可校验 | 用 `ubus call session login` 验证 admin 是否匹配 |
| `root:$5$...` / `root:$6$...` | SHA256/SHA512-crypt | **重点怀疑**：默认 musl/busybox 构建常不支持 crypt() 的 SHA/ Blowfish，hash 在但任何口令都验不过 [citation:38][citation:41][citation:46] |
| `root:$y$...` / `root:$2a$...` | yescrypt / bcrypt（桌面系统常见） | 基本可判定是拿桌面机生成的 hash 塞进固件，OpenWrt 默认不认 [citation:41] |
| `root::0:0:99999:7:::` | 口令为空 | LuCI 会走首次设密流程，「admin」当然不对 [citation:48] |
| `root:!...` / `root:*...` | 账号锁定 | 需重设口令 |

**出厂 hash 对照**：`grep '^root:' /rom/etc/shadow`（squashfs 只读出厂值）；当前生效的是 overlay 里的 `/etc/shadow`，两者不一致说明本机改过密码。

## 二、TTL 下一次性诊断串（直接贴）

```sh
grep '^root:' /etc/shadow; grep '^root:' /rom/etc/shadow
# rpcd 在位时，本机直接验证「admin 这个口令到底对不对」：
ubus call session login '{"username":"root","password":"admin"}'
cat /etc/config/rpcd                 # 应有 config login / option username root / option password '$p$root'
uci show rpcd
ls /usr/share/rpcd/acl.d/; /etc/init.d/rpcd status
logread | grep -iE 'rpcd|luci|auth|login|sysauth'
```

判读：`session login` 返回带 `ubus_rpc_session` → hash 与 admin 匹配，问题在 LuCI/uhttpd 登录链；返回 `Permission denied`/`[6]` → hash 本身不对，直接看第一节的算法形态。`$p$root` 表示 rpcd 拿用户输入去核 `/etc/shadow`；若写成 `$1$<hash>` 则是核 rpcd 配置里的另一份 hash，两者不一致也会出现「TTL 下对、网页错」。[citation:40][citation:43][citation:47]

**主题包在这条链里的位置**：`login.htm` 只把同一份表单提交给 LuCI 标准 sysauth，`ztjm.js` 只查 `sysauth`/`sysauth_http` cookie 做 UI 跳转，`ztjm-data` 只读 `HTTP_COOKIE` 判 `system.authed`。**不存口令、不写 hash、不做鉴权、不提供绕过**。所以密码错误不可能由主题包引起，改主题包也修不好。

## 三、临时用（不刷机，立刻能进）

**A. 首选：TTL 正常 shell 直接重设**（改的是 overlay 的 `/etc/shadow`，立即生效、不用重启）

```sh
passwd                 # 或 passwd root；按提示输入 admin 两遍
```
回浏览器用 `root` / `admin` 登录系统后台即可。

**B. 进不了 shell 时：failsafe 模式**（串口看到 `Press the [f] key and hit [enter] to enter failsafe mode` 时按 f+回车）

```sh
mount_root             # 挂载可写 overlay
passwd                 # 重设 root 口令
reboot -f              # failsafe 下 /sbin/reboot 不生效
```
[citation:36]

**C. 只想看界面**：模式页是只读展示、免登录，直接 `http://172.10.10.241/` 就能看数值；**系统后台必须走 sysauth**，主题仓不提供也不应该提供绕过入口。

**两个别当首选**：`mtd -r erase rootfs_data` / `firstboot` 会清空全部配置；而且若出厂 `files/etc/shadow` 本身就是不被支持的 hash，恢复出厂后密码依然错。[citation:36][citation:39]

**临时方案的边界**：`passwd` 只改本机 overlay。下次刷机、清 overlay 或换固件，又回到出厂 hash —— 根修必须在固件仓编译期做。

## 四、固件仓根修意见（R405 分工：配置全归固件仓）

1. **出厂 hash 显式固化且算法要被本仓 crypt() 支持**：在 `files/etc/shadow` 放 `admin` 对应的 root hash；最稳的做法是在目标机型上 `passwd` 设一次 admin 后把生成的 `$1$...` 行取回固化，或用 `uhttpd -m admin` / `mkpasswd -m md5` 生成。**不要**把桌面发行版的 `$y$`/`$6$`/`$2a$` hash 直接塞进固件；若坚持用 SHA512，需同时确认工具链 `MUSL_DISABLE_CRYPT_SIZE_HACK` 与 busybox 的 SHA256/SHA512 crypt 支持，否则任何口令都验不过。[citation:38][citation:41][citation:46][citation:40]
2. **或首启幂等初始化**：uci-defaults 里仅在 `root` hash 为空/锁定时用 `passwd` 初始化一次 admin；必须幂等，不能每次开机覆盖用户后来改的密码。主题包不写 shadow、不装 uci-defaults。
3. **核 LuCI sysauth 登录链**：`rpcd` 与所需 `rpcd-mod-*`、`uhttpd-mod-ubus`、`/etc/config/rpcd` 的 `config login`（`option password '$p$root'`）、`/usr/share/rpcd/acl.d/` 的 ACL、`sysauth_http` HttpOnly 与 cookie 判 `authed` 一致；6.18 ucode 与 5.4 Lua 分别核。[citation:40][citation:43][citation:47]
4. **横幅文案对齐出厂真值**：TTL 横幅写着「默认口令 admin（出厂）」，`files/etc/shadow` 就必须真是 admin 的 hash；两内核、三模式固件都核。别让主题仓去提示改密（R405 已下线改密提示）。

## 五、刷机验收串（固件仓出包前 / 用户刷后 TTL）

```sh
grep '^root:' /etc/shadow                         # 算法前缀为 busybox 支持的形态
ubus call session login '{"username":"root","password":"admin"}'   # 应返回 ubus_rpc_session
cat /etc/config/rpcd | grep -A2 'config login'     # 有 '$p$root'
logread | grep -iE 'rpcd|luci|auth'                # 无反复 login failed
```
浏览器：`root` / `admin` 登录 → 落 `admin.htm`（仿 UBNT 六页签）；`ztjm-data` 的 `system.authed=true`；模式页免登录只读。

## 六补 · R421 实机回帖专项：`passwd` 成功但输 admin 仍报错

**回帖真值**（TTL 原文）：

```
root:$1$nwrt2026$yJQ9zGnXogHBr0F0UY/db.:0:0:99999:7:::   # /etc/shadow 与 /rom/etc/shadow 相同
passwd → Bad password: too short → password for root changed by root   （执行两次，均成功）
```

**这两行直接排除两件事**：`$1$` 是 busybox 默认可生成/可校验的 MD5-crypt，算法不支持的假设不成立；`passwd` 明确返回 changed，说明 overlay 可写且 hash 已更新。**问题不在 `/etc/shadow`，在网页登录核的是另一份凭据。**

### 第一嫌疑：`/etc/config/rpcd` 里写死了另一份 hash

LuCI 的 sysauth 走 rpcd `session login`，`config login` 的写法决定核谁：[citation:40]

| rpcd 写法 | 核什么 | 后果 |
|---|---|---|
| `option password '$p$root'` | 拿用户输入核 `/etc/shadow` | `passwd` 改完应立刻生效 |
| `option password '$1$<hash>'` | 拿输入经 crypt() 核 **rpcd 配置里的那份 hash** | **改 shadow 完全无效**，这正是「TTL 改了、网页还错」的典型形态；该 hash 用 `uhttpd -m <口令>` / `mkpasswd -5` 生成 |

**决定性验证串（贴回这三行输出即可定案）**：

```sh
cat /etc/config/rpcd
ubus call session login '{"username":"root","password":"admin"}'
uhttpd -m admin          # 看它生成的 $1$ hash 与 rpcd/shadow 里那份是否一致
```

判读：
- `ubus ... login` 返回 `ubus_rpc_session` → hash 链通，问题在 LuCI/uhttpd/cookie 层（见下）
- 返回 `Permission denied` / `[6]` → rpcd 的 `config login` 或 ACL 有问题（缺 `session` login 权限、或非 root 被拒 [citation:47]）
- `cat /etc/config/rpcd` 出现 `$1$...` 且不是 `$p$root` → **固件仓把这份改成与 admin 匹配的 hash，或改成 `$p$root` 让网页统一核 shadow**；这是本现象最可能的根修点。同时核 `ls /usr/share/rpcd/acl.d/` 与 `/etc/init.d/rpcd restart`。

### 第二嫌疑：登录入口 `/cgi-bin/luci` 挂了，被前端误报成「密码错误」

主题仓 `login.htm` **硬依赖 `POST /cgi-bin/luci`**（LuCI 标准 sysauth 字段 `luci_username`/`luci_password`）。R410 撤的是界面上的直链，**没有、也不应撤这个提交目标**。若固件仓裁了 `luci-base`/`uhttpd` 的 CGI 入口、改了 `cgi_prefix`、或 uhttpd 未起，fetch 会拿到 404/500 或网络异常。

**R379 起的单条 `fail()` 把这三类失败一律写成「账号或密码错误，请重试」，是主题仓侧的可诊断性缺陷，已按 R421 修**：现在按 `r.status` 分诊——200 才显示「账号或密码错误」；≥400 显示「登录入口异常（HTTP xxx）」；fetch 异常显示「登录请求失败：请核 /cgi-bin/luci、rpcd 与设备时间」，按钮 `title` 附带提示。只改文案与 title，不碰提交目标、不做鉴权、零新增请求/定时器/cookie。

固件仓侧要核：`uci show uhttpd.main.cgi_prefix`、`ls -l /cgi-bin/luci`、`/etc/init.d/uhttpd status`、`curl -sS -o /dev/null -w '%{http_code}' http://127.0.0.1/cgi-bin/luci`。

### 第三嫌疑：设备时间导致 sysauth 会话立刻失效

无 RTC 的板子开机 `hctosys: unable to open rtc device (rtc0)`，设备时间跳变会让 rpcd session / `sysauth_http` cookie 的时效判定异常，表现为「302 登录成功 → 立刻被判未登录 → 又回登录页/报密码错」。

```sh
date; uci show system.@system[0].zonename; logread | grep -iE 'rpcd|luci|auth|login|sysauth'
```

浏览器侧按 F12 → Network 看 `POST /cgi-bin/luci` 的状态码与 `Set-Cookie: sysauth_http`（HttpOnly），Console 看有无 JS 报错行；把状态码贴回来即可在三类嫌疑里一次定案。

**这三项全在固件仓**（`rpcd` 配置、uhttpd/LuCI 入口、出厂时间/NTP）。主题仓唯一动作是 R421 的失败分诊文案，装机包其余 10 文件零改动。

### 六补之二 · R422 实机定案：`$p$root` + `ubus_rpc_session` 全通，真因在前端提交编码

**回帖真值（决定性）**：

```
config login / option username 'root' / option password '$p$root' / read '*' / write '*'
ubus call session login '{"username":"root","password":"admin"}'
  → "ubus_rpc_session": "084d6b3d..." , timeout 300, acl 完整
uhttpd -m admin → $1$$CoERg7ynjYLsj2j4glJ34.
```

**一次性排除**：`$p$root` 说明网页核的就是 `/etc/shadow`（第一嫌疑排除）；`ubus_rpc_session` 说明 **shadow hash 与 admin 完全匹配、rpcd 的 `config login`、ACL、`session.login` 权限、设备时间/session 时效全部正常**（第三嫌疑也连带排除）；`uhttpd -m admin` 的输出是**无 salt 的 `$1$` 样例**，与 `$p$root` 口径无关，不需要、也不应该把它写进 shadow 或 rpcd。

**真因（主题仓 R379 引入，已按 R422 修）**：Lua LuCI `dispatcher.lua` 的登录分支是 [citation:38]

```lua
user = http.formvalue("luci_username"); pass = http.formvalue("luci_password")
if user and pass then sid, sdat, sacl = session_setup(user, pass) end
if not sid then http.status(403, "Forbidden"); http.header("X-LuCI-Login-Required","yes"); ...render sysauth... end
http.header("Set-Cookie", 'sysauth_<http|https>=<sid>; ... HttpOnly'); http.redirect(...)
```

而主题仓 `login.htm` 自 R379 起用 `fetch(..., body:new FormData(f))` 接管提交，**`FormData` 默认 `multipart/form-data`**，与原生 `<form method="post">` 的 `application/x-www-form-urlencoded` 不同。Lua 侧 `http.formvalue()` 对 multipart 解析不稳，两个字段读不到 → 不进 `session_setup` → **恒 403 + 登录页** → 前端恒显示「账号或密码错误，请重试」。rpcd/shadow/口令全对却登不进，正是这个形态。

**R422 修法（只改 `login.htm`）**：
1. `fetch` body 改为 `enc()` 手工拼 `application/x-www-form-urlencoded`（与原生 submit 逐字同款，不依赖 `URLSearchParams(FormData)` 的浏览器兼容），带 `Content-Type` 头；字段仍是 `redir` / `luci_username` / `luci_password`，提交目标仍是 `/cgi-bin/luci`。
2. 失败分诊按 Lua dispatcher 真值校正：**403 = 账号或密码错误**（不是入口异常）；404/500 才报入口异常；fetch 异常报网络/时间。
3. R379 成功判据与 `go()`、门禁、鉴权、cookie 全零改动；零新增请求/定时器/常驻，其余 10 文件零改动。

**决定性验证串（固件仓 / 用户 TTL 都可跑，无需刷机）**：

```sh
# ① urlencoded：应 302 + Set-Cookie: sysauth_http=...（HttpOnly）
curl -sS -i -X POST -H 'Content-Type: application/x-www-form-urlencoded' \
  -d 'luci_username=root&luci_password=admin' http://127.0.0.1/cgi-bin/luci | head -20
# ② 模拟旧 FormData multipart：对照看是否 403
curl -sS -i -X POST -F 'luci_username=root' -F 'luci_password=admin' \
  http://127.0.0.1/cgi-bin/luci | head -20
uci show uhttpd.main; uci get luci.main.mediaurlbase
ls -l /usr/lib/lua/luci/view/sysauth.htm /usr/lib/lua/luci/view/themes/ztjm/sysauth.htm 2>/dev/null
```

① 302、② 403 → 提交编码差异坐实，刷 R422 新包即好。① 也 403 → 固件仓核 `/usr/lib/lua/luci/view/sysauth.htm` 是否被定制（5.4 仓 `files.manifest` 含此文件）、`mediaurlbase` 与 `themes/ztjm/sysauth` 模板、`uhttpd.main.cgi_prefix`、dispatcher 缓存 `rm /tmp/luci-indexcache* /tmp/luci-modulecache*` 后 `/etc/init.d/uhttpd restart`。

**不刷机的临时用法**：浏览器**临时禁用 JavaScript** 打开登录页 → 表单走原生 `method=post` 的 urlencoded submit（LuCI 正常设 `sysauth_http` cookie）→ 登录后手动访问 `http://172.10.10.241/luci-static/ztjm/admin.htm` 或 `/cgi-bin/ztjm-entry?admin=1`。这不是绕过口令校验，cookie 仍由 LuCI sysauth 正常签发；`admin.htm` 的只读门禁在禁 JS 下不弹登录页但取数 CGI 仍按 `HTTP_COOKIE` 判 `authed`。用完记得恢复启用 JS。

## 六、红线（主题仓不越界）

不写 `/etc/shadow`、不执行 `passwd`/`chpasswd`、不装 uci-defaults 初始化口令、不做鉴权、不在界面提示改密、不绕过 sysauth。主题包 11 文件、零 DEPENDS、零配置层的现行口径不破。
