# luci-app-vnt2-web（单包方案：网页上传 + 启停 + 双版本切换）

在 **QWRT / Lean OpenWrt** 上管理 **VNT 网页客户端 vnt2_web / vnt2_web_mini** 的极简 LuCI 插件。
**只装一个包**：进入网页就能上传二进制、启停服务、在两个版本间切换、点链接进入程序自己的后台。

---

## 一、和上一版（两个 ipk）的区别

- **不再需要单独的 vnt2.ipk**：二进制改成**在 LuCI 页面里上传**，浏览器选文件 → 自动装到 `/usr/bin/vnt2_web` 或 `/usr/bin/vnt2_web_mini`、`chmod 755`、重启服务。
- 包内不含任何二进制，所以本包是 **all（架构无关）**，装哪个都要得；只有 **vnt2_web / vnt2_web_mini 二进制**需要按路由器架构挑。
- 想省事也可在编译前把二进制放进 `root/usr/bin/`（可选，见第五节）。

## 二、它做这几件事（对应你提的各点）

- **单实例**：同一时间只跑一个程序，不做多实例，省掉端口/进程命名冲突。
- **支持两个版本**：既管 vnt2_web（完整版），也管 vnt2_web_mini（精简版，取消不常用功能、占用更小，适合闪存紧张的设备）。页面可选择版本上传，并可一键切换当前使用的版本；两者都不涉及 vnt2_cli，因此 **LuCI 里不提供任何 vnt 组网参数表单**。
- **LuCI 只做几件事**：启停 / 开机自启、**上传·更新程序**、**双版本切换**、给出带固定 token 的后台直达链接。
- **组网参数全部在程序自己的网页里填**（组网编号 -k、服务端地址 -s、虚拟 IP、进出站子网等），两边不重复、不打架。
- **纯 Lua**：controller 用 lua、view 用 htm，适配 QWRT（lean）的原生 **lua LuCI**；不引入 ucode / json 菜单，老固件上也能点得动。

## 三、目录结构（跟随 LuCI 官方 luci.mk 约定）

压缩包解出来只有**一个目录** `luci-app-vnt2-web/`，它本身就是包的根，也直接用作 GitHub 仓库根：

```
luci-app-vnt2-web/                  包根 / 仓库根（架构无关 all）
├── README.md                       本说明
├── Makefile
├── luasrc/                         → 安装到 /usr/lib/lua/luci/
│   ├── controller/vnt2.lua         菜单、启停、上传、下载、版本切换动作
│   └── view/vnt2.htm               状态、上传表单、启停按钮、切换按钮、带 token 的入口链接
└── root/                           → 安装到 /（根目录）
    ├── etc/init.d/vnt2             procd 启停脚本（按 prog 选程序 + 固定 token + socat 转发）
    └── etc/config/vnt2             端口与当前版本配置
```

> `README.md` 放在包目录里不会被 `luci.mk` 打进 ipk：它只安装 `luasrc/` 与 `root/` 两处内容。

> 关键点：LuCI 应用包的内容必须放在 **`luasrc/`**（对应到 `/usr/lib/lua/luci/`）和 **`root/`**（对应到根目录 `/`）下，`luci.mk` 才会自动打包安装。
> 放到 `files/` 下不会被收录，会装出一个空包——本版已改为规范目录。

## 四、编译

把 `luci-app-vnt2-web/` 整个目录放进 Lean/OpenWrt 源码树的 `package/` 下，然后在源码树根目录：

```bash
make package/luci-app-vnt2-web/compile V=s
```

产物在 `bin/packages/<架构>/base/` 下，名字形如：

```
luci-app-vnt2-web_1.2.6-r1_all.ipk
```

（包格式以固件实测为准：执行 `which opkg apk` 看哪个有反应。例如 QWRT R26.6.1 虽标 LuCI openwrt-25.12 branch，但内核 5.4、实际仍是 opkg/ipk。脚本类插件是 `all` 架构，一份即可，两套固件通用。）

### SDK 选型（只编这一个插件，不下整套源码）

