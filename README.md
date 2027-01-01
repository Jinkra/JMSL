<p align="center">
  <img src="images/ui/zh-CN/hero.svg" width="100%" alt="JMSL：选好核心和版本，点一次，群组服就搭好了">
</p>

<p align="center">
  <b>简体中文</b> · <a href="README.en.md">English</a> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <a href="https://github.com/Jinkra/JMSL/releases/latest"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/btn-download-dark.svg"><img src="images/ui/zh-CN/btn-download-light.svg" width="200" alt="下载最新版"></picture></a>
  <a href="https://jmsl.slatt.cn/"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/btn-site-dark.svg"><img src="images/ui/zh-CN/btn-site-light.svg" width="200" alt="官网"></picture></a>
  <a href="#快速开始"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/btn-start-dark.svg"><img src="images/ui/zh-CN/btn-start-light.svg" width="200" alt="快速开始"></picture></a>
  <a href="https://github.com/Jinkra/JMSL/issues"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/btn-issue-dark.svg"><img src="images/ui/zh-CN/btn-issue-light.svg" width="200" alt="反馈问题"></picture></a>
</p>

<p align="center">
  <a href="https://github.com/Jinkra/JMSL/releases/latest"><img src="https://img.shields.io/github/v/release/Jinkra/JMSL?label=%E7%89%88%E6%9C%AC&color=ffda4d&labelColor=141413&style=flat-square" alt="版本"></a>
  <a href="https://github.com/Jinkra/JMSL/releases"><img src="https://img.shields.io/github/downloads/Jinkra/JMSL/total?label=%E4%B8%8B%E8%BD%BD&color=63d392&labelColor=141413&style=flat-square" alt="下载"></a>
  <a href="#许可证"><img src="https://img.shields.io/static/v1?message=%E4%B8%93%E6%9C%89&label=%E8%AE%B8%E5%8F%AF%E8%AF%81&color=ff4d29&labelColor=141413&style=flat-square" alt="许可证"></a>
  <a href="https://github.com/Jinkra/JMSL/commits/main"><img src="https://img.shields.io/static/v1?label=%E9%95%BF%E6%9C%9F%E7%BB%B4%E6%8A%A4&message=%E6%8C%81%E7%BB%AD%E6%9B%B4%E6%96%B0%E4%B8%AD&color=238636&labelColor=141413&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCIgZmlsbD0ibm9uZSIgc3Ryb2tlPSIjZmZmIiBzdHJva2Utd2lkdGg9IjIuMiIgc3Ryb2tlLWxpbmVjYXA9InJvdW5kIiBzdHJva2UtbGluZWpvaW49InJvdW5kIj48cGF0aCBkPSJNMTIgMi41IDQgNS42djUuOWMwIDQuOSAzLjMgOC4zIDggMTAgNC43LTEuNyA4LTUuMSA4LTEwVjUuNnoiLz48cGF0aCBkPSJNOC4zIDEybDIuNiAyLjYgNC44LTUiLz48L3N2Zz4%3D&style=flat-square" alt="长期维护：持续更新中"></a>
</p>

JMSL 是 Windows 上的 Minecraft 群组服部署器。它替你搭好 Velocity 代理、分配端口、接通跨版本和基岩版，再按顺序启动。之后的启停、内存、定时开放和远程管理也都用它。

<p align="center">
  <a href="#一键部署"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/scene-deploy-dark.svg"><img src="images/ui/zh-CN/scene-deploy-light.svg" width="400" alt="一键部署：自动下载核心和 Java，配好代理、端口和防火墙，再依次启动"></picture></a>
  <a href="#性能"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/scene-memory-dark.svg"><img src="images/ui/zh-CN/scene-memory-light.svg" width="400" alt="自动管内存和性能：按实际占用伸缩内存，不用重启；卡顿时降视距，空闲后恢复"></picture></a>
  <a href="#定时开放"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/scene-schedule-dark.svg"><img src="images/ui/zh-CN/scene-schedule-light.svg" width="400" alt="定时开放：到点自动开服，关服前提醒，把玩家送回大厅再关"></picture></a>
  <a href="#远程控制面板"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/scene-restart-dark.svg"><img src="images/ui/zh-CN/scene-restart-light.svg" width="400" alt="平滑重启：重启子服时玩家先去大厅，启动好再送回来"></picture></a>
  <a href="#连接状态"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/scene-connection-dark.svg"><img src="images/ui/zh-CN/scene-connection-light.svg" width="400" alt="连接状态：检查 Java 版和基岩版玩家能不能连上，断了写明原因"></picture></a>
  <a href="#远程控制面板"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/scene-panel-dark.svg"><img src="images/ui/zh-CN/scene-panel-light.svg" width="400" alt="远程控制面板：在浏览器里管理所有子服、玩家、权限组、配置和备份"></picture></a>
