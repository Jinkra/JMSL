<p align="center">
  <img src="images/ui/en/hero.svg" width="100%" alt="JMSL: drop your servers in a folder, click once, and your network is up">
</p>

<p align="center">
  <a href="README.md">简体中文</a> · <b>English</b> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <a href="https://github.com/Jinkra/JMSL/releases/latest"><img src="images/ui/en/btn-download.svg" width="200" alt="Download"></a>
  <a href="#quick-start"><img src="images/ui/en/btn-start.svg" width="200" alt="Quick start"></a>
  <a href="https://github.com/Jinkra/JMSL/issues"><img src="images/ui/en/btn-issue.svg" width="200" alt="Get help"></a>
</p>

<p align="center">
  <a href="https://github.com/Jinkra/JMSL/releases/latest"><img src="https://img.shields.io/github/v/release/Jinkra/JMSL?label=version&color=ffda4d&labelColor=141413&style=flat-square" alt="version"></a>
  <a href="https://github.com/Jinkra/JMSL/releases"><img src="https://img.shields.io/github/downloads/Jinkra/JMSL/total?label=downloads&color=63d392&labelColor=141413&style=flat-square" alt="downloads"></a>
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011%20%7C%20Server-9cc0ff?color=9cc0ff&labelColor=141413&style=flat-square" alt="Windows 10, 11, Server">
  <img src="https://img.shields.io/badge/Java-25%2B-ffa05c?color=ffa05c&labelColor=141413&style=flat-square" alt="Java 25+">
  <img src="https://img.shields.io/badge/Velocity-Paper%20%7C%20Purpur%20%7C%20Leaf-aaa598?color=aaa598&labelColor=141413&style=flat-square" alt="Velocity, Paper, Purpur, Leaf">
</p>

JMSL sets up a Minecraft server network on Windows. It installs the Velocity proxy, assigns ports, adds cross-version and Bedrock support, and starts everything in order. After that, you use it for power, memory, opening hours and remote management.

<p align="center">
  <a href="#one-click-deploy"><img src="images/ui/en/card-deploy.svg" width="400" alt="One-click deploy: Finds your lobby and servers, then sets up the proxy, ports and firewall"></a>
  <a href="#performance"><img src="images/ui/en/card-tune.svg" width="400" alt="Auto tuning: Splits resources by hardware and peak load, and lowers view distance under lag"></a>
  <a href="#performance"><img src="images/ui/en/card-memory.svg" width="400" alt="Dynamic memory: Grows and shrinks each server’s memory while it runs, with no restart"></a>
  <a href="#scheduled-hours"><img src="images/ui/en/card-clock.svg" width="400" alt="Scheduled hours: Opens on time, warns before closing, and returns players to the lobby first"></a>
  <a href="#one-click-deploy"><img src="images/ui/en/card-restart.svg" width="400" alt="Smooth restarts: Players wait in the lobby and are sent back once the server is ready"></a>
  <a href="#connection-check"><img src="images/ui/en/card-link.svg" width="400" alt="Connection check: Shows whether Java and Bedrock players can join, and why if they can’t"></a>
  <a href="#updating"><img src="images/ui/en/card-update.svg" width="400" alt="Verified updates: Downloads and checks new versions. Installs only when you click"></a>
  <a href="#remote-panel"><img src="images/ui/en/card-panel.svg" width="400" alt="Remote panel: Manage servers, players, ranks, settings and backups from your browser"></a>
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> · <a href="#how-it-works">How it works</a> · <a href="#one-click-deploy">One-click deploy</a> · <a href="#performance">Performance</a> · <a href="#scheduled-hours">Scheduled hours</a> · <a href="#connection-check">Connection check</a><br>
  <a href="#remote-panel">Remote panel</a> · <a href="#ports-and-files">Ports and files</a> · <a href="#updating">Updating</a> · <a href="#faq">FAQ</a> · <a href="#known-limits">Known limits</a> · <a href="#build-from-source">Build from source</a>
</p>

> [!NOTE]
> The launcher and the panel are currently in **Simplified Chinese only**. This page gives the Chinese label next to each button, so you can match it on screen.

## Quick start

<p align="center">
  <img src="images/ui/en/step-1.svg" width="264" alt="1. Download and unzip">
  <img src="images/ui/en/step-2.svg" width="264" alt="2. Add your servers">
  <img src="images/ui/en/step-3.svg" width="264" alt="3. Click deploy">