- SDK 就是"不下载整套源码、只编单个插件"的裁剪环境：把 `luci-app-vnt2-web/` 放进 SDK 的 `package/` 下，执行 `make package/luci-app-vnt2-web/compile V=s`，产物在 `bin/packages/<架构>/base/`。
- 本包是 `all`，**target 随意**，任一同版本、能产出 ipk 的 SDK 都能编，不需要 QWRT 专用 SDK。
- **版本尽量贴近固件**：SDK 比固件新，会把包声明的依赖版本抬高，安装时报依赖不满足。低内核固件（如 QWRT 内核 5.4）尤其别用太新的 SDK。
- SDK 里要能取到 luci feed（它提供 `luci.mk`）；若报找不到 `luci.mk`，在 SDK 根目录执行 `./scripts/feeds update luci && ./scripts/feeds install -a -p luci`。
- **首次编译可能连带编依赖**：本包走 `luci.mk` 会自动声明 `+luci-base`，构建系统据此连带编译 `luci-base` / `lucihttp`，而 `lucihttp` 需要 `lua.h` 与 `ucode/module.h`（来自 base feed）。若报这类"头文件缺失"，先把 `lua`、`libubox`、`ucode`、`json-c` 等源码包补进 SDK 的 `package/`，或浅克隆 base feed（`src-git base ...` 而非 `src-git-full`）后 `./scripts/feeds install -a -p base`；补齐一次，以后编其他 LuCI 插件都不必再补。

## 五、安装

- 把 ipk 上传到路由器 `/tmp/`，然后：
  - ipk 固件：`opkg install /tmp/luci-app-vnt2-web_*.ipk`
  - apk 固件（较新 OpenWrt）：`apk add --allow-untrusted /tmp/luci-app-vnt2-web_*.apk`
- **升级覆盖即可**：与已装包同名时 opkg 视为升级，直接替换旧版，**无需先卸载**；`/etc/config/vnt2`（含固定 token 所属的配置项、端口、当前版本）与已上传的两个程序文件都会保留。
- 依赖 `luci-base`（LuCI 本体）、`socat`（本机→局域网的端口转发，纯用户态程序、无内核约束）已写进 `LUCI_DEPENDS`，安装时自动带上，**使用者无需再手动 `opkg install socat`**。
- **`kmod-tun` 刻意不再作为硬依赖**：它带内核 ABI 约束，会在内核版本不同的固件（例如本机 QWRT 内核 5.4）上报"依赖不满足"而装不上。tun 设备改由启动脚本自动 `modprobe tun`，加载失败只记日志、不阻断安装；确实需要时可自行 `opkg install kmod-tun`。
- **安装结尾若打印 `错误 Command failed: Not found`**：这是 `luci.mk` 默认注入的 postinst 钩子（不带 shebang）在个别固件上执行不识别所致，只做清缓存与通知 rpcd，**不影响功能**；本版已用带 shebang、逐步容错的版本覆盖它，通常不再出现（详见第九节）。
- 刷新 LuCI 页面即可看到菜单 **服务 → VNT2 Client**。

> 可选：若你想装完就有二进制、不用手动上传，可在编译前把对应架构的 vnt2_web（或 vnt2_web_mini）放到
> `luci-app-vnt2-web/root/usr/bin/` 下，构建系统会把它一并打进包。

## 六、日常使用

1. 进入 **服务 → VNT2 Client**。
2. 页面自上而下为四块：
   - **顶部「程序文件」行（常显）**：分别显示 vnt2_web、vnt2_web_mini 两个程序是否已安装及各自体积（约 X KB），已安装为绿色、未安装为黄色。这样即使当前只用其中一个版本，也能一眼看出另一个版本有没有传。
   - **当前状态**：路由器架构（uname -m）、运行状态、开机自启、固定 token、带 token 的后台入口链接。
   - **服务控制**：启动 / 停止 / 重启 / 开启开机自启 / 关闭开机自启。
   - **程序版本与上传**：版本下拉选择、上传并安装、URL 下载并安装。