</p>

<p align="center">
  <a href="#工作方式"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/nav-how-dark.svg"><img src="images/ui/zh-CN/nav-how-light.svg" width="130" alt="工作方式"></picture></a>
  <a href="#端口和文件"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/nav-ports-dark.svg"><img src="images/ui/zh-CN/nav-ports-light.svg" width="130" alt="端口和文件"></picture></a>
  <a href="#更新"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/nav-update-dark.svg"><img src="images/ui/zh-CN/nav-update-light.svg" width="130" alt="更新"></picture></a>
  <a href="#常见问题"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/nav-faq-dark.svg"><img src="images/ui/zh-CN/nav-faq-light.svg" width="130" alt="常见问题"></picture></a>
  <a href="#已知限制"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/nav-limits-dark.svg"><img src="images/ui/zh-CN/nav-limits-light.svg" width="130" alt="已知限制"></picture></a>
  <a href="#许可证"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/nav-license-dark.svg"><img src="images/ui/zh-CN/nav-license-light.svg" width="130" alt="许可证"></picture></a>
</p>

## 快速开始

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/step-1-dark.svg"><img src="images/ui/zh-CN/step-1-light.svg" width="264" alt="1. 下载并解压: 完整解压， 不要在压缩包里运行"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/step-2-dark.svg"><img src="images/ui/zh-CN/step-2-light.svg" width="264" alt="2. 新建服务器: 双击 JMSL.exe， 选核心和游戏版本"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/step-3-dark.svg"><img src="images/ui/zh-CN/step-3-light.svg" width="264" alt="3. 创建并启动: 下载、配置、启动， 剩下的交给 JMSL"></picture>
</p>

**你需要**：64 位的 Windows 10、11 或 Windows Server，能联网。核心和 Java 都会自动下载，不用自己找。

