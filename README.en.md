<p align="center">
  <img src="images/ui/en/hero.svg" width="100%" alt="JMSL: pick your server software, click once, and your network is up">
</p>

<p align="center">
  <a href="README.md">简体中文</a> · <b>English</b> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <a href="https://github.com/Jinkra/JMSL/releases/latest"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/btn-download-dark.svg"><img src="images/ui/en/btn-download-light.svg" width="200" alt="Download"></picture></a>
  <a href="https://jmsl.slatt.cn/en/"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/btn-site-dark.svg"><img src="images/ui/en/btn-site-light.svg" width="200" alt="Website"></picture></a>
  <a href="#quick-start"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/btn-start-dark.svg"><img src="images/ui/en/btn-start-light.svg" width="200" alt="Quick start"></picture></a>
  <a href="https://github.com/Jinkra/JMSL/issues"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/btn-issue-dark.svg"><img src="images/ui/en/btn-issue-light.svg" width="200" alt="Get help"></picture></a>
</p>

<p align="center">
  <a href="https://github.com/Jinkra/JMSL/releases/latest"><img src="https://img.shields.io/github/v/release/Jinkra/JMSL?label=version&color=ffda4d&labelColor=141413&style=flat-square" alt="version"></a>
  <a href="https://github.com/Jinkra/JMSL/releases"><img src="https://img.shields.io/github/downloads/Jinkra/JMSL/total?label=downloads&color=63d392&labelColor=141413&style=flat-square" alt="downloads"></a>
  <a href="#license"><img src="https://img.shields.io/static/v1?message=proprietary&label=license&color=ff4d29&labelColor=141413&style=flat-square" alt="license"></a>
  <a href="https://github.com/Jinkra/JMSL/commits/main"><img src="https://img.shields.io/static/v1?label=maintained&message=actively%20updated&color=238636&labelColor=141413&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCIgZmlsbD0ibm9uZSIgc3Ryb2tlPSIjZmZmIiBzdHJva2Utd2lkdGg9IjIuMiIgc3Ryb2tlLWxpbmVjYXA9InJvdW5kIiBzdHJva2UtbGluZWpvaW49InJvdW5kIj48cGF0aCBkPSJNMTIgMi41IDQgNS42djUuOWMwIDQuOSAzLjMgOC4zIDggMTAgNC43LTEuNyA4LTUuMSA4LTEwVjUuNnoiLz48cGF0aCBkPSJNOC4zIDEybDIuNiAyLjYgNC44LTUiLz48L3N2Zz4%3D&style=flat-square" alt="maintained: actively updated"></a>
</p>

JMSL sets up a Minecraft server network on Windows. It installs the Velocity proxy, assigns ports, adds cross-version and Bedrock support, and starts everything in order. After that, you use it for power, memory, opening hours and remote management.

<p align="center">
  <a href="#one-click-deploy"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/scene-deploy-dark.svg"><img src="images/ui/en/scene-deploy-light.svg" width="400" alt="One-click deploy: Downloads server software and Java, then sets up the proxy, ports and firewall"></picture></a>
  <a href="#performance"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/scene-memory-dark.svg"><img src="images/ui/en/scene-memory-light.svg" width="400" alt="Memory and performance: Resizes memory with no restart, and lowers view distance under lag"></picture></a>
  <a href="#scheduled-hours"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/scene-schedule-dark.svg"><img src="images/ui/en/scene-schedule-light.svg" width="400" alt="Scheduled hours: Opens on time, warns before closing, and returns players to the lobby first"></picture></a>
  <a href="#remote-panel"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/scene-restart-dark.svg"><img src="images/ui/en/scene-restart-light.svg" width="400" alt="Smooth restarts: Players wait in the lobby and are sent back once the server is ready"></picture></a>
  <a href="#connection-check"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/scene-connection-dark.svg"><img src="images/ui/en/scene-connection-light.svg" width="400" alt="Connection check: Shows whether Java and Bedrock players can join, and why if they can’t"></picture></a>
  <a href="#remote-panel"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/scene-panel-dark.svg"><img src="images/ui/en/scene-panel-light.svg" width="400" alt="Remote panel: Manage servers, players, ranks, settings and backups in your browser"></picture></a>
</p>