3. **运行状态**显示当前正在跑的程序名与状态：运行中显示 `<程序名> 已启动`（绿色），未运行显示 `未运行`（黄色）；其右侧就是**「切换到 …」按钮**（见下）。
4. 到 **VNT 官方 Releases** 下载与上面架构匹配的程序（`mips`/`mipsel` 多为 mipsel_24kc，`aarch64` 选 aarch64_cortex-a53，`armv7l` 选 arm_cortex-a7）；完整版与精简版都按同一架构挑。
5. 在「程序版本与上传」里**先选好目标版本**（vnt2_web 或 vnt2_web_mini）→ 选文件 → **上传并安装**。程序会自动落到 `/usr/bin/<所选版本>` 并重启服务。
6. 点「启动」→ 点那个入口链接 → 浏览器里的程序页面自动带 token 登录 → 在里面添加组网配置（填组网编号 -k、服务端地址 -s）→ 启动组网。
7. 想让路由器重启后自动拉起，点「开启开机自启」。

### 双版本切换（「切换到 …」按钮）

- 按钮就在**运行状态行右侧**，文字是「**切换到 \<另一个版本\>（完整版/精简版）**」，目标按**当前正在运行的版本**自动算出，点一下即切到对侧并重启服务。
- 例如正在跑 vnt2_web、且已装好精简版时，显示「切换到 vnt2_web_mini（精简版）」；正在跑精简版时对称显示「切换到 vnt2_web（完整版）」。
- **另一个版本的程序文件不存在时，按钮为灰色（disabled）、不可点击**——先上传该版本，刷新页面后按钮即变为可点。
- 未运行时，切换目标按页面上所选版本取对侧，行为一致。

## 七、上传 / 更新 / 切换是怎么实现的

- 上传走 LuCI 原生的 `luci.http.setfilehandler` 回调，文件先落到 `/tmp/vnt2_web.upload`，再校验是不是 **ELF 可执行文件**，通过后 `cp` 到 `/usr/bin/<所选版本>` 并 `chmod 755`，最后重启服务。
- **版本选择**：上传表单的 `<select name="prog">` 决定安装到哪个程序名；安装成功后同步写入 UCI 的 `vnt2.main.prog`，供启动脚本决定拉起哪个版本。程序名受白名单校验（只允许 `vnt2_web` / `vnt2_web_mini`），避免路径注入。
- **切换**：由独立入口 `/admin/services/vnt2/switch` 处理，要求目标版本的程序文件已安装，写入 `prog` 后重启服务；它不要求上传文件，只做"换用已存在的另一个版本"。
- **CSRF 兼容**：较新 LuCI 的 POST 表单必须携带 CSRF token（字段名 `token`）。页面在 `<form>` 内引入官方片段 `<%+csrftoken%>` 来注入；若你的固件是更老的 lua LuCI（没有该视图、也不校验），脚本会自动跳过，不加也不影响。因此同一个包在新老两代 lua LuCI 上都能用。
- **URL 下载是附带功能**：若路由器能直接访问下载地址，也可填 URL 让插件用 `curl`/`wget` 下载后走同样的安装流程（安装到页面所选版本）；https 还需固件带证书包，不成功就用上面的手动上传即可。

## 八、token 与 socat 转发

- 官方 vnt2_web / vnt2_web_mini 默认监听 **127.0.0.1:19099**，并支持用 `--token`（或环境变量 `VNT_WEB_TOKEN`）指定**固定令牌**。
- 启动脚本首次运行时用 `/dev/urandom` 生成一个 **固定 token**，存到 `/etc/vnt2/token`（权限 600），之后每次都复用同一个；**两个版本共用同一个 token**。
- 因 token 固定，LuCI 页面直接读该文件拼出 `http://<路由器IP>:19098/?token=xxx`，**不需要再去日志里抓 token**，链接重启后也不变。
- 程序默认只监听本机，局域网打不开，所以脚本用 **socat** 把 `0.0.0.0:19098` 转发到 `127.0.0.1:19099`。
- 若程序用 `-h` 显示它本身支持指定监听地址（例如 `--listen 0.0.0.0:19099`），可去掉 init 脚本里 socat 那段，把链接端口改回 19099，更省资源。
- 两个端口都在 `/etc/config/vnt2` 里可改（`web_port` / `fwd_port`）。
- **当前使用哪个版本**同样记在 `/etc/config/vnt2` 的 `prog` 选项里；旧配置若没有该项，会自动按 `vnt2_web`（完整版）运行。

