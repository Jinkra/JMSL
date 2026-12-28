# JMSL · Jinkra Minecraft Server Launcher

Windows 上的 Minecraft 群组服部署器：把子服放进 `servers` 文件夹，点一次“一键部署”，自动搭好代理、端口、跨版本和基岩版互通。另带一个网页远程控制面板。

![部署器总览](部署器/界面截图.png)

## 能做什么

- **一键部署**：自动识别子服，名叫 `lobby` 的文件夹是大厅。下载 Velocity、Geyser、Floodgate、ViaVersion、ViaBackwards 并核对 SHA-256，配置转发密钥和端口，按顺序启动。可以反复运行，已经配好的不动。
- **自动优化**：按 CPU 单核速度、内存、插件数和在线高峰分配每个子服的内存与视距；卡顿时自动降低模拟距离和视距，空闲后恢复；按负载调整进程优先级。
- **动态内存**：每个子服按实际占用和在线人数伸缩内存，不用重启。
- **定时开放**：给大厅以外的子服设一段开放时间，到点自动启动，关服前提醒玩家并送回大厅。
- **日常管理**：启动、关闭、重启、日志、命令。重启子服时玩家先被送到大厅，启动好再送回来。
- **数据库**：停服保存并导出 PostgreSQL。
- **远程控制面板**：控制台、定时开放、玩家与封禁、白名单、权限组、OP、游戏规则、配置、插件、备份、操作记录，支持多个子服。

## 要求

- Windows 10、11 或 Windows Server，64 位。缺 Java 25 时会自动安装。
- 子服核心是 Paper 系（Paper、Purpur、Leaf 等），1.13 以上。不支持 Forge、Fabric、Spigot 和原版核心。
- 首次部署要联网。

## 目录

| 路径 | 内容 |
| --- | --- |
| `部署器/` | 窗口程序（PowerShell 5.1 + WPF）和自动优化插件 JinkraTune，见 [使用说明](部署器/使用说明.md) |
| `控制台/` | 网页面板（Java）和代理插件 JinkraConsole，见 [使用说明](控制台/使用说明.md) |

想先看界面，双击 `部署器/` 里的三个“部署器预览”，全部是示例数据，不会碰到任何服务器。

## 编译

需要 JDK 25 以上。编译时要用到两样不在仓库里的文件，请自己放好：

- `slatt/servers/lobby/libraries`：启动过一次的 Leaf 或 Paper 1.21.11 服务端生成的依赖文件夹
- `slatt/velocity-4.4.1-1.jar`：[Velocity](https://papermc.io/downloads/velocity) 4.4.1

然后依次运行：

```powershell
powershell -ExecutionPolicy Bypass -File 控制台\build.ps1
powershell -ExecutionPolicy Bypass -File 部署器\build.ps1
```

成品在 `部署器\dist\SLATT团队服务器部署器`，整个文件夹复制到服务器，按里面的 `使用说明.txt` 操作。

## 要知道的

- 网页面板目前只接 slatt.cn 的登录，只有站务账号能进。用在别处要改 `控制台/src/cn/slatt/console/Sso.java`。部署器本身不需要登录。
- 按 CPU 单核速度分档的界线只用一台机器校准过，云服务器上可以在“性能”页改为手动。
- 大厅用 AuthMe 登录时，代理和所有子服都要装 AuthMeVelocity，否则没登录的人能去别的子服。

© Made by [Jinkra](https://jinkra.slatt.cn)
