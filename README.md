# ZTJM 主题 Makefile（按内核自动选 5.4 / 6.18 资源）

配套你上一轮的「ZTJM 编译期注入补丁包」。这个包解决主题仓侧的问题：
**一份 Makefile，编译 5.4 固件自动用 `主题包源码-5.4/resources`，编译 6.18 固件自动用 `主题包源码-6.18/resources`**，
不再靠手动改、不会串味。

## 里面有什么

```
package/luci-theme-ap-wds-ztjm/
├── Makefile                                   # 核心：按 LINUX_VERSION 大版本选资源目录
└── files/root/etc/uci-defaults/
    └── 30_luci-theme-ap-wds-ztjm              # 首次开机把 mediaurlbase 指到 /luci-static/ztjm
apply-theme-makefile.sh                        # 覆盖脚本（dry-run 预览 / --apply 真覆盖）
```

## 原理（一句话）

- buildroot 在包编译时会传入 `$(LINUX_VERSION)`（`5.4.234` / `6.18.0` …）。
- Makefile 取第一段大版本：`5` → `主题包源码-5.4/resources`；`6` → `主题包源码-6.18/resources`；识别不了默认 6.18 并 `$(warning)` 告警。
- `Build/Compile` 把选定目录拷进构建暂存；`install` 落地到 `/www/luci-static/ztjm/`，同时写 `.ztjm-kernel` 标识文件。
- 资源目录缺失时自动回退到仓库根 `resources/`（兼容旧结构），都没有才报错停编。

## 怎么用

```sh
# 1) 进本目录
cd ztjm-theme-makefile

# 2) 预览（不改动）
sh apply-theme-makefile.sh --theme-repo /path/to/AP-WDS-ZTJM

# 3) 真覆盖进主题仓
sh apply-theme-makefile.sh --apply --theme-repo /path/to/AP-WDS-ZTJM

# 4) 提交主题仓
cd /path/to/AP-WDS-ZTJM
git add -A && git commit -m "theme: 按内核大版本自动选 5.4/6.18 资源" && git push
```

覆盖后，你的固件编译仓（OPENWRT6.18NSS-RAX3000Q-VS010）照旧跑 ZTJM feed 补丁：
`feeds update ztjm` 拉到新 Makefile → `make` 时自动按 6.18 选资源，5.4 老仓同理选 5.4。

## 刷机后如何区分内核

```sh
cat /www/luci-static/ztjm/.ztjm-kernel
# 6.18 固件:
#   ZTJM_KERNEL=6.18
#   ZTJM_KERNEL_RAW=6.18.0
#   ZTJM_RES=主题包源码-6.18/resources
#   ZTJM_THEME_VER=1.0.0-1
# 5.4 固件则是 ZTJM_KERNEL=5.4 / ZTJM_RES=主题包源码-5.4/resources
```

配合补丁包里的 `/etc/ztjm-release`（固件级标识），一处看固件、一处看主题，5.4 和 6.18 彻底不混。

## 注意

- 主题仓目录结构需保留 `主题包源码-5.4/resources/` 与 `主题包源码-6.18/resources/`（你现在的仓已具备）。
- 若将来内核大版本判定要更细（比如区分 6.6 / 6.18），把 Makefile 里 `ZTJM_KVER` 判定改成按 `6.18`/`6.6` 前缀匹配即可。
- Makefile 用 `LUCI_PKGARCH:=all` + `luci.mk`，产物是纯静态包，5.4 出 ipk、6.18 出 apk，共用这一份。
