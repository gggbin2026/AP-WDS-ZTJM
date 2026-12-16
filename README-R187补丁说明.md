# R187 补丁包（在 R186 完整包基础上增量）

## 本轮改动
1. 登录页 login.htm（新增）：提示文案「默认账号为 root，密码为 admin，请及时修改密码」，
   账号框预填 root；文案可用 UCI 覆盖：`uci set luci.nwrt.login_hint='...' && uci commit luci`
2. WDS 主/客切换可用：读取 `wireless` 里 wifi-iface 的 mode（sta/client → 客，其余 → 主），
   顶部「主/客」胶囊按角色高亮，点击跳 wds-client / wds-main；KPI 与两端卡标题随角色变化
3. Ping 默认目标按角色互换：主 → 对端 IP（默认 172.10.10.242）；客 → 主 AP IP（网关，默认 172.10.10.241）；
   页面上仍可手改 IP，可手动开始/停止
4. 深/浅切换：WDS / AP / 登录三页共用 btnTheme，选择记 localStorage(nwrt-theme)

## 安装
- 编译进固件：把 files/ 拷到源码根；或 theme/luci-theme-nwrt 放进 package/feeds
- 已运行路由：sh install-patch187.sh
- 清缓存：rm -f /tmp/run/nwrt-state/*.json