## 九、排错

- **装完没菜单**：确认 `luci-app-vnt2-web` 已装、LuCI 已刷新；controller 里的菜单项已设为"始终显示"，即使没装二进制也应能看到。
- **装完是空包（没有菜单、没有 /etc/init.d/vnt2）**：一般是目录结构被放错。内容必须在 `luasrc/` 与 `root/` 下，不能放 `files/`。
- **点「停止」后页面不自动刷新为「未运行」**：旧版曾有此 bug，根因是运行状态判定用 `pgrep -f '/usr/bin/vnt2_web '` 时会把执行判定的包装 shell 自身也算进去，于是恒判为"运行中"。本版已修正——判定模式改为行首锚定的 `pgrep -f '^/usr/bin/vnt2_web '`（并保留末尾空格以区分两个版本），启动脚本在停止时会等待进程真正退出、超时按 PID 强杀。若仍异常，可 SSH 里在服务停止状态下执行 `pgrep -f '^/usr/bin/vnt2_web ' >/dev/null 2>&1; echo $?`，输出 1 为正常。
- **安装/升级结尾打印 `错误 Command failed: Not found`**：来自 `luci.mk` 自动注入的 postinst 钩子（它不带 shebang，个别 QSDK/定制固件按自己的方式执行时识别不了）；该钩子只清 LuCI 缓存、通知 rpcd，**失败不影响包内容与运行**。本版已在 Makefile 中显式覆盖为带 shebang、逐步容错的版本。可用 `cat /usr/lib/opkg/info/luci-app-vnt2-web.postinst` 查看，第一行应为 `#!/bin/sh`。
- **「切换到…」按钮是灰色**：说明另一个版本的程序文件尚未安装，先上传该版本文件、刷新页面即可点。
- **上传后按钮无反应 / 提示未授权**：多为固件开启了 CSRF 校验；本包已用 `<%+csrftoken%>` 兼容，若仍异常，确认固件里存在 `/usr/lib/lua/luci/view/csrftoken.html`。
- **上传报"不是可执行文件"**：说明选错了文件（如下成了网页或压缩包），请下对应架构、对应版本的原始二进制。
- **上传报写盘失败**：路由器 overlay/flash 空间不足，先清理空间；精简版（mini）体积更小，空间紧张时优先用它。
- **安装报依赖不满足**：本包已不再硬依赖 kmod-tun；若仍出现内核相关的依赖报错，多为 SDK 比固件新、抬高了依赖版本，换更贴近固件版本的 SDK 重编，或在路由器上手动补装对应依赖。
- **打不开网页后台**：本机 `wget -qO- http://127.0.0.1:19099/?token=<token>` 先验证程序正常，再查 `pgrep socat`。
- **连不上服务端**：程序走 UDP 出站，确认 wan 区域放行。

## 十、命名说明（为什么叫 luci-app-vnt2-web）

- 包名 = `luci-app-vnt2` + `-web`，产出 `luci-app-vnt2-web_<版本>_all.ipk`，用来区别于上游的 `luci-app-vnt2`。
- 改名字只需两处保持一致：**目录名**（`luci-app-vnt2-web`）和 **Makefile 里的 `PKG_NAME`**。二者一致时，`luci.mk` 才会按这个名字产出 ipk。
- **采用短横线（不是下划线）的原因**：ipk 文件名用 `_` 分隔「包名_版本_架构」，包名自身带 `_` 会在 OpenWrt 构建固件时让离线安装列表的 `包名_*.ipk` 通配匹配串味——若 `luci-app-vnt2` 与本包同时在源码树里被选进固件，会互相误匹配、导致该步报错。短横线版（`luci-app-vnt2-web`）天然避开这个坑，功能完全不变。

## 十一、关于 LuCI 版本（lua 还是 ucode）

- QWRT（lean 定制）用的是**原生 lua LuCI**，本工程即按 lua 编写（`luasrc/controller` + `luasrc/view`）。
- 若你的固件已是新版 **ucode LuCI**（menu.d + ucode controller），本包不适用，需要把 controller 改为 `menu.d/*.json` + ucode 写法、view 改为 ucode 模板；init 脚本、config、token、上传与切换逻辑可照搬。
