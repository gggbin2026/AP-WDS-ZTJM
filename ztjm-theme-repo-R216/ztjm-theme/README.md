# ZTJM Fusion 主题 —— AP / WDS / 后台 三界面

效果图基线 R214（视觉）· R215（文案与取数）。**以后所有修改以 docs/R215-修改清单.md 为唯一准绳。**

## 交付形态
同一份源码出两种包：
- **OpenWrt 25.x（24.10 起默认 APK）** → `apk/APKBUILD`，`abuild -r` 出 `.apk`
- **OpenWrt 5.4 / 6.18 内核旧分支** → `opkg/control/`，出 `.ipk`

## 构建
```sh
sh scripts/build.sh all     # ipk + apk
sh scripts/build.sh ipk     # 只要 ipk
sh scripts/build.sh apk     # 只要 apk
sh tests/check.sh           # 自检，退出码必须 0
```

## 安装（设备上）
```sh
sh scripts/install.sh                 # 自动识别 apk/opkg，装全部
ZTJM_NO_ROOT=1 sh scripts/install.sh  # 不覆盖根路径
ZTJM_DEFAULT=wds sh scripts/install.sh# 输 IP 默认进 WDS
```

## 进入界面
| 方式 | 地址 |
|---|---|
| 只输 IP（自动跳） | `http://<设备IP>/` |
| 带参指定 | `http://<设备IP>/?to=wds` |
| 短路径 | `/ztjm/ap` `/ztjm/wds` `/ztjm/backend` |
| LuCI 菜单 | 系统 → ZTJM 无线网桥 |

## 目录
```
src/            安装到设备的文件（www / usr / etc）
apk/APKBUILD    25.x APK 打包
opkg/control/   5.4、6.18 IPK 打包
scripts/        构建与安装
tests/check.sh  自检 11 段
docs/           修改清单 / 日志 / 文案修订 / 取数对照
```

## 原则
- 纯 CSS 变量 + 原生 JS，无框架、无构建链、无 backdrop-filter
- 取不到值一律显示 `—`，**不回落示例数据**
- 浅色只映射颜色变量，布局与暗色逐项一致
- 改动四步：立条款 → 改渲染源/CSS → 自检必须 0 → 重跑渲染比对