<p align="center">
  <a href="#how-it-works"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/nav-how-dark.svg"><img src="images/ui/en/nav-how-light.svg" width="130" alt="How it works"></picture></a>
  <a href="#ports-and-files"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/nav-ports-dark.svg"><img src="images/ui/en/nav-ports-light.svg" width="130" alt="Ports and files"></picture></a>
  <a href="#updating"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/nav-update-dark.svg"><img src="images/ui/en/nav-update-light.svg" width="130" alt="Updating"></picture></a>
  <a href="#faq"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/nav-faq-dark.svg"><img src="images/ui/en/nav-faq-light.svg" width="130" alt="FAQ"></picture></a>
  <a href="#known-limits"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/nav-limits-dark.svg"><img src="images/ui/en/nav-limits-light.svg" width="130" alt="Known limits"></picture></a>
  <a href="#license"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/nav-license-dark.svg"><img src="images/ui/en/nav-license-light.svg" width="130" alt="License"></picture></a>
</p>

> [!NOTE]
> The launcher and the panel are currently in **Simplified Chinese only**. This page gives the Chinese label next to each button, so you can match it on screen.

## Quick start

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/step-1-dark.svg"><img src="images/ui/en/step-1-light.svg" width="264" alt="1. Download and unzip: Extract everything first. Don’t run it from the zip"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/step-2-dark.svg"><img src="images/ui/en/step-2-light.svg" width="264" alt="2. Create a server: Open JMSL.exe, then choose the software and version"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/step-3-dark.svg"><img src="images/ui/en/step-3-light.svg" width="264" alt="3. Create and start: Download, setup, launch: JMSL does the rest"></picture>
</p>

**You need** 64-bit Windows 10, 11 or Windows Server, and an internet connection. The server jar and Java are downloaded for you.

