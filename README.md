# luci-app-vnt2-web

Lua 版本的虚拟组网工具 vnt2_web 客户端管理插件。

在 OpenWrt / QWRT 上通过网页管理 vnt2_web：上传程序、启停服务、双版本切换、更换令牌、放行防火墙。

## 功能

- 在 LuCI 页面上传 vnt2_web 程序，不用 SSH 手动操作
  - 单个程序文件和上游按架构发行的**整包 zip** 都收：设备端自己认文件头，从包里只取出你要的那一个程序，其余成员不落盘
- 同时支持完整版 vnt2_web 与精简版 vnt2_web_mini，可一键切换
- 启动 / 停止 / 重启服务，设置开机自启
- 给出带固定 token 的网页后台直达链接，重启后链接不变；token 可一键更换（换完旧链接立即失效）
- 架构按固件自报的 `DISTRIB_ARCH` 显示（例如 `mipsel_24kc`），不用 `uname -m` 那个在 MIPS 上缺端序的 `mips`
- 为虚拟网卡建立独立防火墙区域并放行它与 LAN 的转发，组网后能访问本路由器的子网

组网参数（组网编号、服务端地址、虚拟 IP、进出站子网、打洞方式等）在 vnt2_web 自己的网页后台里填写，本插件不涉及。

## 安装

**从 Release 安装**

从本仓库 Releases 下载 `luci-app-vnt2-web_*.ipk`，上传到路由器后执行：

```sh
opkg install /tmp/luci-app-vnt2-web_*.ipk
```

依赖（luci-base、socat、unzip）会自动安装。装完刷新 LuCI，在菜单 **服务 → VNT2 Client** 找到。

**从源码编译**

把本目录放进 OpenWrt 源码树（或 SDK）的 `package/` 下：

```sh
make package/luci-app-vnt2-web/compile V=s
```

产物在 `bin/packages/<架构>/base/`。

**免 SDK 打包**

仓库根目录下的两个脚本都不需要 SDK：

```sh
./make-ipk.sh     # -> ipk/luci-app-vnt2-web_<版本>-<修订>_all.ipk
./make-src.sh     # -> luci-app-vnt2-web-<版本>-src.tar.gz
```

本插件不含需要编译的程序，`make-ipk.sh` 可直接在电脑上打出 `all` 架构的 ipk；`make-src.sh` 打出可分发的源码包。两个脚本的版本号都取自 `Makefile`（改版本只改这一处），并且固定了打包时间戳——同一份源码重复打包逐字节一致，便于核对包内容有没有真的变。

## 源码仓库

仓库根目录本身就是一个可直接编译的 OpenWrt 包源目录（`Makefile` + `luasrc/` + `root/`），不需要再套一层。改动直接提交即可：

```sh
git add -A
git commit -m "这次改了什么"
git push
```

`make-src.sh` 打出的源码包，**包内顶层目录固定为 `luci-app-vnt2-web`，不带版本号**，版本只出现在压缩包文件名里。解压后可以直接当 SDK 的包用，也可以整份覆盖到 git 工作区（目录名不同也不会多出一层）：

```sh
tar xzf luci-app-vnt2-web-1.2.10-src.tar.gz -C /path/to/工作区 --strip-components=1
```

仓库里只留源码，`ipk/`、`*.ipk`、`*-src.tar.gz` 等打包产物由 `.gitignore` 忽略。

## 使用

1. 到 vnt 官方 Releases（<https://github.com/vnt-dev/vnt/releases>）下载与路由器架构匹配的文件。该页面按版本列出各架构的打包文件，需点进具体版本选择；路由器通常无法直接访问 GitHub，建议在电脑上下载后再上传。
2. 在插件页面选好版本（完整版 / 精简版），把程序文件或整包 zip 上传。
3. 点「启动」。
4. 用页面上给出的带 token 的链接打开 vnt2_web 网页后台，在里面建组网配置。

## 防火墙放行（组网后访问本路由的子网）

对端能 ping 通虚拟 IP、却访问不了本路由器 LAN 里的设备时，原因几乎都在这里：OpenWrt 是**按区域放行转发**的，虚拟网卡不属于任何区域时，从隧道进来的流量命中不到任何来源区域的转发链，会被默认策略丢掉。

插件为此建立一个独立区域 `VNT2`，并默认放行：

- `VNT2 → LAN`（对端访问本路由的子网，关键的一条）
- `LAN → VNT2`（子网里的设备主动访问对端）

`VNT2 → WAN` 与 `WAN → VNT2` 默认**不开**，需要时在页面上勾选。

**设备选择器的写法**：通配要写成「前缀+」，例如 `vnt+` 匹配所有以 `vnt` 开头的接口；写成 `vnt*` 是无效的——fw4 用正则 `/^([^+]*)(\+)?$/` 判定通配，`vnt*` 会被当成一个具体设备名，一个接口也匹配不到。（iptables / fw3 同样用「前缀+」，两套固件通用。）

**为什么默认是 `vnt+ tun+ tap+`**：vnt 的默认网卡名是 `vnt-tun`，但有的部署（含自带网页后台的 vnt2_web）实际建出来的是内核默认名 `tun0` / `tap0`，名字里没有 `vnt` 这三个字母，单写 `vnt+` 会一个接口都匹配不到。三个前缀一起写，两种命名都能覆盖到；脚本另外还会把当前实际存在的虚拟网卡（名字以 `vnt` 开头，或 `/sys/class/net/<if>/tun_flags` 存在的 tun/tap 接口）按名字补进去，双保险。

担心把别的 VPN 也放进来时，可把设备选择器收窄成实际的那一个名字（在插件页面上能看到，或 SSH 执行下面的命令）。

查看当前状态：

```sh
ip link | grep -E 'vnt|tun|tap'
/usr/libexec/vnt2web/firewall.sh status
```

> 在网页后台新建节点并「启动」之前，虚拟网卡还不存在，区域里可能暂时没有设备；建好并启动后，回插件页点一次「保存并应用」即可补上。

## 目录结构

```
luci-app-vnt2-web/                 仓库根即 OpenWrt 包源目录
├── Makefile                       包定义，版本号单一真源
├── README.md
├── make-ipk.sh                    免 SDK 打 ipk
├── make-src.sh                    打可分发的源码包（顶层目录不带版本号）
├── .gitignore                     忽略本地打包产物
├── luasrc/
│   ├── controller/vnt2.lua        控制器：启停、上传、切换、换令牌、防火墙
│   └── view/vnt2.htm              页面
└── root/
    ├── etc/config/vnt2            UCI 配置
    ├── etc/init.d/vnt2            服务脚本
    └── usr/libexec/vnt2web/
        ├── install-bin.sh         安装上传的程序（ELF 直装 / zip 自动提取）
        └── firewall.sh            建立防火墙区域与转发规则
```
