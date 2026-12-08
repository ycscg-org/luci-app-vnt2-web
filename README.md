# luci-app-vnt2-web

Lua 版本的虚拟组网工具 vnt2_web 客户端管理插件。

在 OpenWrt / QWRT 上通过网页管理 vnt2_web：上传程序、启停服务、双版本切换。

## 功能

- 在 LuCI 页面上传 vnt2_web 程序，不用 SSH 手动操作
- 同时支持完整版 vnt2_web 与精简版 vnt2_web_mini，可一键切换
- 启动 / 停止 / 重启服务，设置开机自启
- 给出带固定 token 的网页后台直达链接，重启后链接不变

组网参数（组网编号、服务端地址、虚拟 IP、进出站子网等）在 vnt2_web 自己的网页后台里填写，本插件不涉及。

## 安装

**从 Release 安装**

从本仓库 Releases 下载 `luci-app-vnt2-web_*.ipk`，上传到路由器后执行：

```sh
opkg install /tmp/luci-app-vnt2-web_*.ipk
```

依赖（luci-base、socat）会自动安装。装完刷新 LuCI，在菜单 **服务 → VNT2 Client** 找到。

**从源码编译**

把本目录放进 OpenWrt 源码树（或 SDK）的 `package/` 下：

```sh
make package/luci-app-vnt2-web/compile V=s
```

产物在 `bin/packages/<架构>/base/`。

## 使用

1. 到 vnt2 官方 Releases（<https://github.com/vnt-dev/vnt/releases>）下载与路由器架构匹配的 vnt2_web 程序（`uname -m` 查看架构）。该页面按版本列出各架构的打包文件，需点进具体版本选择，路由器通常无法直接访问，建议在电脑上下载后再上传。
2. 进入 **服务 → VNT2 Client**，在「程序版本与上传」里选好版本，选择文件后点「上传并安装」。
3. 点「启动」，再点页面上的后台入口链接，浏览器会自动带 token 登录 vnt2_web 后台。
4. 在后台里添加组网配置，启动组网。
5. 需要路由器重启后自动运行，点「开启开机自启」。

## 双版本切换

页面可同时管理 vnt2_web（完整版）与 vnt2_web_mini（精简版，占用更小，适合闪存紧张的设备）。两个版本都能上传，运行状态右侧的「切换到 …」按钮可在两者之间一键切换；另一个版本未安装时，按钮为灰色不可点。

## 说明

- 本插件不含 vnt2_web 程序本体，需自行下载并上传。
- 网页后台默认端口 19098（转发到程序的 19099），可在 `/etc/config/vnt2` 中修改。
- 两个版本共用同一个固定 token。