1. Download `JMSL-<version>.zip` from [Releases](https://github.com/Jinkra/JMSL/releases/latest) and **extract all of it**. Don't run it from inside the zip.

   ```text
   JMSL/
   ├─ JMSL.exe                     ← open this
   ├─ start-all.bat                ← fallback, if antivirus blocks the exe
   ├─ deploy/
   ├─ console/
   └─ servers/                     ← your servers live here
   ```

2. Double-click `JMSL.exe`, click **New server** (新建服务器), and choose a purpose, server software and game version.
3. Review it and click **Create and start** (创建并启动). JMSL carries on with the [one-click deploy](#one-click-deploy). If Java 25 is missing, Windows asks once for administrator permission to install it.

Java players then join at `your-address:25565`, and Bedrock players use port `19132`. On a cloud server, also open **TCP 25565** and **both TCP and UDP 19132** in the security group.

To see on the overview whether players can join, put your public address in `deploy/address.txt`. See [Connection check](#connection-check).

<picture><source media="(prefers-color-scheme: dark)" srcset="images/home-dark.png"><img src="images/home.png" alt="Launcher overview"></picture>

The overview draws how players, the proxy, your servers and the database are connected right now, and lists anything that needs attention. Servers are green when running, gray when stopped, yellow while starting or restarting, and red when something is wrong. The proxy is a purple portal and the database is blue. The web panel uses the same colors. Switch between light and dark at the top right.

> [!NOTE]
> Creating and starting a server, or deploying, accepts the [Minecraft EULA](https://www.minecraft.net/eula) for you. JMSL tells you before you confirm.

### Create a server

<picture><source media="(prefers-color-scheme: dark)" srcset="images/create-dark.png"><img src="images/create.png" alt="New server page"></picture>

- **Four purposes:** lobby (大厅), survival (生存服), creative (创造服) or your own choice (自己决定). Each one fills in the game mode, difficulty and terrain, and you can change them on the next page.
- **Three kinds of server software:** Paper, Purpur and Leaf, from 1.18.2 to the latest stable release.
- **The right Java:** 1.21.11 and newer use Java 25. For older versions JMSL downloads a separate Java 17 or 21 that only that server uses.
- **Several in a row:** click **Create only** (只创建，先不启动) for each one, then deploy them all at once.

### Import a server you already have

Put its whole folder in `servers` and click **Deploy** (一键部署). Worlds and plugins are kept. Name the lobby folder `lobby`; the others can have any name. It must run Paper-based software, version 1.13 or newer. Stop that server first.

## How it works

<p align="center">
  <img src="images/ui/en/arch.svg" width="100%" alt="How it works">
</p>

The servers listen on `127.0.0.1` only and accept only connections that carry the forwarding secret, so nobody can get around the proxy. The launcher and the panel also manage the proxy; the diagram leaves those two lines out.

Closing the window only sends JMSL to the system tray, where dynamic memory, priority changes and scheduled hours keep working. If you exit from the tray menu, servers keep running but those three pause. The taskbar icon shows task progress, and a red dot when something isn't running.

## One-click deploy

<picture><source media="(prefers-color-scheme: dark)" srcset="images/deploy-dark.png"><img src="images/deploy.png" alt="Deploy finished"></picture>

<details open>
<summary><b>What that one click does</b></summary>

| Step | What happens |
| --- | --- |
| Check servers | Reads the type and version of each jar. If one isn't supported, it says why and stops |
| Set up the proxy | Downloads Velocity if there is none, writes `velocity.toml` and creates a forwarding secret |
| Add Bedrock support | Installs Geyser and Floodgate on the proxy |
| Set up each server | Assigns unique ports from 30066 up, writes the forwarding settings, installs ViaVersion and ViaBackwards |
| Install what's missing | Installs Java 25, and PostgreSQL if needed, and opens the firewall |
| Assign memory | Works out memory for each server from this machine's hardware |
| Start | Starts the database, servers, proxy and panel in order |

</details>

- **Safe to run again.** Anything already set up is left alone. Before changing an existing file such as `velocity.toml` or `server.properties` for the first time, JMSL saves a copy next to it ending in `.部署前`.
- **Online mode is chosen for you.** For a new proxy, offline players are allowed only if the lobby has a login plugin such as AuthMe. Otherwise online mode is turned on, so nobody can pose as an admin.
- **Several download sources, fastest wins**: before each download JMSL measures the official source, mirrors in and outside China and accelerated relays at the same time, then fetches pieces from the fastest few together. If one drops or slows down, the others take over; if the system proxy fails, it connects directly.
- **Only official checksums count**: versions and checksums are read only from the official APIs, and mirrors just carry the file. Every file is checked against SHA-256 (Purpur only publishes MD5). On a mismatch JMSL tries another source, and if none match the file is not used.

| Download | Official | Mirrors and relays |
| --- | --- | --- |
| Paper, Velocity | PaperMC | FastMirror |
| Purpur | PurpurMC | FastMirror |
| Leaf | GitHub | GitHub relays |
| Minecraft vanilla server | Mojang | BMCLAPI |
| Java 17, 21, 25 | Adoptium (GitHub) | Tsinghua and Nanjing University mirrors, GitHub relays |
| PostgreSQL | EnterpriseDB | GitHub relays |
| Geyser, Floodgate | GeyserMC | Modrinth |
| ViaVersion, ViaBackwards | GitHub, Hangar | GitHub relays |
| New JMSL versions | GitHub | GitHub relays |

> [!IMPORTANT]
> If the lobby uses AuthMe, install AuthMeVelocity on the proxy and on **every server**. Without it, players who haven't logged in can use `/server` to reach other servers.

## Performance

<picture><source media="(prefers-color-scheme: dark)" srcset="images/performance-dark.png"><img src="images/performance.png" alt="Performance page"></picture>

Choose for each server who manages its memory:

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/mode-1-dark.svg"><img src="images/ui/en/mode-1-light.svg" width="264" alt="Manual: You set the size, and it stays there"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/mode-2-dark.svg"><img src="images/ui/en/mode-2-light.svg" width="264" alt="Auto: Worked out again before each start"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/mode-3-dark.svg"><img src="images/ui/en/mode-3-light.svg" width="264" alt="Dynamic: Grows and shrinks with no restart"></picture>
</p>

| | Manual (手动) | Auto (自动) | Dynamic (动态内存) |
| --- | --- | --- | --- |
| **Size** | You set it | Recalculated before each start | Changes while running. Your number is the maximum |
| **Restart needed** | After changing the size | New size applies at the next start | Not for resizing. Only to turn it on or off, or to change the maximum |
| **Garbage collector** | From your start script | From your start script | ZGC |
| **Good for** | Servers you've already tuned | Most servers | Servers that are busy at different times, or machines short on memory |

Newly deployed servers start on Auto. Servers you already had stay on Manual.

<details open>
<summary><b>How Auto splits memory</b></summary>

- It sets aside memory for Windows, the database, the proxy and manual servers. The rest is split by plugin count, peak players over the last week and actual use.
- Each server usually gets 2 to 12 GB, or up to 16 GB if it's the only one. Changes under 1 GB are skipped.
- On the first run it measures single-core CPU speed and picks one of three levels for the default view and simulation distance. It never raises a value you lowered yourself.

</details>

<details open>
<summary><b>What happens under lag</b></summary>

The JinkraTune plugin on each server checks the tick time every 10 seconds. It only acts on servers set to Auto, and needs 1.18.2 or newer.

| Tick time | Action |
| --- | --- |
| 45 ms or more, twice in a row | One step down: simulation distance first (minimum 4), then view distance (minimum 5) |
| 60 ms or more | Two steps at once |
| Under 30 ms for about 2 minutes | One step up, view distance first. If lag returns right away, it waits longer next time |

Only the running values change. Nothing is written to your config, and a restart brings your own numbers back.

The launcher also adjusts process priority. The proxy and lobby always run higher, as do servers that are lagging or have at least as many players as the lobby. When total CPU is above 80%, empty servers give way.

</details>

<details open>
<summary><b>More about dynamic memory</b></summary>

- Every 10 seconds the launcher works out a target from actual use, players online and free memory. JinkraTune then adjusts ZGC's `SoftMaxHeapSize`, and unused memory goes back to Windows.
- The target isn't a hard limit. A server can go over it when it suddenly needs more, up to the maximum you set.
- When memory is tight, the target stays at 4 GB or more for the lobby and 1.5 GB or more for the others.
- Turning it on edits the start script. The original is kept as `run.bat.固定内存` and restored when you turn it off.
- Needs 1.18.2 or newer.

**Don't use it on servers that generate a lot of new terrain**, such as minigames with a new map each round. In our tests, generation was about a third slower. Use a fixed size there.

</details>

## Scheduled hours

Give any server except the lobby its own opening hours, to the minute, in **Beijing time (UTC+8)**. The launcher and the panel share the same settings.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/hours-1-dark.svg"><img src="images/ui/en/hours-1-light.svg" width="264" alt="Opens on time: Starts by itself and tells the lobby"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/hours-2-dark.svg"><img src="images/ui/en/hours-2-light.svg" width="264" alt="Warns players: 10, 5 and 1 minutes before closing"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/hours-3-dark.svg"><img src="images/ui/en/hours-3-light.svg" width="264" alt="Closes gently: 10-second countdown, then back to the lobby"></picture>
</p>

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-schedule-dark.png"><img src="images/panel-schedule.png" alt="Scheduled hours"></picture>

1. **Opening time:** the server starts and the lobby gets an announcement.
2. **10, 5 and 1 minutes before closing:** players on that server are warned. To keep it open, click **Extend 30 minutes** (延长 30 分钟).
3. **Closing time:** a 10-second countdown, then players go back to the lobby and the server stops.

It only acts at those exact times. A server you stop during its hours stays stopped, and one you start outside them stays on.

> [!IMPORTANT]
> Keep JMSL running, or the schedule won't run. The system tray is fine. If it misses a closing time, it catches up when you open it again.

To start a server early without letting players in, add [JinkraGate](https://github.com/Jinkra/JinkraGate) to the proxy. Before opening time, only admins can join.

## Connection check

The overview in both the launcher and the panel shows whether Java and Bedrock players can join. It checks every 20 seconds.

Create `address.txt` in the `deploy` folder with one line: the address players use, such as `play.example.com`. No restart needed. If the port differs from what the domain resolves to, write `address:port`.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/status-1-dark.svg"><img src="images/ui/en/status-1-light.svg" width="264" alt="Connected: The server is found at your address"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/status-2-dark.svg"><img src="images/ui/en/status-2-light.svg" width="264" alt="Proxy not running: Restarting the proxy usually fixes it"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/status-3-dark.svg"><img src="images/ui/en/status-3-light.svg" width="264" alt="Blocked from outside: Check the domain, security group and port forwarding"></picture>
</p>

| Status | Meaning |
| --- | --- |
| **Connected** (已连接) | The server can be found at that address. Without `address.txt`, only this machine is checked |
| **Not connected** (未连接), proxy not running | The proxy is off, or this entry point didn't start. Restarting the proxy usually fixes it |
| **Not connected** (未连接), unreachable from outside | The server is running, but the domain, security group or port forwarding is wrong |

- For Java it looks up the SRV record and then asks for the server status, as the game does. It doesn't just test the port.
- For Bedrock it can only tell that the server can be found. Join once from a phone to confirm the rest of the UDP connection.
- The check runs from the server itself. A few networks can't loop back this way and wrongly show "Not connected".

## Remote panel

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-status-dark.png"><img src="images/panel-status.png" alt="Panel overview"></picture>

The first time you open it, you choose your own username and password:

1. On the launcher's overview, click **Open control panel** (打开控制面板). The certificate is self-made, so your browser will warn you. Choose to continue.
2. Enter a username and password. The setup code is filled in for you. If it isn't, find it on the server in `console/data/setup-code.txt`.

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-login-dark.png"><img src="images/panel-login.png" alt="Login page"></picture>

> [!TIP]
> Forgot the password? Delete `console/data/account.json` on the server and refresh the page to set a new one. To change it, click your avatar at the top right of the panel.

Every page except the console shows all servers together, so you don't have to switch between them.

| Server settings, side by side | Permission groups, in bulk and with time limits |
| --- | --- |
| <picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-settings-dark.png"><img src="images/panel-settings.png" alt="Server settings"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-groups-dark.png"><img src="images/panel-groups.png" alt="Permission groups"></picture> |

<details open>
<summary><b>All pages</b></summary>

The panel is made for whoever runs the server day to day, and it works on phones. The six everyday pages sit at the top:

| Page | What's there |
| --- | --- |
| Overview (总览) | Which servers are open, who is playing and when each one opens or closes. Start, restart and stop from here. Also shows the join address, connection status and anything that needs attention |
| Players and bans (玩家与封禁) | Kick, ban, unban |
| Whitelist (白名单) | One switch per server, add and remove in bulk |
| Permission groups (权限组) | LuckPerms groups, up to 1,000 players at a time, lasting from 1 minute to 10 years |
| OP | View, add, remove |
| Scheduled hours (定时开放) | Set opening hours, extend by 30 minutes |

Pages you only need for maintenance are under **More** (更多):

| Page | What's there |
| --- | --- |
| [Login protection](#login-protection) (登录防护) | QQ group check before joining, against alts and password guessing. Let players in, freeze, unlink, view login records |
| Live data (运行数据) | TPS, memory, CPU and graphs for every server and the proxy, plus whole-machine usage |
| Console (控制台) | Live log, filters by text and level, send commands |
| Game rules (游戏规则) | Per world, applied at once |
| Server settings (服务器配置) | Common `server.properties` options, plus the proxy's description and player count. Shows when each change takes effect |
| Plugins (插件) | Plugins and versions on every server and the proxy |
| Config backups (配置备份) | Saved before every change, 40 copies per file, with compare and restore |
| Activity log (操作记录) | Who did what and when, including failures |

The permission groups page needs LuckPerms to use PostgreSQL.

</details>

<details open>
<summary><b>Security</b></summary>

- **Closed by default.** It listens on `127.0.0.1:8768` only, always over HTTPS. Outside access is something you turn on yourself.
- **First setup needs a code.** The code exists only in a file on the server, so a stranger who opens the page first can't take the account.
- **No plain-text passwords.** Only a salted PBKDF2-SHA256 result is stored (600,000 rounds).
- **Guessing is slowed down.** After 5 wrong tries you wait 30 seconds, then longer each time, up to 5 minutes.
- **Automatic logout.** You sign in again after 30 idle minutes or 8 hours. Changing the password signs out every device.
- **Cross-site and rebinding protection.** Only the addresses you list are accepted, request origins are checked and request rates are limited.
- **Secrets stay hidden.** Ports, RCON, the database password and the forwarding secret are never shown and can't be changed in the panel.
- **Risky actions ask first.** Stopping, restarting and giving OP need a second confirmation. With players online, there's a 10-second countdown.

</details>

For ways to open it, outside access and certificates, see the [panel guide](控制台/使用说明.md) (Chinese).

### Login protection

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-guard-dark.png"><img src="images/panel-guard.png" alt="Login protection"></picture>

Servers without Mojang authentication attract alt accounts, password guessing and people using someone else's name. With login protection on, new players post a code in your QQ group before they can join, and the account is tied to that QQ user. If they later join from another province or internet provider, they verify again with the same QQ, or you can have it only logged. Password guessing limits the source IP and never locks the account, so nobody can lock out another player by typing wrong passwords.

It relies on QQ groups and Chinese IP regions, so it's mainly useful for communities in mainland China.

<details open>
<summary><b>How to turn it on</b></summary>

**You need** AuthMe in the lobby with its data in PostgreSQL, AuthMeVelocity on both the proxy and the lobby, and an official QQ bot that is already in your group.

1. Download `SlattGuard-Velocity` and `SlattGuard-Lobby` from the [release page](https://github.com/Jinkra/JMSL/releases/latest), put them in the `plugins` folders of the proxy and the lobby, and restart both. They aren't in the JMSL package.
2. Open `plugins/slattguard/config.properties` and fill in the database. For the one JMSL installs:

   ```properties
   db.name=jmsl
   db.user=jmsl
   db.password-file=../../deploy/.db-password
   ```

3. In the panel, go to **More** (更多) → **Login protection** (登录防护) → **Settings** (设置). Enter the AppID and a group name, then paste the bot secret under 填写.
4. Mention the bot in the group with the word `验证`, go back to **Overview** (概况) and choose 用这个群.
5. Turn the switch on once the bot shows 正常. The panel refuses while the bot isn't ready, so players don't get locked out.

From step 3 on, changes apply at once without a restart. Existing players have to link a QQ account too; you can set a deadline for them first. Everyone who connects can see the group name, so don't put the group number in it.

</details>

## Database

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/data-1-dark.svg"><img src="images/ui/en/data-1-light.svg" width="264" alt="Only when needed: Installed and connected if a plugin uses it"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/data-2-dark.svg"><img src="images/ui/en/data-2-light.svg" width="264" alt="This machine only: Listens on 127.0.0.1, closed to the internet"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/data-3-dark.svg"><img src="images/ui/en/data-3-light.svg" width="264" alt="Export while live: One click to back up, players aren’t affected"></picture>
</p>

Ranks and player accounts can live in a PostgreSQL database that every server shares. If no plugin uses it, JMSL doesn't install it and hides this page.

<picture><source media="(prefers-color-scheme: dark)" srcset="images/database-dark.png"><img src="images/database.png" alt="Database page"></picture>

- **Installed for you.** When a plugin is set to PostgreSQL, deploying installs PostgreSQL 17, creates the database and account, and connects LuckPerms, AuthMe and HuskHomes. See the [FAQ](#faq) for how to turn it on.
- **Backups.** Click **Export database** (导出数据库) to save a file in `deploy/backups`. Online players aren't affected. Before a move or shutdown, you can choose to stop the servers first.
- **Moving to a new computer.** Rename the exported file to `import.sql` and put it in `deploy` on the new computer. It's imported when you deploy. A database that already has data is never overwritten.

> [!IMPORTANT]
> The export contains only the database, not your worlds. Worlds are in each server's folder and need their own backup.

## Ports and files

| Port | Used for | Open to the internet |
| --- | --- | --- |
| 25565 TCP | Java players | Yes |
| 19132 TCP and UDP | Bedrock players | Yes, if you want Bedrock |
| 30066 and up, TCP | Each server | No, this machine only |
| 8768 TCP | Remote panel | This machine only by default |

<details open>
<summary><b>Where things are stored</b></summary>

| File | Contents |
| --- | --- |
| `deploy/tuning.json` | Which servers use Auto or dynamic memory |
| `deploy/schedule.json` | Scheduled hours |
| `deploy/address.txt` | The address players use. You create this one for the connection check |
| `deploy/backups/` | Database exports |
| `deploy/java/` | Separate Java for servers on older versions |
| `deploy/launcher.log` | What the launcher has done |
| `console/config.properties` | Panel settings |
| `console/data/account.json` | Panel account, with the password hashed |
| `console/backups/` | Config backups made by the panel |

</details>

> [!CAUTION]
> `forwarding.secret`, `deploy/.db-password` and `plugins/slattguard/qq-secret.txt` are secrets. Don't send them to anyone or upload them to a public repository.

## Updating

The launcher checks GitHub when it opens and every 6 hours after that. You can also click **Check for updates** (检查更新) at the bottom left.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/update-1-dark.svg"><img src="images/ui/en/update-1-light.svg" width="264" alt="Download and check: Rejected if the SHA-256 doesn’t match"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/update-2-dark.svg"><img src="images/ui/en/update-2-light.svg" width="264" alt="You confirm: See what changed before it installs"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/update-3-dark.svg"><img src="images/ui/en/update-3-light.svg" width="264" alt="Servers stay up: Only JMSL reopens, players stay connected"></picture>
</p>

1. A new version is downloaded and compared with the SHA-256 published on GitHub. If it doesn't match, it isn't used.
2. An **Update** (更新) button appears on the left and shows what changed. **Nothing is installed until you confirm.**
3. The launcher closes and reopens. If the panel changed too, it drops for a few seconds. Servers and the proxy keep running, and players stay connected.

Your settings, `.bat` files and server plugins aren't touched. The old version is kept in `deploy/上一版` and restored if the update fails. Some versions also need a plugin replaced by hand; the [release notes](https://github.com/Jinkra/JMSL/releases) say so.

<details open>
<summary><b>Updating from 1.2.0 or older</b></summary>

These versions can't check for updates yet, so replace the files by hand once:

1. Copy everything from the new package's `deploy` folder over the old one, then close and reopen the launcher. Servers can keep running.
2. Stop the panel, replace `console/console.jar` with the new one, and start the panel again.

Don't overwrite `servers` or `console/config.properties`.

</details>

## FAQ

<details open>
<summary><b>Does it support Forge, Fabric or vanilla?</b></summary>

No. Forge, Fabric, Spigot and vanilla can't be connected to the proxy safely, and JMSL tells you so when you deploy. Use Paper, Purpur or Leaf.

</details>

<details open>
<summary><b>Can I use it without a lobby?</b></summary>

Yes. If there's no folder named `lobby`, the first server found acts as the lobby.

</details>

<details open>
<summary><b>How do I add a server later?</b></summary>

Click **New server**, or put an existing folder in `servers` and click Deploy. A running proxy reloads by itself, and players stay connected.

</details>

<details open>
<summary><b>How do I share permission groups across servers?</b></summary>

Install LuckPerms on every server and the proxy, and start each one once. In each `config.yml`, set `storage-method` to `postgresql`. Then delete `deploy/.setup-done` and reopen the launcher. It installs the database and fills in the connection details.

</details>

<details open>
<summary><b>Bedrock players can't join</b></summary>

The firewall, security group and port forwarding must all allow 19132 on **both TCP and UDP**. UDP alone isn't enough.

</details>

<details open>
<summary><b>It says Java wasn't found</b></summary>

You need Java 25 or newer, because current Velocity requires it. Delete `deploy/.setup-done` and reopen the launcher to install it automatically, or set the path in `deploy/find-java.bat`.

</details>

## Known limits

- The launcher and panel are in Simplified Chinese only.
- Checking for updates needs access to GitHub. Without it everything else still works, and you can update by hand.
- Automatic installation of Java and PostgreSQL hasn't been tested on a completely fresh machine yet.
- `JMSL.exe` isn't code-signed, so Windows may warn about an unknown publisher the first time. Choose **More info**, then **Run anyway**, or use `start-all.bat`.
- JMSL doesn't pick a Java for versions below 1.18. You may need your own `run.bat` with an older Java. A start script that's already there is kept.
- The CPU levels were calibrated on a single machine. If they don't suit your cloud server, switch to Manual on the Performance page.
- Database features work with a local PostgreSQL only.

## Build from source

<details open>
<summary><b>Build steps and folder guide</b></summary>

You need Windows and JDK 25 or newer, installed in `C:\Program Files\Eclipse Adoptium` or placed in the repository root as `openjdk-26`.

Third-party files aren't in the repository. Put them here first:

| Put it in | Where to get it |
| --- | --- |
| `server/servers/lobby/libraries/` | The `libraries` folder that Leaf or Paper 1.21.11 creates after one start |
| `server/servers/lobby/libraries/org/postgresql/postgresql/42.7.5/postgresql-42.7.5.jar` | [Maven Central](https://repo1.maven.org/maven2/org/postgresql/postgresql/42.7.5/). Server jars don't include it |
| `server/velocity-4.4.1-1.jar` | [Velocity](https://papermc.io/downloads/velocity) 4.4.1 |

Then run these in order:

```powershell
powershell -ExecutionPolicy Bypass -File 控制台\build.ps1
powershell -ExecutionPolicy Bypass -File 部署器\build.ps1
```

The result is in `部署器\dist\JMSL`. Copy the whole folder to your server.

**Just want to see the interface?** Open any of the three `部署器预览` batch files in `部署器/`, or run `python3 控制台/preview/build.py` to make a preview of the panel. Both use sample data and never touch a server.

### Folders

| Path | Contents |
| --- | --- |
| [`部署器/`](部署器) | The launcher, in PowerShell 5.1 and WPF. [Guide](部署器/使用说明.md) (Chinese) |
| [`部署器/exe/`](部署器/exe) | Source and icon of `JMSL.exe`, built with the compiler included in Windows |
| [`部署器/tune-plugin/`](部署器/tune-plugin) | JinkraTune, the server plugin that adjusts view distance and memory |
| [`控制台/`](控制台) | The remote panel, in Java, using only Gson and the PostgreSQL driver. [Guide](控制台/使用说明.md) (Chinese) |
| [`控制台/proxy-plugin/`](控制台/proxy-plugin) | JinkraConsole, the proxy plugin that runs commands from the panel and launcher. It opens no port |
| [`控制台/test/`](控制台/test) | Tests for login, permissions and panel features |

</details>

## Feedback

Please open an [issue](https://github.com/Jinkra/JMSL/issues) with your Windows version, server jar and version, and the relevant lines from `deploy/launcher.log`. Remove passwords, secrets and player IPs first.

## License

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/may-dark.svg"><img src="images/ui/en/may-light.svg" width="400" alt="You may: Use it free, on paid servers too; Change settings and start scripts; Read the source, build it unchanged; Post screenshots, videos and guides"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/en/not-dark.svg"><img src="images/ui/en/not-light.svg" width="400" alt="You may not: Modify it or develop it further; Reuse its code or interface; Replace the name, logo or credit; Resell, mirror or re-upload it"></picture>
</p>

**Copyright © 2026 Jinkra. All rights reserved.** JMSL is proprietary software, not open source. The source is public only so that you can read and check it. By downloading, installing or using JMSL, you accept the [license agreement](LICENSE).

**You may**

1. Install and run it for free on any number of computers and servers you own or manage, including servers that earn money.
2. Change its settings, and the configuration and start scripts it creates for your servers.
3. Read the source to learn from it, check its security or report problems.
4. Build the source unchanged for your own use, and keep backups for yourself.
5. Publish screenshots, videos, tutorials and reviews, and link to this repository.

**Without the author's written permission, you may not**

1. Modify or adapt JMSL, develop it further, or make derivative works.
2. Use any part of its code, interface, images or documentation in another project.
3. Republish, upload or mirror it, changed or not. To share it, link to this repository.
4. Sell, rent or sublicense it, or bundle it into a paid product or service.
5. Remove or replace its name, logo, copyright notice or author credit, or present it as someone else's work.
6. Use the names or logos of JMSL, JinkraTune or JinkraConsole for your own product, service or server.
7. Decompile it or bypass its security measures, except where the law expressly allows it.
8. Use it or its source to make a competing product with similar functions.

**Also**

- Your servers, worlds, configuration and player data belong to you.
- If you break the agreement, your right to use JMSL ends automatically.
- JMSL is provided "as is", without warranty. As far as the law allows, the author isn't liable for losses such as lost worlds. Keep your own backups.
- Third-party components are covered by their own licenses. JMSL is not an official Minecraft product and has no connection with Mojang or Microsoft.

This is a summary; the [full agreement](LICENSE) applies. For any other permission, open an [issue](https://github.com/Jinkra/JMSL/issues).

<p align="center">© Made by <a href="https://github.com/Jinkra">Jinkra</a></p>