</p>

**You need** 64-bit Windows 10, 11 or Windows Server, an internet connection, and a Paper-based server jar (Paper, Purpur, Leaf and similar), version 1.13 or newer.

1. Download `JMSL-<version>.zip` from [Releases](https://github.com/Jinkra/JMSL/releases/latest) and **extract all of it**. Don't run it from inside the zip.
2. In `servers`, make one folder per server and put the server jar in it. Name the lobby folder `lobby`. The others can have any name.

   ```text
   JMSL/
   ├─ start-all.bat                ← open this
   ├─ deploy/
   ├─ console/
   └─ servers/
      ├─ lobby/
      │  └─ paper-1.21.11.jar      ← lobby
      └─ survival/
         └─ paper-1.21.11.jar      ← another server
   ```

3. Double-click `start-all.bat` and click **Deploy** (一键部署). If Java is missing, Windows asks once for administrator permission to install it.

Java players then join at `your-address:25565`, and Bedrock players use port `19132`. On a cloud server, also open **TCP 25565** and **both TCP and UDP 19132** in the security group.

To see on the overview whether players can join, put your public address in `deploy/address.txt`. See [Connection check](#connection-check).

> [!TIP]
> You can drop in an existing server folder as it is. Worlds and plugins are kept. Stop that server first.

> [!NOTE]
> Deploying accepts the [Minecraft EULA](https://www.minecraft.net/eula) for you. JMSL tells you before you confirm.

## How it works

<p align="center">
  <img src="images/ui/en/arch.svg" width="100%" alt="How it works">
</p>

The servers listen on `127.0.0.1` only and accept only connections that carry the forwarding secret, so nobody can get around the proxy. The launcher and the panel also manage the proxy; the diagram leaves those two lines out.

Closing the launcher window doesn't affect running servers. Dynamic memory, priority changes and scheduled hours pause until you open it again.

## One-click deploy

![Deploy finished](images/deploy.png)

<details>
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

- **Official sources only.** The proxy and plugins come from PaperMC, GeyserMC and Hangar. Each file is checked against its SHA-256 and rejected if it doesn't match.
- **Safe to run again.** Anything already set up is left alone. Before changing an existing file such as `velocity.toml` or `server.properties` for the first time, JMSL saves a copy next to it ending in `.部署前`.
- **Online mode is chosen for you.** For a new proxy, offline players are allowed only if the lobby has a login plugin such as AuthMe. Otherwise online mode is turned on, so nobody can pose as an admin.

> [!IMPORTANT]
> If the lobby uses AuthMe, install AuthMeVelocity on the proxy and on **every server**. Without it, players who haven't logged in can use `/server` to reach other servers.

## Performance

![Performance page](images/performance.png)

Choose for each server who manages its memory:

| | Manual (手动) | Auto (自动) | Dynamic (动态内存) |
| --- | --- | --- | --- |
| **Size** | You set it | Recalculated before each start | Changes while running. Your number is the maximum |
| **Restart needed** | After changing the size | New size applies at the next start | Not for resizing. Only to turn it on or off, or to change the maximum |
| **Garbage collector** | From your start script | From your start script | ZGC |
| **Good for** | Servers you've already tuned | Most servers | Servers that are busy at different times, or machines short on memory |

Newly deployed servers start on Auto. Servers you already had stay on Manual.

<details>
<summary><b>How Auto splits memory</b></summary>

- It sets aside memory for Windows, the database, the proxy and manual servers. The rest is split by plugin count, peak players over the last week and actual use.
- Each server usually gets 2 to 12 GB, or up to 16 GB if it's the only one. Changes under 1 GB are skipped.
- On the first run it measures single-core CPU speed and picks one of three levels for the default view and simulation distance. It never raises a value you lowered yourself.

</details>

<details>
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

<details>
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

![Scheduled hours](images/panel-schedule.png)

1. **Opening time:** the server starts and the lobby gets an announcement.
2. **10, 5 and 1 minutes before closing:** players on that server are warned. To keep it open, click **Extend 30 minutes** (延长 30 分钟).
3. **Closing time:** a 10-second countdown, then players go back to the lobby and the server stops.

It only acts at those exact times. A server you stop during its hours stays stopped, and one you start outside them stays on.

> [!IMPORTANT]
> Keep the launcher window open, or the schedule won't run. If it misses a closing time, it catches up when you open it again.

To start a server early without letting players in, add [JinkraGate](https://github.com/Jinkra/JinkraGate) to the proxy. Before opening time, only admins can join.

## Connection check

The overview in both the launcher and the panel shows whether Java and Bedrock players can join. It checks every 20 seconds.

Create `address.txt` in the `deploy` folder with one line: the address players use, such as `play.example.com`. No restart needed. If the port differs from what the domain resolves to, write `address:port`.

| Status | Meaning |
| --- | --- |
| **Connected** (已连接) | The server can be found at that address. Without `address.txt`, only this machine is checked |
| **Not connected** (未连接), proxy not running | The proxy is off, or this entry point didn't start. Restarting the proxy usually fixes it |
| **Not connected** (未连接), unreachable from outside | The server is running, but the domain, security group or port forwarding is wrong |

- For Java it looks up the SRV record and then asks for the server status, as the game does. It doesn't just test the port.
- For Bedrock it can only tell that the server can be found. Join once from a phone to confirm the rest of the UDP connection.
- The check runs from the server itself. A few networks can't loop back this way and wrongly show "Not connected".

## Remote panel

![Panel overview](images/panel-status.png)

The first time you open it, you choose your own username and password:

1. On the launcher's overview, click **Control panel** (控制面板). The certificate is self-made, so your browser will warn you. Choose to continue.
2. Enter a username and password. The setup code is filled in for you. If it isn't, find it on the server in `console/data/setup-code.txt`.

![Login page](images/panel-login.png)

> [!TIP]
> Forgot the password? Delete `console/data/account.json` on the server and refresh the page to set a new one. To change it, use the key icon at the bottom left.

Every page except the console shows all servers together, so you don't have to switch between them.

| Server settings, side by side | Permission groups, in bulk and with time limits |
| --- | --- |
| ![Server settings](images/panel-settings.png) | ![Permission groups](images/panel-groups.png) |

<details>
<summary><b>All pages</b></summary>

| Page | What's there |
| --- | --- |
| Overview (总览) | Java and Bedrock connection status, plus state, players, TPS, memory, CPU and graphs for every server and the proxy. Start, restart and stop from here |
| Console (控制台) | Live log, filters by text and level, send commands |
| Scheduled hours (定时开放) | Set opening hours, extend by 30 minutes |
| Players and bans (玩家与封禁) | Kick, ban, unban |
| Whitelist (白名单) | One switch per server, add and remove in bulk |
| Permission groups (权限组) | LuckPerms groups, up to 1,000 players at a time, lasting from 1 minute to 10 years |
| OP | View, add, remove |
| Game rules (游戏规则) | Per world, applied at once |
| Server settings (服务器配置) | Common `server.properties` options, plus the proxy's description and player count. Shows when each change takes effect |
| Plugins (插件) | Plugins and versions on every server and the proxy |
| Config backups (配置备份) | Saved before every change, 40 copies per file, with compare and restore |
| Activity log (操作记录) | Who did what and when, including failures |

The permission groups page needs LuckPerms to use PostgreSQL.

</details>

<details>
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

## Ports and files

| Port | Used for | Open to the internet |
| --- | --- | --- |
| 25565 TCP | Java players | Yes |
| 19132 TCP and UDP | Bedrock players | Yes, if you want Bedrock |
| 30066 and up, TCP | Each server | No, this machine only |
| 8768 TCP | Remote panel | This machine only by default |

<details>
<summary><b>Where things are stored</b></summary>

| File | Contents |
| --- | --- |
| `deploy/tuning.json` | Which servers use Auto or dynamic memory |
| `deploy/schedule.json` | Scheduled hours |
| `deploy/address.txt` | The address players use. You create this one for the connection check |
| `deploy/backups/` | Database exports |
| `deploy/launcher.log` | What the launcher has done |
| `console/config.properties` | Panel settings |
| `console/data/account.json` | Panel account, with the password hashed |
| `console/backups/` | Config backups made by the panel |

</details>

> [!CAUTION]
> `forwarding.secret` and `deploy/.db-password` are secrets. Don't send them to anyone or upload them to a public repository.

## Updating

The launcher checks GitHub when it opens and every 6 hours after that. You can also click **Check for updates** (检查更新) at the bottom left.

1. A new version is downloaded and compared with the SHA-256 published on GitHub. If it doesn't match, it isn't used.
2. An **Update** (更新) button appears on the left and shows what changed. **Nothing is installed until you confirm.**
3. The launcher closes and reopens. If the panel changed too, it drops for a few seconds. Servers and the proxy keep running, and players stay connected.

Your settings, `.bat` files and server plugins aren't touched. The old version is kept in `deploy/上一版` and restored if the update fails. Some versions also need a plugin replaced by hand; the [release notes](https://github.com/Jinkra/JMSL/releases) say so.

<details>
<summary><b>Updating from 1.2.0 or older</b></summary>

These versions can't check for updates yet, so replace the files by hand once:

1. Copy everything from the new package's `deploy` folder over the old one, then close and reopen the launcher. Servers can keep running.
2. Stop the panel, replace `console/console.jar` with the new one, and start the panel again.

Don't overwrite `servers` or `console/config.properties`.

</details>

## FAQ

<details>
<summary><b>Does it support Forge, Fabric or vanilla?</b></summary>

No. Forge, Fabric, Spigot and vanilla can't be connected to the proxy safely, and JMSL tells you so when you deploy. Use Paper, Purpur or Leaf.

</details>

<details>
<summary><b>Can I use it without a lobby?</b></summary>

Yes. If there's no folder named `lobby`, the first server found acts as the lobby.

</details>

<details>
<summary><b>How do I add a server later?</b></summary>

Put its folder in `servers` and click Deploy again. A running proxy reloads by itself, and players stay connected.

</details>

<details>
<summary><b>How do I share permission groups across servers?</b></summary>

Install LuckPerms on every server and the proxy, and start each one once. In each `config.yml`, set `storage-method` to `postgresql`. Then delete `deploy/.setup-done` and reopen the launcher. It installs the database and fills in the connection details.

</details>

<details>
<summary><b>Bedrock players can't join</b></summary>

The firewall, security group and port forwarding must all allow 19132 on **both TCP and UDP**. UDP alone isn't enough.

</details>

<details>
<summary><b>It says Java wasn't found</b></summary>

You need Java 25 or newer, because current Velocity requires it. Delete `deploy/.setup-done` and reopen the launcher to install it automatically, or set the path in `deploy/find-java.bat`.

</details>

## Known limits

- The launcher and panel are in Simplified Chinese only.
- Checking for updates needs access to GitHub. Without it everything else still works, and you can update by hand.
- Automatic installation of Java and PostgreSQL hasn't been tested on a completely fresh machine yet.
- Generated start scripts use Java 25, which some older server jars may not support. In that case write your own `run.bat` with an older Java. JMSL keeps a start script that's already there.
- The CPU levels were calibrated on a single machine. If they don't suit your cloud server, switch to Manual on the Performance page.
- Database features work with a local PostgreSQL only.

## Build from source

<details>
<summary><b>Build steps, custom branding and folder guide</b></summary>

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

### Make it your own

The name, logo and login method live in a few files. Put your replacements in a folder with the same paths and build with `-Overlay <folder>`.

| File | Contents |
| --- | --- |
| `部署器/brand.ps1`, `logo.png` | Window name, logo and update address |
| `控制台/resources/web/brand.js`, `logo.png` | Panel name and logo |
| `控制台/resources/brand.properties` | Which login method to use. To connect your own site, write a new [`Login`](控制台/src/jinkra/console/Login.java) |

### Folders

| Path | Contents |
| --- | --- |
| [`部署器/`](部署器) | The launcher, in PowerShell 5.1 and WPF. [Guide](部署器/使用说明.md) (Chinese) |
| [`部署器/tune-plugin/`](部署器/tune-plugin) | JinkraTune, the server plugin that adjusts view distance and memory |
| [`控制台/`](控制台) | The remote panel, in Java, using only Gson and the PostgreSQL driver. [Guide](控制台/使用说明.md) (Chinese) |
| [`控制台/proxy-plugin/`](控制台/proxy-plugin) | JinkraConsole, the proxy plugin that runs commands from the panel and launcher. It opens no port |
| [`控制台/test/`](控制台/test) | Tests for login, permissions and panel features |

</details>

## Feedback

Please open an [issue](https://github.com/Jinkra/JMSL/issues) with your Windows version, server jar and version, and the relevant lines from `deploy/launcher.log`. Remove passwords, secrets and player IPs first.

<p align="center">© Made by <a href="https://github.com/Jinkra">Jinkra</a></p>
