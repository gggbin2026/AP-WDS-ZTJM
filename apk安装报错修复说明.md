# apk add /tmp/upload.apk 报错修复

## 一、报错拆成两件事，只有一件是致命的

**① 致命：`ERROR: /tmp/upload.apk: UNTRUSTED signature` → `code 99`**

LuCI「系统 → 软件包 → 上传软件包」生成的命令就是 `apk add /tmp/upload.apk`，**不带 `--allow-untrusted`**。apk 要求所有包有有效签名，自制/未签名包一律拒绝，这和 opkg 对本地包不校验签名完全不同。 [citation:10]

这是 LuCI 已知问题（openwrt/luci#8482）：`/usr/libexec/package-manager-call` 里写的是 `action="add"`，官方 issue 里确认改成 `action="add --allow-untrusted"` 即可，一行的事。 [citation:16]

**② 不致命：一堆 `wget: exited with error 4` / `packages.adb: unexpected end of file`**

`apk add` 首次使用时会按 `/etc/apk/repositories.d/` 里的源去刷 `packages.adb` 索引，**即便装的是本地文件也会刷**。你这台设备连不上 `downloads.openwrt.org`（snapshots 源、国内网络或防火墙），于是 9 个源逐个 wget 失败。官方 cheat sheet 里的示例输出与你这一模一样，全是 `WARNING: ... network error`，本身不判红。 [citation:10] [citation:15]

所以**真正的失败原因是没带 `--allow-untrusted`**，那堆 wget 只是噪音（但会拖慢、刷屏）。

## 二、立刻能装：SSH 跑一条

```sh
apk add --allow-untrusted --network=no /tmp/upload.apk
```

- `--allow-untrusted`：放行未签名包 [citation:10]
- `--network=no`：完全禁用网络，不再去刷 9 个 `packages.adb`，对应官方论坛里离线安装验证过的写法 `apk add --network=no --allow-unsigned /tmp/package.apk` [citation:9]；也可用 `--repositories-file /dev/null` 达到同样效果 [citation:10]

用仓库出的 `apk-tools 3.0.9-r0` 实测过：`--allow-untrusted`、`--network[=BOOL]`、`--repositories-file REPOFILE` 都是合法选项，`--network=no` 被正确接受。

**成立条件**：主题包 `nwrt-theme-ubnt-618` 是纯静态资源、无外部依赖，离线装完全没问题。若装的是带依赖要联网拉的包，就不能加 `--network=no`。

装完照旧 `Ctrl+F5` 强刷浏览器；`post-install` 里的投射脚本会自动跑，不用重启。

## 三、让 LuCI 页面上传以后也能用

把包里 `fix-luci-upload.sh` 传到设备跑一次：

```sh
sh /tmp/fix-luci-upload.sh
```

它做的事：备份 `/usr/libexec/package-manager-call` → 把 `action="add"` 改成 `action="add --allow-untrusted --network=no"` → 清 LuCI 缓存。幂等，重复跑不会叠加；脚本末尾留了回退命令。

改完再去「系统 → 软件包 → 上传软件包」，签名和 wget 噪音一起消失。

> 若你的 LuCI 版本报 `unknown option`（说明 action 不是被 shell 展开的多参数形式），按脚本提示去掉 ` --network=no` 即可，签名问题照样解决，剩下的只是 WARNING。

## 四、治本：给包签名

`--allow-untrusted` 终究是绕过校验。想让 LuCI 上传、自动更新器、命令行都原生通过，就在 CI 出包时签名：

1. 生成密钥对（私钥放 GitHub Secrets）
2. `apk mkpkg` 加 `--sign-key <私钥>`（apk-tools 3.0.9 已确认有 `--sign-key KEYFILE`）
3. 公钥下发到设备 `/etc/apk/keys/`
4. **关键**：把 key 文件和 repositories 文件登记进 `/lib/upgrade/keep.d/`，否则 sysupgrade 后 key 不保留，又变回 `UNTRUSTED signature` [citation:13]

## 五、顺带修了自动更新器

包里 `package/ztjm-autoupdate/files/usr/bin/ztjm-autoupdate` 是修复版：安装那行加了 `--network=no`。

```diff
- apk add --allow-untrusted --force-reinstall "$TMP/$ASSET"
+ apk add --allow-untrusted --network=no --force-reinstall "$TMP/$ASSET"
```

原来脚本已带 `--allow-untrusted`，**不会报 UNTRUSTED signature**，但设备连不上官方源时会逐源 wget 超时、在日志里刷一屏 `unexpected end of file`，还可能拖慢「点一下更新」的响应。加上禁网后，半月巡检也干净利落。同名覆盖到仓库即可。

顺便：官方明确警告 **不要 `apk upgrade`**，会变砖；我们的更新器用的是 `apk add --force-reinstall <本地文件>`，没踩这条。 [citation:10]

## 六、还差一步（可选）

用 `apk add ./文件.apk` 装过之后，包名会带着内容哈希被钉进 `/etc/apk/world`，以后按名字 `apk upgrade` 不会动它。想恢复成仓库包管理，执行 `apk del nwrt-theme-ubnt-618` 后按名字重装。 [citation:13]