1. 从 [Releases](https://github.com/Jinkra/JMSL/releases/latest) 下载 `JMSL-版本号.zip`，**完整解压**，不要直接在压缩包里运行。

   ```text
   JMSL/
   ├─ JMSL.exe                     ← 双击这个
   ├─ start-all.bat                ← 备用入口，exe 被杀毒软件拦下时用
   ├─ deploy/
   ├─ console/
   └─ servers/                     ← 子服都在这里
   ```

2. 双击 `JMSL.exe`，点“新建服务器”，选用途、核心和游戏版本。
3. 确认后点“创建并启动”。它会接着完成 [一键部署](#一键部署)，缺 Java 25 时弹一次管理员授权来安装。

完成后，Java 版玩家连 `服务器地址:25565`，基岩版玩家连 `19132`。云服务器还要在安全组里放行 **TCP 25565**，以及 **19132 的 TCP 和 UDP**。

想在总览上看到玩家能不能连上，把玩家用的地址写进 `deploy/address.txt`，见 [连接状态](#连接状态)。

<picture><source media="(prefers-color-scheme: dark)" srcset="images/home-dark.png"><img src="images/home.png" alt="部署器总览"></picture>

总览画出玩家、代理、子服和数据库现在怎么连着，右边列出需要处理的事。子服运行时是绿色，停着是灰色，启动和重启时是黄色，出问题是红色；代理是紫色传送门，数据库是蓝色。网页面板的总览用同一套颜色。右上角可以切换浅色和深色。

> [!NOTE]
> 创建并启动、一键部署都会替你同意 [Minecraft EULA](https://www.minecraft.net/eula)，点确认前会先提示。

### 新建服务器

<picture><source media="(prefers-color-scheme: dark)" srcset="images/create-dark.png"><img src="images/create.png" alt="新建服务器"></picture>

- **四种用途**：大厅、生存服、创造服，或者自己决定。选了用途，游戏模式、难度和地形会先填好，下一步可以逐项改。
- **三种核心**：Paper、Purpur、Leaf，从 1.18.2 到最新的正式版。
- **Java 自动配**：1.21.11 以上用 Java 25，更早的版本会单独下载一份 Java 17 或 21，只给那个子服用。
- **连着建几个**：点“只创建，先不启动”，都建好以后再点一次“一键部署”。

### 导入已有的子服

把整个子服文件夹放进 `servers`，再点“一键部署”，存档和插件都保留。大厅的文件夹叫 `lobby`，其他名字随意，核心要是 Paper 系的 1.13 以上。放之前先把它关掉。

## 工作方式

<p align="center">
  <img src="images/ui/zh-CN/arch.svg" width="100%" alt="工作方式">
</p>

子服只监听 `127.0.0.1`，并且只接受带转发密钥的连接，外人不能绕过代理直接进子服。部署器和面板也管理代理，图里省略了这两条线。

点叉只是把 JMSL 收到右下角，动态内存、优先级调整和定时开放照常工作。从右下角的菜单退出后，服务器继续运行，但这三项会暂停。任务栏图标会显示任务进度，有服务没在运行时会亮红点。

## 一键部署

<picture><source media="(prefers-color-scheme: dark)" srcset="images/deploy-dark.png"><img src="images/deploy.png" alt="一键部署完成"></picture>

<details open>
<summary><b>这一下具体做了什么</b></summary>

| 步骤 | 做什么 |
| --- | --- |
| 检查子服 | 读取每个核心的类型和版本，不支持的会说明原因并停下 |
| 配置代理 | 没有代理就下载 Velocity，写好 `velocity.toml` 并生成转发密钥 |
| 接通基岩版 | 在代理装 Geyser 和 Floodgate |
| 配置子服 | 从 30066 起分配不重复的端口，写好转发设置，装 ViaVersion 和 ViaBackwards |
| 安装环境 | 缺 Java 25 或需要 PostgreSQL 时安装，并放行防火墙 |
| 分配内存 | 按这台机器的配置算出每个子服的内存 |
| 启动 | 按顺序启动数据库、子服、代理和控制面板 |

</details>

- **可以放心重复运行**：已经配好的不动。第一次改动 `velocity.toml`、`server.properties` 这类现有配置前，会在旁边留一份 `.部署前` 备份。
- **正版验证自动选择**：新建代理时，大厅装了 AuthMe 这类登录插件就允许离线玩家进，没装就打开正版验证，防止有人冒用管理员的名字。
- **多线路下载，自动选最快的**：下载前同时测官方、国内外镜像和加速线路的速度，用最快的几条一起分段下。哪条断了、变慢了，就换别的线路接着下；系统代理连不上时改为直连。
- **文件只认官方校验值**：版本号和校验值只从官方接口读，镜像只负责传文件。逐个核对 SHA-256（Purpur 官方只提供 MD5），不一致就换线路，都不一致就不用。

| 下载什么 | 官方 | 镜像和加速 |
| --- | --- | --- |
| Paper、Velocity | PaperMC | FastMirror |
| Purpur | PurpurMC | FastMirror |
| Leaf | GitHub | GitHub 加速 |
| Minecraft 原版服务端 | Mojang | BMCLAPI |
| Java 17、21、25 | Adoptium（GitHub） | 清华、南大镜像，GitHub 加速 |
| PostgreSQL | EnterpriseDB | GitHub 加速 |
| Geyser、Floodgate | GeyserMC | Modrinth |
| ViaVersion、ViaBackwards | GitHub、Hangar | GitHub 加速 |
| JMSL 新版本 | GitHub | GitHub 加速 |

> [!IMPORTANT]
> 大厅用 AuthMe 登录时，代理和**所有子服**都要装 AuthMeVelocity，否则没登录的人能用 `/server` 去别的子服。

## 性能

<picture><source media="(prefers-color-scheme: dark)" srcset="images/performance-dark.png"><img src="images/performance.png" alt="性能页"></picture>

每个子服可以单独选择内存由谁管：

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/mode-1-dark.svg"><img src="images/ui/zh-CN/mode-1-light.svg" width="264" alt="手动: 大小自己填， 一直不变"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/mode-2-dark.svg"><img src="images/ui/zh-CN/mode-2-light.svg" width="264" alt="自动: 每次启动前， 重新算一次"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/mode-3-dark.svg"><img src="images/ui/zh-CN/mode-3-light.svg" width="264" alt="动态内存: 运行中随时伸缩， 不用重启"></picture>
</p>

| | 手动 | 自动 | 动态内存 |
| --- | --- | --- | --- |
| **内存大小** | 自己填 | 每次启动前重新计算 | 运行中随时伸缩，填的是上限 |
| **要不要重启** | 改大小后要 | 下次启动时用新的大小 | 伸缩不用，开关它或改上限要 |
| **垃圾回收** | 启动脚本里写的 | 启动脚本里写的 | ZGC |
| **适合** | 已经调好的服 | 大多数子服 | 几个子服轮流有人、内存紧张的机器 |

新部署的子服默认自动，原来就有的保持手动，不会擅自接管。

<details open>
<summary><b>自动分配怎么算</b></summary>

- 总内存先扣掉系统、数据库、代理和手动的子服，剩下的按插件数、最近一周的在线高峰和实际占用来分。
- 每个子服通常在 2 到 12 GB 之间，只有一个子服时最多 16 GB。变化不到 1 GB 就不改。
- 第一次运行时测 CPU 单核速度，分三档决定默认视距和模拟距离。你自己调低过的不会被抬高。

</details>

<details open>
<summary><b>卡顿时怎么处理</b></summary>

由子服里的 JinkraTune 插件负责，每 10 秒看一次每刻耗时。只对自动管理的子服生效，需要 1.18.2 以上。

| 情况 | 动作 |
| --- | --- |
| 连续两次达到 45 毫秒 | 降一档，先降模拟距离（最低 4），再降视距（最低 5） |
| 达到 60 毫秒 | 一次降两档 |
| 低于 30 毫秒并保持约 2 分钟 | 升一档，先升视距。刚恢复又卡，下次就等更久 |

只改运行中的值，不写配置文件，重启后回到你设的数。

部署器还会调整进程优先级：代理和大厅总是较高，正在卡或人数不少于大厅的子服也会提高；整机 CPU 超过八成时，没人的子服让路。

</details>

<details open>
<summary><b>动态内存的细节</b></summary>

- 部署器每 10 秒按实际占用、在线人数和整机空闲内存算出目标，JinkraTune 据此调整 ZGC 的 `SoftMaxHeapSize`，用不到的内存还给系统。
- 目标不是硬限制，突然不够时子服可以超过它，直到你设的上限。
- 内存紧张时，大厅的目标不低于 4 GB，其他子服不低于 1.5 GB。
- 开启时会改启动脚本，原来的存在 `run.bat.固定内存`，关闭时换回来。
- 需要 1.18.2 以上。

**不适合要大量生成新地形的子服**，例如每局换地图的小游戏。实测生成速度约慢三分之一，这类请用固定内存。

</details>

## 定时开放

给大厅以外的子服各设一段开放时间，按北京时间，精确到分钟。部署器和网页面板共用一份设置，在哪边改都一样。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/hours-1-dark.svg"><img src="images/ui/zh-CN/hours-1-light.svg" width="264" alt="到点开服: 自动启动， 并在大厅公告"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/hours-2-dark.svg"><img src="images/ui/zh-CN/hours-2-light.svg" width="264" alt="关服前提醒: 提前 10、5、1 分钟， 可以延长 30 分钟"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/hours-3-dark.svg"><img src="images/ui/zh-CN/hours-3-light.svg" width="264" alt="先送人再关: 倒计时 10 秒， 玩家回到大厅"></picture>
</p>

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-schedule-dark.png"><img src="images/panel-schedule.png" alt="定时开放"></picture>

1. **到点**：自动启动，并在大厅公告。
2. **关服前 10、5、1 分钟**：提醒子服里的玩家。临时想多玩一会，点“延长 30 分钟”。
3. **结束**：倒计时 10 秒，把玩家送回大厅，再关服。

只在到点那一刻动作：开放时间里手动关掉的不会又打开，时间外手动开着的不会被关。

> [!IMPORTANT]
> JMSL 要一直开着，定时才会执行，收到右下角也行。如果错过了关服时间，重新打开后会补上。

想提前开着子服做准备、又不让玩家进，再给代理装上 [JinkraGate](https://github.com/Jinkra/JinkraGate)：没到开放时间只有管理员能进。

## 连接状态

部署器和网页面板的总览都会显示 Java 版和基岩版玩家现在能不能连上，每 20 秒查一次。

在 `deploy` 文件夹里新建 `address.txt`，只写一行玩家用的地址，例如 `play.example.com`，不用重启。端口和域名解析出来的不一样时写成 `地址:端口`。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/status-1-dark.svg"><img src="images/ui/zh-CN/status-1-light.svg" width="264" alt="已连接: 能从这个地址 找到服务器"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/status-2-dark.svg"><img src="images/ui/zh-CN/status-2-light.svg" width="264" alt="代理没有运行: 重启一次代理， 通常能恢复"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/status-3-dark.svg"><img src="images/ui/zh-CN/status-3-light.svg" width="264" alt="外网进不来: 检查域名、安全组 和端口映射"></picture>
</p>

| 显示 | 意思 |
| --- | --- |
| **已连接** | 能从这个地址找到服务器。没写 `address.txt` 时只查本机 |
| **未连接**，代理没有运行 | 代理没开，或这个入口没有启动，重启一次代理通常能恢复 |
| **未连接**，从外网进不来 | 服务器在运行，但域名、安全组或端口映射有问题 |

- Java 版和游戏一样先查 SRV 记录，再问一次服务器状态，不是只看端口开没开。
- 基岩版只能查到“找得到服务器”，后面的 UDP 连接要用手机真正进一次服才能确认。
- 检查是从服务器自己发起的。少数网络不支持这样绕回来，会误报“未连接”。

## 远程控制面板

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-status-dark.png"><img src="images/panel-status.png" alt="控制面板总览"></picture>

第一次打开时设置自己的账号和密码：

1. 在部署器的总览里点“打开控制面板”。证书是自动生成的，浏览器提示不安全时选“继续访问”。
2. 填账号和密码。设置码会自动填好；没有自动填的话，它在服务器的 `console/data/setup-code.txt` 里。

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-login-dark.png"><img src="images/panel-login.png" alt="登录页"></picture>

> [!TIP]
> 忘记密码时，在服务器上删掉 `console/data/account.json`，刷新页面就能重新设置。修改密码：点面板右上角的头像。

除了控制台，每一页都把所有子服放在一起，不用来回切换。

| 服务器配置：各子服的值并排改 | 权限组：批量分配，可限时 |
| --- | --- |
| <picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-settings-dark.png"><img src="images/panel-settings.png" alt="服务器配置"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-groups-dark.png"><img src="images/panel-groups.png" alt="权限组"></picture> |

<details open>
<summary><b>全部页面</b></summary>

面板给平时管服的人用，手机上也能操作。日常要用的六页放在最上面：

| 页面 | 内容 |
| --- | --- |
| 总览 | 每个子服开没开、谁在玩、什么时候开关，直接启动、重启、关闭；进服地址和连接状态；需要处理的事 |
| 玩家与封禁 | 踢出、封禁、解封 |
| 白名单 | 每个子服一个开关，批量添加和移除 |
| 权限组 | LuckPerms 的组，一次最多改 1000 人，可设 1 分钟到 10 年的期限 |
| OP | 查看、添加、移除 |
| 定时开放 | 设置开放时间，延长 30 分钟 |

维护服务器才用得到的，收在“更多”里：

| 页面 | 内容 |
| --- | --- |
| [登录防护](#登录防护) | 进服前 QQ 群验证，防小号和猜密码；放行、冻结、解绑，查看登录记录 |
| 运行数据 | 每个子服和代理的 TPS、内存、CPU 和曲线，整机资源 |
| 控制台 | 实时日志，按文字和级别筛选，发送命令 |
| 游戏规则 | 按世界修改，立即生效 |
| 服务器配置 | `server.properties` 常用项和代理的介绍、显示人数，标明什么时候生效 |
| 插件 | 所有子服和代理的插件和版本 |
| 配置备份 | 每次改配置前自动备份，每个文件留 40 份，可对比和还原 |
| 操作记录 | 谁在什么时候做了什么，失败的也有 |

权限组页面要求 LuckPerms 使用 PostgreSQL。

</details>

<details open>
<summary><b>安全设计</b></summary>

- **默认不对外**：只监听 `127.0.0.1:8768`，全程 HTTPS。要从外面访问需要自己改设置。
- **第一次设置要设置码**：它只写在服务器的文件里，外人先打开网页也抢不走账号。
- **不存密码原文**：只保存加盐的 PBKDF2-SHA256 结果（60 万轮）。
- **防止猜密码**：连续输错 5 次要等 30 秒，再错等得更久，最长 5 分钟。
- **自动退出**：30 分钟没操作或登录满 8 小时要重新登录。改密码后所有设备都要重新登录。
- **防跨站和重绑定**：只接受设置里列出的访问地址，校验请求来源，限制请求频率。
- **密钥不外露**：端口、RCON、数据库密码和转发密钥不显示，也不能在面板里改。
- **危险操作先确认**：关服、重启、给 OP 等操作要再确认一次；有人在线时先倒计时 10 秒。

</details>

打开方式、对外开放和证书设置见 [控制台使用说明](控制台/使用说明.md)。

### 登录防护

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-guard-dark.png"><img src="images/panel-guard.png" alt="登录防护"></picture>

没有正版验证的服务器，容易被人开小号、猜密码、冒用别人的名字。打开登录防护后，新玩家进服前要先在 QQ 群里发验证码，账号绑定这个 QQ；之后换了省份或运营商，要用绑定的 QQ 再验证一次，也可以只记录不拦。猜密码只限制来源 IP，不锁账号，所以没法用输错密码的办法害别人。

<details open>
<summary><b>怎么开启</b></summary>

**需要**：大厅装了 AuthMe，数据存在 PostgreSQL；代理和大厅都装了 AuthMeVelocity；有一个 QQ 官方机器人，已经加进验证群。

1. 到 [发行版页面](https://github.com/Jinkra/JMSL/releases/latest) 下载 `SlattGuard-Velocity` 和 `SlattGuard-Lobby`，分别放进代理和大厅的 `plugins`，重启代理和大厅。JMSL 安装包里没有这两个插件。
2. 打开 `plugins/slattguard/config.properties`，填好数据库。用 JMSL 自动安装的数据库这样填：

   ```properties
   db.name=jmsl
   db.user=jmsl
   db.password-file=../../deploy/.db-password
   ```

3. 在面板“更多 → 登录防护 → 设置”里填 AppID 和群名称，点“填写”粘贴机器人密钥。
4. 在验证群里 @机器人 发“验证”，回到“概况”点“用这个群”。
5. 机器人显示“正常”后打开开关。没连好时不让打开，避免玩家都进不来。

第 3 步以后都立即生效，不用再重启。已经注册的老玩家也要绑定，可以先设一个“老账号绑定截止日”。群名称会显示给所有连接服务器的人，不要写群号。

</details>

## 数据库

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/data-1-dark.svg"><img src="images/ui/zh-CN/data-1-light.svg" width="264" alt="用到才安装: 有插件要用时， 自动装好并连上"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/data-2-dark.svg"><img src="images/ui/zh-CN/data-2-light.svg" width="264" alt="只给本机用: 只监听 127.0.0.1， 外网连不到"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/data-3-dark.svg"><img src="images/ui/zh-CN/data-3-light.svg" width="264" alt="在线导出: 点一下就备份， 玩家不受影响"></picture>
</p>

玩家的权限组和账号可以存在 PostgreSQL 数据库里，让所有子服共用。没有插件用到时，JMSL 不会安装它，界面上也不显示这一页。

<picture><source media="(prefers-color-scheme: dark)" srcset="images/database-dark.png"><img src="images/database.png" alt="数据库页"></picture>

- **自动安装**：有插件配置成 PostgreSQL 时，部署会装好 PostgreSQL 17，建好数据库和账号，再接上 LuckPerms、AuthMe 和 HuskHomes。开启方法见 [常见问题](#常见问题)。
- **导出备份**：点“导出数据库”，文件存到 `deploy/backups`。平时直接导出，不影响在线玩家；要搬家或关机时，可以勾选先关闭子服。
- **搬到新电脑**：把导出的文件改名为 `import.sql`，放进新电脑的 `deploy`，部署时会自动导入。数据库里已有内容时不会覆盖。

> [!IMPORTANT]
> 导出的只有数据库，不含世界存档。存档在各个子服的文件夹里，要另外备份。

## 端口和文件

| 端口 | 用途 | 对外开放 |
| --- | --- | --- |
| 25565 TCP | Java 版入口 | 需要 |
| 19132 TCP 和 UDP | 基岩版入口 | 要支持基岩版时需要（需内外对等） |
| 30066 起 TCP | 各子服 | 不需要，只监听本机 |
| 8768 TCP | 远程控制面板 | 默认只有本机能打开，如有外部访问需要则需开放 |

| 文件 | 内容 |
| --- | --- |
| `deploy/tuning.json` | 哪些子服自动管理或开了动态内存 |
| `deploy/schedule.json` | 定时开放 |
| `deploy/address.txt` | 玩家用的地址，自己新建，用来检查连接状态 |
| `deploy/backups/` | “停服并导出”导出的文件 |
| `deploy/java/` | 给旧版本子服单独准备的 Java |
| `deploy/launcher.log` | 部署器的操作记录 |
| `console/config.properties` | 面板设置 |
| `console/data/account.json` | 面板的账号，密码是加密过的 |
| `console/backups/` | 面板自动保存的配置备份 |

> [!CAUTION]
> `forwarding.secret`、`deploy/.db-password` 和 `plugins/slattguard/qq-secret.txt` 是密钥，不要发给别人，也不要上传到公开仓库。

## 更新

部署器打开时会检查 GitHub 上的新版，之后每 6 小时一次，也可以点左下角的“检查更新”。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/update-1-dark.svg"><img src="images/ui/zh-CN/update-1-light.svg" width="264" alt="下载并核对: SHA-256 不一致， 就不用"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/update-2-dark.svg"><img src="images/ui/zh-CN/update-2-light.svg" width="264" alt="你来确认: 先看改了什么， 点了才安装"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/update-3-dark.svg"><img src="images/ui/zh-CN/update-3-light.svg" width="264" alt="不停服更新: 只重开 JMSL， 玩家不掉线"></picture>
</p>

1. 有新版时自动下载，也会测速选最快的线路，并和 GitHub 给出的 SHA-256 核对，不一致就不用。
2. 左侧出现“更新”按钮，点开能看到改了什么。**你确认后才安装**，不会自己重启。
3. 部署器关掉再打开，控制面板有变化时断开几秒。子服和代理不停，玩家不会掉线。

设置、`.bat` 和子服里的插件都不会动。旧版留在 `deploy/上一版`，安装中途失败会自动换回来。个别版本还要手动更新子服或代理里的插件，以 [Releases](https://github.com/Jinkra/JMSL/releases) 里的说明为准。

<details open>
<summary><b>从 1.2.0 或更早的版本更新</b></summary>

这些版本还没有检查更新，要手动换一次：

1. 用新包 `deploy` 里的全部文件覆盖原来的，关掉部署器窗口重新打开。不用停服。
2. 关掉控制面板，用新包的 `console/console.jar` 覆盖原来的，再启动面板。

不要覆盖 `servers` 和 `console/config.properties`。

</details>

## 常见问题

<details open>
<summary><b>支持 Forge、Fabric 或原版吗？</b></summary>

不支持。Forge、Fabric、Spigot 和原版核心不能安全地接到代理，部署时会直接提示。请换成 Paper、Purpur 或 Leaf。

</details>

<details open>
<summary><b>没有大厅可以用吗？</b></summary>

可以。没有叫 `lobby` 的文件夹时，会先把识别到的第一个子服当作大厅。

</details>

<details open>
<summary><b>以后怎么加子服？</b></summary>

点“新建服务器”，或把现成的文件夹放进 `servers` 再点“一键部署”。代理正在运行时会自动重载，玩家不会掉线。

</details>

<details open>
<summary><b>怎么让所有子服共用权限组？</b></summary>

每个子服和代理都装 LuckPerms 并启动一次，把它们 `config.yml` 里的 `storage-method` 改成 `postgresql`，再删掉 `deploy/.setup-done`，重新打开部署器。它会装好数据库并填好连接信息。

</details>

<details open>
<summary><b>基岩版连不上？</b></summary>

防火墙、安全组和端口映射都要同时放行 19132 的 **TCP 和 UDP**，只放行 UDP 不够。

</details>

<details open>
<summary><b>提示找不到 Java？</b></summary>

需要 Java 25 以上，新版 Velocity 要求这个版本。删除 `deploy/.setup-done` 后重新打开部署器可以自动安装，也可以在 `deploy/find-java.bat` 里指定路径。

</details>

## 已知限制

- 检查更新要能连上 GitHub，版本号和校验值只从那里读，加速线路只用来下载安装包。连不上时不影响其他功能，可以手动下载更新。
- 自动安装 Java 和 PostgreSQL 还没有在全新的机器上测试过。
- `JMSL.exe` 没有代码签名，第一次打开时 Windows 可能提示“未知发布者”。点“更多信息”再点“仍要运行”，或改用 `start-all.bat`。
- 1.18 以下的核心不会自动配 Java，可能要自己写 `run.bat` 指定旧版。文件夹里已有启动脚本时，部署器会沿用。
- CPU 分档的界线只用一台机器校准过。云服务器上如果不合适，在“性能配置”页改为手动。
- 数据库相关功能只支持本机的 PostgreSQL。

## 从源码编译

<details open>
<summary><b>编译步骤、目录说明</b></summary>

需要 Windows 和 JDK 25 以上。JDK 装在 `C:\Program Files\Eclipse Adoptium`，或放在仓库根目录的 `openjdk-26`。

仓库里不含第三方文件，先按下面的位置放好：

| 放到 | 从哪里来 |
| --- | --- |
| `server/servers/lobby/libraries/` | 启动过一次的 Leaf 或 Paper 1.21.11 生成的 `libraries` 文件夹 |
| `server/servers/lobby/libraries/org/postgresql/postgresql/42.7.5/postgresql-42.7.5.jar` | [Maven Central](https://repo1.maven.org/maven2/org/postgresql/postgresql/42.7.5/)，服务端核心不自带 |
| `server/velocity-4.4.1-1.jar` | [Velocity](https://papermc.io/downloads/velocity) 4.4.1 |

然后依次运行：

```powershell
powershell -ExecutionPolicy Bypass -File 控制台\build.ps1
powershell -ExecutionPolicy Bypass -File 部署器\build.ps1
```

成品在 `部署器\dist\JMSL`，整个文件夹复制到服务器就能用。

**只想看界面**：双击 `部署器/` 里的三个“部署器预览”，或运行 `python3 控制台/preview/build.py` 生成面板的预览页。全部是示例数据，不会碰到任何服务器。

### 目录

| 路径 | 内容 |
| --- | --- |
| [`部署器/`](部署器) | 窗口程序，PowerShell 5.1 加 WPF。见 [使用说明](部署器/使用说明.md) |
| [`部署器/exe/`](部署器/exe) | `JMSL.exe` 的源码和图标，用 Windows 自带的编译器编译 |
| [`部署器/tune-plugin/`](部署器/tune-plugin) | JinkraTune，子服插件：卡顿时调视距，伸缩内存 |
| [`控制台/`](控制台) | 远程控制面板，Java，只依赖 Gson 和 PostgreSQL 驱动。见 [使用说明](控制台/使用说明.md) |
| [`控制台/proxy-plugin/`](控制台/proxy-plugin) | JinkraConsole，代理插件：执行面板和部署器发给代理的命令，不开端口 |
| [`控制台/test/`](控制台/test) | 面板的登录、权限和功能测试 |

</details>

## 反馈

遇到问题请提 [Issue](https://github.com/Jinkra/JMSL/issues)，附上 Windows 版本、核心和版本，以及 `deploy/launcher.log` 里相关的几行。发之前先删掉密码、密钥和玩家的 IP。

## 许可证

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/may-dark.svg"><img src="images/ui/zh-CN/may-light.svg" width="400" alt="你可以: 免费使用，包括有收入的服务器；改设置和生成的启动脚本；查看源码，原样编译给自己用；发截图、视频和教程"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-CN/not-dark.svg"><img src="images/ui/zh-CN/not-light.svg" width="400" alt="你不可以: 修改、二次开发或做衍生版；把代码和界面用到别的项目；更换名字、标志或作者署名；转售、转载或重新上传"></picture>
</p>

**版权所有 © 2026 Jinkra，保留所有权利。** JMSL 是专有软件，不是开源软件。源码公开只供查看和核对，下载、安装或使用 JMSL 就表示你同意 [许可协议](LICENSE)。

**你可以**

1. 在自己拥有或管理的电脑和服务器上免费安装、运行，数量不限，包括有收入的服务器。
2. 修改 JMSL 的设置，以及它为你的服务器生成的配置和启动脚本。
3. 查看源码，用于学习、核对安全性或报告问题。
4. 不作修改地编译源码，只供自己使用；为自己备份。
5. 发布截图、视频、教程和评价，并链接到本仓库。

**没有作者的书面许可，你不可以**

1. 修改、改编 JMSL，或以它为基础做二次开发、制作衍生作品。
2. 把代码、界面、图片或文档的全部或一部分用到别的项目。
3. 重新发布、上传或镜像，改过的和没改过的都不行。想分享请给本仓库的链接。
4. 出售、出租、转授权，或打包进收费的产品和服务。
5. 去掉或更换名字、标志、版权声明和作者署名，或说成是别人做的。
6. 用 JMSL、JinkraTune、JinkraConsole 的名字或标志给自己的产品、服务或服务器命名。
7. 反编译或绕过安全措施，法律明确允许的情况除外。
8. 用它或它的源码制作功能相近的竞争产品。

**其他**

- 你的服务器、存档、配置和玩家数据都属于你。
- 违反协议时，使用权自动终止。
- 本软件按“现状”提供，不作任何保证。在法律允许的范围内，作者不对存档丢失等损失负责，请自己做好备份。
- 随附或下载的第三方组件适用它们自己的许可证。JMSL 不是 Minecraft 官方产品，与 Mojang 和 Microsoft 没有关联。

这里是摘要，以 [许可协议全文](LICENSE) 为准。需要其他授权，请提 [Issue](https://github.com/Jinkra/JMSL/issues) 联系作者。

<p align="center">© Made by <a href="https://github.com/Jinkra">Jinkra</a></p>
