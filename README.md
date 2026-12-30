<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="images/pair-dark.png"><img src="images/pair-light.png" height="96" alt="JMSL × SLATT"></picture></p>

<h1 align="center">JMSL · SLATT团队定制版</h1>

<p align="center">Windows 上的 Minecraft 群组服部署器，附带网页控制面板。<br>面板用 <a href="https://slatt.cn">slatt.cn</a> 账号登录，只有站务能进。</p>

> [!NOTE]
> 这个版本只给 SLATT 团队用。不是 SLATT 站务的话登录不了面板，其他人请用 [JMSL 公共发行版](https://github.com/Jinkra/JMSL)，它用自己设置的账号密码登录。

<picture><source media="(prefers-color-scheme: dark)" srcset="images/home-dark.png"><img src="images/home.png" alt="部署器总览"></picture>

## 和公共版有什么不同

| | SLATT团队定制版 | 公共版 |
| --- | --- | --- |
| **面板登录** | slatt.cn 账号，要有站务权限 | 自己设置的账号密码 |
| **操作记录** | 每个站务用自己的账号，能看出是谁做的 | 只有一个账号 |
| **更新** | 只收到 `JMSL-SLATT` 的新版 | 只收到 `JMSL` 的新版 |
| **安装包** | `JMSL-SLATT-版本号.zip` | `JMSL-版本号.zip` |
| **网站状态页** | 可以把服务器负载发给 slatt.cn | 没有 |
| **防护功能** | 针对于服务环境的量身定制防护策略 | 基础互联防护功能 |

版本号前两位和公共版对应：`JMSL-SLATT v1.6.x` 包含 `JMSL v1.6` 的功能，最后一位各自更新。

## 安装

**需要**：64 位的 Windows 10、11 或 Windows Server，能联网。核心和 Java 会自动下载。

1. 到 [发行版页面](https://github.com/Jinkra/JMSL/releases?q=JMSL-SLATT) 下载最新的 `JMSL-SLATT-版本号.zip`，**完整解压**。
2. 双击 `JMSL.exe`，点“新建服务器”，选用途、核心和游戏版本。
3. 确认后点“创建并启动”。缺 Java 25 时会弹一次管理员授权来安装。

已经有子服的，把整个文件夹放进 `servers`，再点“一键部署”。大厅的文件夹必须叫 `lobby`。放之前先把它关掉，存档和插件都会保留。

`JMSL.exe` 没有代码签名，Windows 提示“未知发布者”时，点“更多信息”再点“仍要运行”。被杀毒软件拦下时，双击 `start-all.bat` 打开，功能一样。

> [!NOTE]
> 创建并启动、一键部署都会替你同意 [Minecraft EULA](https://www.minecraft.net/eula)，点确认前会先提示。

## 登录控制面板

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-login-dark.png"><img src="images/panel-login.png" alt="面板登录页"></picture>

**先确认有站务权限**：你的 slatt.cn 账号要有“站务”标记。没有的话，请超级管理员在网站的用户管理里加上。

1. 在部署器里点“打开控制面板”，或在服务器上打开 `https://localhost:8768`。证书是自动生成的，浏览器提示不安全时选“继续访问”。
2. 点“使用 SLATT 账号登录”，页面会跳到 slatt.cn。
3. 在 slatt.cn 上登录并确认，会自动跳回面板。

面板不会要你的密码，也看不到。

| 登录时提示 | 怎么办 |
| --- | --- |
| 只有站务可以登录 | 账号没有站务标记，找超级管理员 |
| 暂时连不上 slatt.cn | 先看网站能不能打开，过一会儿再试。网站正常时，让维护网站的人检查 `MC_PANEL_ORIGINS` |
| 登录没有完成 | 等得太久或页面刷新过，重新点一次登录 |
| 登录请求太多 | 等一分钟再试 |
| 不允许从这个地址访问 | 这个地址没写进面板设置，见下面的“从外面访问面板” |

**多久要重新登录**：30 分钟没操作，或登录满 8 小时。撤销站务标记后，最多约一分钟就会退出。slatt.cn 连不上时，已经登录的人只能看不能改，10 分钟后退出。

### 从外面访问面板

默认只有服务器本机能打开。要让站务在自己电脑上用：

1. 加一条 TCP 端口映射，指向服务器的 8768。
2. 改 `console/config.properties`：`bind=0.0.0.0`，并把外部地址加到 `origins` 末尾，例如 `https://localhost:8768,https://外部地址:端口`。
3. 网站后端 `.env` 的 `MC_PANEL_ORIGINS` 写上同样的地址，重启网站后端。少了这一步就不能登录。
4. 删除 `console/data/cert.p12`，再重启面板，证书会包含新地址。

## 面板能做什么

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-status-dark.png"><img src="images/panel-status.png" alt="面板总览"></picture>

| 页面 | 内容 |
| --- | --- |
| 总览 | 每个子服开没开、谁在玩，直接启动、重启、关闭；进服地址和需要处理的事。图上绿色是运行，灰色是停着，黄色是正在启动或重启，红色是出了问题 |
| 玩家与封禁 | 踢出、封禁、解封 |
| 白名单 | 每个子服一个开关，批量添加和移除 |
| 权限组 | 调整 LuckPerms 的组，一次最多 1000 人，可以限时 |
| OP | 查看、添加、移除 |
| 定时开放 | 设置开服和关服时间，临时延长 30 分钟 |
| 更多 | 登录防护、运行数据、控制台、游戏规则、服务器配置、插件、配置备份、操作记录 |

关服、重启、给 OP 这些操作会再确认一次。有人在线时，会先在游戏里倒计时 10 秒。详细说明见 [面板使用说明](控制台/使用说明.md)。

## 登录防护

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-guard-dark.png"><img src="images/panel-guard.png" alt="登录防护"></picture>

新玩家进服前，要先在 QQ 群里发验证码。之后换了省份或运营商，再用绑定的 QQ 验证一次。猜密码只限制来源 IP，不会锁账号，所以没法用输错密码的办法害别人。

| 分页 | 内容 |
| --- | --- |
| 概况 | 总开关、机器人状态、等待验证的玩家（可放行）、被限制的 IP（可解除） |
| 玩家 | 绑定的 QQ 和常用地区，放行、冻结、解绑 |
| 设置 | 机器人、绑定截止日、各种次数限制 |
| 记录 | 登录、验证和密码错误，可以只看异常 |

**需要**：大厅装了 AuthMe，代理和大厅都装了 AuthMeVelocity，数据库是 PostgreSQL，还有一个 QQ 官方机器人。

1. 把 `SlattGuard-Velocity` 放进代理的 `plugins`，`SlattGuard-Lobby` 放进大厅的 `plugins`，重启代理和大厅。安装包里没有这两个插件，到 [公共版发行页](https://github.com/Jinkra/JMSL/releases/latest) 下载。
2. 在面板“更多 → 登录防护 → 设置”里填 AppID 和群名称，点“填写”粘贴机器人密钥。
3. 在验证群里 @机器人 发“验证”，回到“概况”点“用这个群”。
4. 机器人显示“正常”后打开开关。没连好时不让打开，避免玩家都进不来。

开关和设置都立即生效，不用再重启。群名称会显示给所有连接服务器的人，不要写群号。

## 部署器能做什么

| 功能 | 说明 |
| --- | --- |
| **一键部署** | 识别子服和大厅，配好 Velocity 代理、转发密钥、端口、跨版本和基岩版。可以反复点，已经配好的不动 |
| **性能** | 内存可以手动、自动或动态伸缩。自动管理的子服卡顿时会降低视距和模拟距离，空闲后恢复 |
| **定时开放** | 到点开服，关服前 10、5、1 分钟提醒，最后把玩家送回大厅再关 |
| **连接状态** | 检查 Java 版和基岩版玩家能不能连上。把玩家用的地址写进 `deploy/address.txt`，会从外网查 |
| **数据库** | 有插件要用时自动安装 PostgreSQL，可以一键导出备份 |
| **多线路下载** | 自动测速选最快的线路，文件都按官方校验值核对 |

定时开放、动态内存要 JMSL 开着才工作，点叉收到右下角也算开着。每项的细节见 [公共版 README](https://github.com/Jinkra/JMSL#readme)。

### 端口

| 端口 | 用途 | 要不要对外开放 |
| --- | --- | --- |
| 25565 TCP | Java 版入口 | 要 |
| 19132 TCP 和 UDP | 基岩版入口 | 要支持基岩版时开，两种都要 |
| 30066 起 TCP | 各子服 | 不要，只监听本机 |
| 8768 TCP | 控制面板 | 默认只有本机能打开 |

> [!CAUTION]
> `forwarding.secret`、`deploy/.db-password`、`plugins/slattguard/qq-secret.txt` 和 `console/data` 里的文件是密钥，不要发给别人，也不要上传到公开仓库。

## 更新

有新版时，部署器左侧会出现“更新”按钮，点了才安装。子服和代理不用停，面板会断开几秒，更新后要重新登录。旧版留在 `deploy/上一版`。

- **从 1.4.0 更新**：直接点“更新”。
- **从 1.3.2 或更早的版本更新**：**不要点“更新”**，那会装成公共版，不能再用 slatt.cn 登录。请下载新的 `JMSL-SLATT` 安装包，把 `deploy` 里的文件和 `console/console.jar` 覆盖过去，不要覆盖 `servers` 和 `console/config.properties`。

## 搬家时导入数据库

把导出的文件改名为 `slatt.sql`，放进新电脑的 `deploy`，部署时会自动导入。数据库里已有内容时不会覆盖。世界存档不在里面，要另外备份。

## 给维护的人

- 这个分支是 `slatt`，从 `main` 合并功能，自己只保留品牌、站务登录和说明。编译方法和 [公共版](https://github.com/Jinkra/JMSL#从源码编译) 一样。
- 定制的地方：`部署器/brand.ps1`、`部署器/exe/partner.py`（画标志）、`控制台/resources/` 里的 `brand.properties`、`config.properties` 和 `web/brand.js`，还有 `控制台/src/jinkra/console/` 里的 `Sso.java` 和 `Reporter.java`。
- 发新版：标签用 `slatt-v版本号`，标题用 `JMSL-SLATT v版本号`，不要标成 Latest。发布后把同一份 `latest.json` 换到标签为 `slatt` 的发行版里，已经装好的定制版从那里检查更新，**不要删掉它**。

## 反馈和许可

遇到问题请提 [Issue](https://github.com/Jinkra/JMSL/issues)，标题写上“SLATT”，附上 `deploy/launcher.log` 里相关的几行。发之前先删掉密码、密钥和玩家的 IP。

版权所有 © 2026 Jinkra，保留所有权利。JMSL 是专有软件，使用前请阅读 [许可协议](LICENSE)。SLATT 的名字和标志归 SLATT 团队所有。JMSL 不是 Minecraft 官方产品，与 Mojang 和 Microsoft 没有关联。
