<p align="center">
  <img src="images/ui/zh-TW/hero.svg" width="100%" alt="JMSL：選好核心和版本，按一下，群組伺服器就架好了">
</p>

<p align="center">
  <a href="README.md">简体中文</a> · <a href="README.en.md">English</a> · <b>繁體中文</b> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <a href="https://github.com/Jinkra/JMSL/releases/latest"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/btn-download-dark.svg"><img src="images/ui/zh-TW/btn-download-light.svg" width="200" alt="下載最新版"></picture></a>
  <a href="https://jmsl.slatt.cn/zh-tw/"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/btn-site-dark.svg"><img src="images/ui/zh-TW/btn-site-light.svg" width="200" alt="官方網站"></picture></a>
  <a href="#快速開始"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/btn-start-dark.svg"><img src="images/ui/zh-TW/btn-start-light.svg" width="200" alt="快速開始"></picture></a>
  <a href="https://github.com/Jinkra/JMSL/issues"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/btn-issue-dark.svg"><img src="images/ui/zh-TW/btn-issue-light.svg" width="200" alt="回報問題"></picture></a>
</p>

<p align="center">
  <a href="https://github.com/Jinkra/JMSL/releases/latest"><img src="https://img.shields.io/github/v/release/Jinkra/JMSL?label=%E7%89%88%E6%9C%AC&color=ffda4d&labelColor=141413&style=flat-square" alt="版本"></a>
  <a href="https://github.com/Jinkra/JMSL/releases"><img src="https://img.shields.io/github/downloads/Jinkra/JMSL/total?label=%E4%B8%8B%E8%BC%89&color=63d392&labelColor=141413&style=flat-square" alt="下載"></a>
  <a href="#授權條款"><img src="https://img.shields.io/static/v1?message=%E5%B0%88%E6%9C%89&label=%E6%8E%88%E6%AC%8A%E6%A2%9D%E6%AC%BE&color=ff4d29&labelColor=141413&style=flat-square" alt="授權條款"></a>
  <a href="https://github.com/Jinkra/JMSL/commits/main"><img src="https://img.shields.io/static/v1?label=%E9%95%B7%E6%9C%9F%E7%B6%AD%E8%AD%B7&message=%E6%8C%81%E7%BA%8C%E6%9B%B4%E6%96%B0%E4%B8%AD&color=238636&labelColor=141413&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCIgZmlsbD0ibm9uZSIgc3Ryb2tlPSIjZmZmIiBzdHJva2Utd2lkdGg9IjIuMiIgc3Ryb2tlLWxpbmVjYXA9InJvdW5kIiBzdHJva2UtbGluZWpvaW49InJvdW5kIj48cGF0aCBkPSJNMTIgMi41IDQgNS42djUuOWMwIDQuOSAzLjMgOC4zIDggMTAgNC43LTEuNyA4LTUuMSA4LTEwVjUuNnoiLz48cGF0aCBkPSJNOC4zIDEybDIuNiAyLjYgNC44LTUiLz48L3N2Zz4%3D&style=flat-square" alt="長期維護：持續更新中"></a>
</p>

JMSL 是 Windows 上的 Minecraft 群組伺服器部署工具。它替你架好 Velocity 代理、分配連接埠、接通跨版本和基岩版，再依序啟動。之後的啟動和停止、記憶體、定時開放和遠端管理也都用它。

<p align="center">
  <a href="#一鍵部署"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/scene-deploy-dark.svg"><img src="images/ui/zh-TW/scene-deploy-light.svg" width="400" alt="一鍵部署：自動下載核心和 Java，設好代理、連接埠和防火牆，再依序啟動"></picture></a>
  <a href="#效能"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/scene-memory-dark.svg"><img src="images/ui/zh-TW/scene-memory-light.svg" width="400" alt="自動管理記憶體和效能：依實際用量伸縮記憶體，不必重啟；卡頓時降低視距，閒置後恢復"></picture></a>
  <a href="#定時開放"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/scene-schedule-dark.svg"><img src="images/ui/zh-TW/scene-schedule-light.svg" width="400" alt="定時開放：時間到自動開服，關服前提醒，先把玩家送回大廳再關"></picture></a>
  <a href="#遠端控制面板"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/scene-restart-dark.svg"><img src="images/ui/zh-TW/scene-restart-light.svg" width="400" alt="平順重啟：重啟分流時玩家先到大廳，啟動好再送回來"></picture></a>
  <a href="#連線狀態"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/scene-connection-dark.svg"><img src="images/ui/zh-TW/scene-connection-light.svg" width="400" alt="連線狀態：檢查 Java 版和基岩版玩家能不能連上，斷線會寫明原因"></picture></a>
  <a href="#遠端控制面板"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/scene-panel-dark.svg"><img src="images/ui/zh-TW/scene-panel-light.svg" width="400" alt="遠端控制面板：在瀏覽器裡管理所有分流、玩家、權限群組、設定和備份"></picture></a>
</p>

<p align="center">
  <a href="#工作方式"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/nav-how-dark.svg"><img src="images/ui/zh-TW/nav-how-light.svg" width="130" alt="工作方式"></picture></a>
  <a href="#連接埠和檔案"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/nav-ports-dark.svg"><img src="images/ui/zh-TW/nav-ports-light.svg" width="130" alt="連接埠和檔案"></picture></a>
  <a href="#更新"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/nav-update-dark.svg"><img src="images/ui/zh-TW/nav-update-light.svg" width="130" alt="更新"></picture></a>
  <a href="#常見問題"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/nav-faq-dark.svg"><img src="images/ui/zh-TW/nav-faq-light.svg" width="130" alt="常見問題"></picture></a>
  <a href="#已知限制"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/nav-limits-dark.svg"><img src="images/ui/zh-TW/nav-limits-light.svg" width="130" alt="已知限制"></picture></a>
  <a href="#授權條款"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/nav-license-dark.svg"><img src="images/ui/zh-TW/nav-license-light.svg" width="130" alt="授權條款"></picture></a>
</p>

> [!NOTE]
> 部署器和控制面板的介面目前**只有簡體中文**，按鈕名稱和本頁的對應字詞相近，例如「一鍵部署」顯示為「一键部署」。

## 快速開始

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/step-1-dark.svg"><img src="images/ui/zh-TW/step-1-light.svg" width="264" alt="1. 下載並解壓縮: 完整解壓縮， 不要在壓縮檔裡執行"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/step-2-dark.svg"><img src="images/ui/zh-TW/step-2-light.svg" width="264" alt="2. 新增伺服器: 按兩下 JMSL.exe， 選核心和遊戲版本"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/step-3-dark.svg"><img src="images/ui/zh-TW/step-3-light.svg" width="264" alt="3. 建立並啟動: 下載、設定、啟動， 剩下的交給 JMSL"></picture>
</p>

**你需要**：64 位元的 Windows 10、11 或 Windows Server，能連上網路。核心和 Java 都會自動下載，不用自己找。

1. 從 [Releases](https://github.com/Jinkra/JMSL/releases/latest) 下載 `JMSL-版本號.zip`，**完整解壓縮**，不要直接在壓縮檔裡執行。

   ```text
   JMSL/
   ├─ JMSL.exe                     ← 按兩下這個
   ├─ start-all.bat                ← 備用入口，exe 被防毒軟體攔下時用
   ├─ deploy/
   ├─ console/
   └─ servers/                     ← 分流都在這裡
   ```

2. 按兩下 `JMSL.exe`，按「新增伺服器」，選用途、核心和遊戲版本。
3. 確認後按「建立並啟動」。它會接著完成 [一鍵部署](#一鍵部署)，缺 Java 25 時彈一次管理員授權來安裝。

完成後，Java 版玩家連 `伺服器地址:25565`，基岩版玩家連 `19132`。雲端伺服器還要在安全群組裡放行 **TCP 25565**，以及 **19132 的 TCP 和 UDP**。

想在總覽上看到玩家能不能連上，把玩家用的地址寫進 `deploy/address.txt`，見 [連線狀態](#連線狀態)。

<picture><source media="(prefers-color-scheme: dark)" srcset="images/home-dark.png"><img src="images/home.png" alt="部署器總覽"></picture>

總覽畫出玩家、代理、分流和資料庫現在怎麼連著，右邊列出需要處理的事。分流運行時是綠色，停著是灰色，啟動和重啟時是黃色，出問題是紅色；代理是紫色傳送門，資料庫是藍色。網頁面板的總覽用同一套顏色。右上角可以切換淺色和深色。

> [!NOTE]
> 建立並啟動、一鍵部署都會替你同意 [Minecraft EULA](https://www.minecraft.net/eula)，按確認前會先提示。

### 新增伺服器

<picture><source media="(prefers-color-scheme: dark)" srcset="images/create-dark.png"><img src="images/create.png" alt="新增伺服器"></picture>

- **四種用途**：大廳、生存服、創造服，或者自己決定。選了用途，遊戲模式、難度和地形會先填好，下一步可以逐項改。
- **三種核心**：Paper、Purpur、Leaf，從 1.18.2 到最新的正式版。
- **Java 自動準備**：1.21.11 以上用 Java 25，更早的版本會另外下載一份 Java 17 或 21，只給那個分流用。
- **連著建幾個**：按「只建立，先不啟動」，都建好以後再按一次「一鍵部署」。

### 匯入已有的分流

把整個分流資料夾放進 `servers`，再按「一鍵部署」，存檔和外掛都保留。大廳的資料夾叫 `lobby`，其他名字隨意，核心要是 Paper 系的 1.13 以上。放之前先把它關掉。

## 工作方式

<p align="center">
  <img src="images/ui/zh-TW/arch.svg" width="100%" alt="工作方式">
</p>

分流只監聽 `127.0.0.1`，並且只接受帶轉發密鑰的連線，外人不能繞過代理直接進分流。部署器和面板也管理代理，圖裡省略了這兩條線。

點叉只是把 JMSL 收到右下角，動態記憶體、優先級調整和定時開放照常工作。從右下角的菜單退出後，伺服器繼續執行，但這三項會暫停。工作列圖示會顯示任務進度，有服務沒在執行時會亮紅點。

## 一鍵部署

<picture><source media="(prefers-color-scheme: dark)" srcset="images/deploy-dark.png"><img src="images/deploy.png" alt="一鍵部署完成"></picture>

<details open>
<summary><b>這一下具體做了什麼</b></summary>

| 步驟 | 做什麼 |
| --- | --- |
| 檢查分流 | 讀取每個核心的類型和版本，不支援的會說明原因並停下 |
| 設定代理 | 沒有代理就下載 Velocity，寫好 `velocity.toml` 並產生轉發密鑰 |
| 接通基岩版 | 在代理裝 Geyser 和 Floodgate |
| 設定分流 | 從 30066 起分配不重複的連接埠，寫好轉發設定，裝 ViaVersion 和 ViaBackwards |
| 安裝環境 | 缺 Java 25 或需要 PostgreSQL 時安裝，並放行防火牆 |
| 分配記憶體 | 依這台機器的規格算出每個分流的記憶體 |
| 啟動 | 依序啟動資料庫、分流、代理和控制面板 |

</details>

- **可以放心重複執行**：已經設好的不動。第一次改動 `velocity.toml`、`server.properties` 這類現有設定前，會在旁邊留一份 `.部署前` 備份。
- **正版驗證自動選擇**：新增代理時，大廳裝了 AuthMe 這類登入外掛就允許離線玩家進，沒裝就打開正版驗證，防止有人冒用管理員的名字。
- **多線路下載，自動選最快的**：下載前同時測官方、國內外鏡像和加速線路的速度，用最快的幾條一起分段下。哪條斷了、變慢了，就換別的線路接著下；系統代理連不上時改為直連。
- **檔案只認官方驗證值**：版本號和驗證值只從官方來源讀，鏡像只負責傳檔案。逐個核對 SHA-256（Purpur 官方只提供 MD5），不一致就換線路，都不一致就不用。

| 下載什麼 | 官方 | 鏡像和加速 |
| --- | --- | --- |
| Paper、Velocity | PaperMC | FastMirror |
| Purpur | PurpurMC | FastMirror |
| Leaf | GitHub | GitHub 加速 |
| Minecraft 原版服務端 | Mojang | BMCLAPI |
| Java 17、21、25 | Adoptium（GitHub） | 清華、南大鏡像，GitHub 加速 |
| PostgreSQL | EnterpriseDB | GitHub 加速 |
| Geyser、Floodgate | GeyserMC | Modrinth |
| ViaVersion、ViaBackwards | GitHub、Hangar | GitHub 加速 |
| JMSL 新版本 | GitHub | GitHub 加速 |

> [!IMPORTANT]
> 大廳用 AuthMe 登入時，代理和**所有分流**都要裝 AuthMeVelocity，否則沒登入的人能用 `/server` 去別的分流。

## 效能

<picture><source media="(prefers-color-scheme: dark)" srcset="images/performance-dark.png"><img src="images/performance.png" alt="效能頁"></picture>

每個分流可以單獨選擇記憶體由誰管：

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/mode-1-dark.svg"><img src="images/ui/zh-TW/mode-1-light.svg" width="264" alt="手動: 大小自己填， 一直不變"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/mode-2-dark.svg"><img src="images/ui/zh-TW/mode-2-light.svg" width="264" alt="自動: 每次啟動前， 重新算一次"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/mode-3-dark.svg"><img src="images/ui/zh-TW/mode-3-light.svg" width="264" alt="動態記憶體: 執行中隨時伸縮， 不必重啟"></picture>
</p>

| | 手動 | 自動 | 動態記憶體 |
| --- | --- | --- | --- |
| **記憶體大小** | 自己填 | 每次啟動前重新計算 | 執行中隨時伸縮，填的是上限 |
| **要不要重新啟動** | 改大小後要 | 下次啟動時用新的大小 | 伸縮不用，開關它或改上限要 |
| **垃圾回收** | 啟動腳本裡寫的 | 啟動腳本裡寫的 | ZGC |
| **適合** | 已經調好的伺服器 | 大多數分流 | 幾個分流輪流有人、記憶體緊張的機器 |

新部署的分流預設自動，原來就有的保持手動，不會擅自接管。

<details open>
<summary><b>自動分配怎麼算</b></summary>

- 總記憶體先扣掉系統、資料庫、代理和手動的分流，剩下的依外掛數、最近一週的線上高峰和實際用量來分。
- 每個分流通常在 2 到 12 GB 之間，只有一個分流時最多 16 GB。變化不到 1 GB 就不改。
- 第一次執行時測 CPU 單核速度，分三檔決定預設視距和模擬距離。你自己調低過的不會被抬高。

</details>

<details open>
<summary><b>卡頓時怎麼處理</b></summary>

由分流裡的 JinkraTune 外掛負責，每 10 秒看一次每刻耗時。只對自動管理的分流生效，需要 1.18.2 以上。

| 情況 | 動作 |
| --- | --- |
| 連續兩次達到 45 毫秒 | 降一檔，先降模擬距離（最低 4），再降視距（最低 5） |
| 達到 60 毫秒 | 一次降兩檔 |
| 低於 30 毫秒並保持約 2 分鐘 | 升一檔，先升視距。剛恢復又卡，下次就等更久 |

只改執行中的值，不寫設定檔，重新啟動後回到你設的數。

部署器還會調整處理程序優先級：代理和大廳總是較高，正在卡或人數不少於大廳的分流也會提高；整台機器 CPU 超過八成時，沒人的分流讓路。

</details>

<details open>
<summary><b>動態記憶體的細節</b></summary>

- 部署器每 10 秒依實際用量、線上人數和整台機器空閒記憶體算出目標，JinkraTune 據此調整 ZGC 的 `SoftMaxHeapSize`，用不到的記憶體還給系統。
- 目標不是硬限制，突然不夠時分流可以超過它，直到你設的上限。
- 記憶體緊張時，大廳的目標不低於 4 GB，其他分流不低於 1.5 GB。
- 開啟時會改啟動腳本，原來的存在 `run.bat.固定内存`，關閉時換回來。
- 需要 1.18.2 以上。

**不適合要大量產生新地形的分流**，例如每局換地圖的小遊戲。實測產生速度約慢三分之一，這類請用固定記憶體。

</details>

## 定時開放

給大廳以外的分流各設一段開放時間，依北京時間，精確到分鐘。部署器和網頁面板共用一份設定，在哪邊改都一樣。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/hours-1-dark.svg"><img src="images/ui/zh-TW/hours-1-light.svg" width="264" alt="時間到開服: 自動啟動， 並在大廳公告"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/hours-2-dark.svg"><img src="images/ui/zh-TW/hours-2-light.svg" width="264" alt="關服前提醒: 提前 10、5、1 分鐘， 可以延長 30 分鐘"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/hours-3-dark.svg"><img src="images/ui/zh-TW/hours-3-light.svg" width="264" alt="先送人再關: 倒數 10 秒， 玩家回到大廳"></picture>
</p>

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-schedule-dark.png"><img src="images/panel-schedule.png" alt="定時開放"></picture>

1. **到點**：自動啟動，並在大廳公告。
2. **關服前 10、5、1 分鐘**：提醒分流裡的玩家。臨時想多玩一會，按「延長 30 分鐘」。
3. **結束**：倒數 10 秒，把玩家送回大廳，再關服。

只在到點那一刻動作：開放時間裡手動關掉的不會又打開，時間外手動開著的不會被關。

> [!IMPORTANT]
> JMSL 要一直開著，定時才會執行，收到右下角也行。如果錯過了關服時間，重新打開後會補上。

想提前開著分流做準備、又不讓玩家進，再給代理裝上 [JinkraGate](https://github.com/Jinkra/JinkraGate)：沒到開放時間只有管理員能進。

## 連線狀態

部署器和網頁面板的總覽都會顯示 Java 版和基岩版玩家現在能不能連上，每 20 秒查一次。

在 `deploy` 資料夾裡新增 `address.txt`，只寫一行玩家用的地址，例如 `play.example.com`，不用重新啟動。連接埠和網域解析出來的不一樣時寫成 `地址:連接埠`。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/status-1-dark.svg"><img src="images/ui/zh-TW/status-1-light.svg" width="264" alt="已連線: 能從這個地址 找到伺服器"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/status-2-dark.svg"><img src="images/ui/zh-TW/status-2-light.svg" width="264" alt="代理沒有執行: 重啟一次代理， 通常能恢復"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/status-3-dark.svg"><img src="images/ui/zh-TW/status-3-light.svg" width="264" alt="外網進不來: 檢查網域、安全群組 和連接埠轉發"></picture>
</p>

| 顯示 | 意思 |
| --- | --- |
| **已連線** | 能從這個地址找到伺服器。沒寫 `address.txt` 時只查本機 |
| **未連線**，代理沒有執行 | 代理沒開，或這個入口沒有啟動，重新啟動一次代理通常能恢復 |
| **未連線**，從外網進不來 | 伺服器在執行，但網域、安全群組或連接埠轉發有問題 |

- Java 版和遊戲一樣先查 SRV 記錄，再問一次伺服器狀態，不是只看連接埠開沒開。
- 基岩版只能查到「找得到伺服器」，後面的 UDP 連線要用手機真正進一次服才能確認。
- 檢查是從伺服器自己發起的。少數網路不支援這樣繞回來，會誤報「未連線」。

## 遠端控制面板

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-status-dark.png"><img src="images/panel-status.png" alt="控制面板總覽"></picture>

第一次打開時設定自己的帳號和密碼：

1. 在部署器的總覽裡按「打開控制面板」。憑證是自動產生的，瀏覽器提示不安全時選「繼續前往」。
2. 填帳號和密碼。設定碼會自動填好；沒有自動填的話，它在伺服器的 `console/data/setup-code.txt` 裡。

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-login-dark.png"><img src="images/panel-login.png" alt="登入頁"></picture>

> [!TIP]
> 忘記密碼時，在伺服器上刪掉 `console/data/account.json`，重新整理頁面就能重新設定。修改密碼：點面板右上角的頭像。

除了主控台，每一頁都把所有分流放在一起，不用來回切換。

| 伺服器設定：各分流的值並排改 | 權限群組：批次分配，可限時 |
| --- | --- |
| <picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-settings-dark.png"><img src="images/panel-settings.png" alt="伺服器設定"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-groups-dark.png"><img src="images/panel-groups.png" alt="權限群組"></picture> |

<details open>
<summary><b>全部頁面</b></summary>

面板給平時管理伺服器的人用，手機上也能操作。日常要用的六頁放在最上面：

| 頁面 | 內容 |
| --- | --- |
| 總覽 | 每個分流開沒開、誰在玩、什麼時候開關，直接啟動、重新啟動、關閉；進服地址和連線狀態；需要處理的事 |
| 玩家與封鎖 | 踢出、封鎖、解除封鎖 |
| 白名單 | 每個分流一個開關，批次新增和移除 |
| 權限群組 | LuckPerms 的群組，一次最多改 1000 人，可設 1 分鐘到 10 年的期限 |
| OP | 查看、新增、移除 |
| 定時開放 | 設定開放時間，延長 30 分鐘 |

維護伺服器才用得到的，收在「更多」裡：

| 頁面 | 內容 |
| --- | --- |
| [登入防護](#登入防護)（登录防护） | 進服前 QQ 群驗證，防小號和猜密碼；放行、凍結、解綁，查看登入記錄 |
| 執行數據 | 每個分流和代理的 TPS、記憶體、CPU 和曲線，整台機器的資源 |
| 主控台 | 實時記錄檔，依文字和級別篩選，發送指令 |
| 遊戲規則 | 依世界修改，立即生效 |
| 伺服器設定 | `server.properties` 常用項和代理的介紹、顯示人數，標明什麼時候生效 |
| 外掛 | 所有分流和代理的外掛和版本 |
| 設定備份 | 每次改設定前自動備份，每個檔案留 40 份，可對比和還原 |
| 操作記錄 | 誰在什麼時候做了什麼，失敗的也有 |

權限群組頁面要求 LuckPerms 使用 PostgreSQL。

</details>

<details open>
<summary><b>安全設計</b></summary>

- **預設不對外**：只監聽 `127.0.0.1:8768`，全程 HTTPS。要從外面存取需要自己改設定。
- **第一次設定要設定碼**：它只寫在伺服器的檔案裡，外人先打開網頁也搶不走帳號。
- **不存密碼原文**：只保存加鹽的 PBKDF2-SHA256 結果（60 萬輪）。
- **防止猜密碼**：連續輸錯 5 次要等 30 秒，再錯等得更久，最長 5 分鐘。
- **自動登出**：30 分鐘沒操作或登入滿 8 小時要重新登入。改密碼後所有裝置都要重新登入。
- **防跨站和重綁定**：只接受設定裡列出的存取地址，驗證請求來源，限制請求頻率。
- **密鑰不外露**：連接埠、RCON、資料庫密碼和轉發密鑰不顯示，也不能在面板裡改。
- **危險操作先確認**：關服、重新啟動、給 OP 等操作要再確認一次；有人線上時先倒數 10 秒。

</details>

打開方式、對外開放和憑證設定見 [主控台使用說明](控制台/使用说明.md)。

### 登入防護

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-guard-dark.png"><img src="images/panel-guard.png" alt="登入防護"></picture>

沒有正版驗證的伺服器，容易被人開小號、猜密碼、冒用別人的名字。打開登入防護後，新玩家進服前要先在 QQ 群裡發驗證碼，帳號綁定這個 QQ；之後換了省份或電信業者，要用綁定的 QQ 再驗證一次，也可以只記錄不攔。猜密碼只限制來源 IP，不鎖帳號，所以沒辦法用輸錯密碼的方式害別人。

<details open>
<summary><b>怎麼開啟</b></summary>

**需要**：大廳裝了 AuthMe，資料存在 PostgreSQL；代理和大廳都裝了 AuthMeVelocity；有一個 QQ 官方機器人，已經加進驗證群。

1. 到 [發行版頁面](https://github.com/Jinkra/JMSL/releases/latest) 下載 `SlattGuard-Velocity` 和 `SlattGuard-Lobby`，分別放進代理和大廳的 `plugins`，重新啟動代理和大廳。JMSL 安裝包裡沒有這兩個外掛。
2. 打開 `plugins/slattguard/config.properties`，填好資料庫。用 JMSL 自動安裝的資料庫這樣填：

   ```properties
   db.name=jmsl
   db.user=jmsl
   db.password-file=../../deploy/.db-password
   ```

3. 在面板「更多 → 登录防护 → 设置」裡填 AppID 和群名稱，點「填写」貼上機器人密鑰。
4. 在驗證群裡 @機器人 發「验证」（要用簡體字），回到「概况」點「用这个群」。
5. 機器人顯示「正常」後打開開關。沒連好時不讓打開，避免玩家都進不來。

第 3 步以後都立即生效，不用再重新啟動。已經註冊的老玩家也要綁定，可以先設一個綁定截止日。群名稱會顯示給所有連線到伺服器的人，不要寫群號。

</details>

## 資料庫

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/data-1-dark.svg"><img src="images/ui/zh-TW/data-1-light.svg" width="264" alt="用到才安裝: 有外掛要用時， 自動裝好並連上"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/data-2-dark.svg"><img src="images/ui/zh-TW/data-2-light.svg" width="264" alt="只給本機用: 只監聽 127.0.0.1， 外網連不到"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/data-3-dark.svg"><img src="images/ui/zh-TW/data-3-light.svg" width="264" alt="線上匯出: 按一下就備份， 玩家不受影響"></picture>
</p>

玩家的權限群組和帳號可以存在 PostgreSQL 資料庫裡，讓所有分流共用。沒有外掛用到時，JMSL 不會安裝它，介面上也不顯示這一頁。

<picture><source media="(prefers-color-scheme: dark)" srcset="images/database-dark.png"><img src="images/database.png" alt="資料庫頁"></picture>

- **自動安裝**：有外掛設定成 PostgreSQL 時，部署會裝好 PostgreSQL 17，建好資料庫和帳號，再接上 LuckPerms、AuthMe 和 HuskHomes。開啟方法見 [常見問題](#常見問題)。
- **匯出備份**：按「匯出資料庫」，檔案存到 `deploy/backups`。平時直接匯出，不影響線上玩家；要搬家或關機時，可以勾選先關閉分流。
- **搬到新電腦**：把匯出的檔案改名為 `import.sql`，放進新電腦的 `deploy`，部署時會自動匯入。資料庫裡已有內容時不會覆蓋。

> [!IMPORTANT]
> 匯出的只有資料庫，不含世界存檔。存檔在各個分流的資料夾裡，要另外備份。

## 連接埠和檔案

| 連接埠 | 用途 | 對外開放 |
| --- | --- | --- |
| 25565 TCP | Java 版入口 | 需要 |
| 19132 TCP 和 UDP | 基岩版入口 | 要支援基岩版時需要 |
| 30066 起 TCP | 各分流 | 不需要，只監聽本機 |
| 8768 TCP | 遠端控制面板 | 預設只有本機能打開 |

| 檔案 | 內容 |
| --- | --- |
| `deploy/tuning.json` | 哪些分流自動管理或開了動態記憶體 |
| `deploy/schedule.json` | 定時開放 |
| `deploy/address.txt` | 玩家用的地址，自己新增，用來檢查連線狀態 |
| `deploy/backups/` | 「停服並匯出」匯出的檔案 |
| `deploy/java/` | 給舊版本分流單獨準備的 Java |
| `deploy/launcher.log` | 部署器的操作記錄 |
| `console/config.properties` | 面板設定 |
| `console/data/account.json` | 面板的帳號，密碼是加密過的 |
| `console/backups/` | 面板自動保存的設定備份 |

> [!CAUTION]
> `forwarding.secret`、`deploy/.db-password` 和 `plugins/slattguard/qq-secret.txt` 是密鑰，不要傳給別人，也不要上傳到公開儲存庫。

## 更新

部署器打開時會檢查 GitHub 上的新版，之後每 6 小時一次，也可以按左下角的「檢查更新」。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/update-1-dark.svg"><img src="images/ui/zh-TW/update-1-light.svg" width="264" alt="下載並核對: SHA-256 不一致， 就不用"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/update-2-dark.svg"><img src="images/ui/zh-TW/update-2-light.svg" width="264" alt="你來確認: 先看改了什麼， 按了才安裝"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/update-3-dark.svg"><img src="images/ui/zh-TW/update-3-light.svg" width="264" alt="不停服更新: 只重開 JMSL， 玩家不斷線"></picture>
</p>

1. 有新版時自動下載，也會測速選最快的線路，並和 GitHub 給出的 SHA-256 核對，不一致就不用。
2. 左側出現「更新」按鈕，點開能看到改了什麼。**你確認後才安裝**，不會自己重新啟動。
3. 部署器關掉再打開，控制面板有變化時斷開幾秒。分流和代理不停，玩家不會掉線。

設定、`.bat` 和分流裡的外掛都不會動。舊版留在 `deploy/上一版`，安裝中途失敗會自動換回來。個別版本還要手動更新分流或代理裡的外掛，以 [Releases](https://github.com/Jinkra/JMSL/releases) 裡的說明為準。

<details open>
<summary><b>從 1.2.0 或更早的版本更新</b></summary>

這些版本還沒有檢查更新，要手動換一次：

1. 用新包 `deploy` 裡的全部檔案覆蓋原來的，關掉部署器視窗重新打開。不用停服。
2. 關掉控制面板，用新包的 `console/console.jar` 覆蓋原來的，再啟動面板。

不要覆蓋 `servers` 和 `console/config.properties`。

</details>

## 常見問題

<details open>
<summary><b>支援 Forge、Fabric 或原版嗎？</b></summary>

不支援。Forge、Fabric、Spigot 和原版核心不能安全地接到代理，部署時會直接提示。請換成 Paper、Purpur 或 Leaf。

</details>

<details open>
<summary><b>沒有大廳可以用嗎？</b></summary>

可以。沒有叫 `lobby` 的資料夾時，會先把識別到的第一個分流當作大廳。

</details>

<details open>
<summary><b>以後怎麼加分流？</b></summary>

按「新增伺服器」，或把現成的資料夾放進 `servers` 再按「一鍵部署」。代理正在執行時會自動重新載入，玩家不會掉線。

</details>

<details open>
<summary><b>怎麼讓所有分流共用權限群組？</b></summary>

每個分流和代理都裝 LuckPerms 並啟動一次，把它們 `config.yml` 裡的 `storage-method` 改成 `postgresql`，再刪掉 `deploy/.setup-done`，重新打開部署器。它會裝好資料庫並填好連線資訊。

</details>

<details open>
<summary><b>基岩版連不上？</b></summary>

防火牆、安全群組和連接埠轉發都要同時放行 19132 的 **TCP 和 UDP**，只放行 UDP 不夠。

</details>

<details open>
<summary><b>提示找不到 Java？</b></summary>

需要 Java 25 以上，新版 Velocity 要求這個版本。刪除 `deploy/.setup-done` 後重新打開部署器可以自動安裝，也可以在 `deploy/find-java.bat` 裡指定路徑。

</details>

## 已知限制

- 檢查更新要能連上 GitHub，版本號和驗證值只從那裡讀，加速線路只用來下載安裝包。連不上時不影響其他功能，可以手動下載更新。
- 自動安裝 Java 和 PostgreSQL 還沒有在全新的機器上測試過。
- `JMSL.exe` 沒有程式碼簽章，第一次打開時 Windows 可能提示「未知的發行者」。按「其他資訊」再按「仍要執行」，或改用 `start-all.bat`。
- 1.18 以下的核心不會自動配 Java，可能要自己寫 `run.bat` 指定舊版。資料夾裡已有啟動腳本時，部署器會沿用。
- CPU 分檔的界線只用一台機器校準過。雲端伺服器上如果不合適，在「效能設定」頁改為手動。
- 資料庫相關功能只支援本機的 PostgreSQL。

## 從原始碼編譯

<details open>
<summary><b>編譯步驟、目錄說明</b></summary>

需要 Windows 和 JDK 25 以上。JDK 裝在 `C:\Program Files\Eclipse Adoptium`，或放在儲存庫根目錄的 `openjdk-26`。

儲存庫裡不含第三方檔案，先依下面的位置放好：

| 放到 | 從哪裡來 |
| --- | --- |
| `server/servers/lobby/libraries/` | 啟動過一次的 Leaf 或 Paper 1.21.11 產生的 `libraries` 資料夾 |
| `server/servers/lobby/libraries/org/postgresql/postgresql/42.7.5/postgresql-42.7.5.jar` | [Maven Central](https://repo1.maven.org/maven2/org/postgresql/postgresql/42.7.5/)，伺服器核心不內建 |
| `server/velocity-4.4.1-1.jar` | [Velocity](https://papermc.io/downloads/velocity) 4.4.1 |

然後依次執行：

```powershell
powershell -ExecutionPolicy Bypass -File 控制台\build.ps1
powershell -ExecutionPolicy Bypass -File 部署器\build.ps1
```

成品在 `部署器\dist\JMSL`，整個資料夾複製到伺服器就能用。

**只想看介面**：按兩下 `部署器/` 裡的三個「部署器預覽」，或執行 `python3 控制台/preview/build.py` 產生面板的預覽頁。全部是範例資料，不會碰到任何伺服器。

### 目錄

| 路徑 | 內容 |
| --- | --- |
| [`部署器/`](部署器) | 視窗程式，PowerShell 5.1 加 WPF。見 [使用說明](部署器/使用说明.md) |
| [`部署器/exe/`](部署器/exe) | `JMSL.exe` 的原始碼和圖示，用 Windows 內建的編譯器編譯 |
| [`部署器/tune-plugin/`](部署器/tune-plugin) | JinkraTune，分流外掛：卡頓時調視距，伸縮記憶體 |
| [`控制台/`](控制台) | 遠端控制面板，Java，只依賴 Gson 和 PostgreSQL 驅動程式。見 [使用說明](控制台/使用说明.md) |
| [`控制台/proxy-plugin/`](控制台/proxy-plugin) | JinkraConsole，代理外掛：執行面板和部署器傳給代理的指令，不開連接埠 |
| [`控制台/test/`](控制台/test) | 面板的登入、權限和功能測試 |

</details>

## 意見回饋

遇到問題請提 [Issue](https://github.com/Jinkra/JMSL/issues)，附上 Windows 版本、核心和版本，以及 `deploy/launcher.log` 裡相關的幾行。發之前先刪掉密碼、密鑰和玩家的 IP。

## 授權條款

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/may-dark.svg"><img src="images/ui/zh-TW/may-light.svg" width="400" alt="你可以: 免費使用，包括有收入的伺服器；改設定和產生的啟動腳本；查看原始碼，原樣編譯給自己用；發截圖、影片和教學"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/zh-TW/not-dark.svg"><img src="images/ui/zh-TW/not-light.svg" width="400" alt="你不可以: 修改、二次開發或做衍生版；把程式碼和介面用到別的專案；更換名字、標誌或作者署名；轉售、轉載或重新上傳"></picture>
</p>

**版權所有 © 2026 Jinkra，保留所有權利。** JMSL 是專有軟體，不是開放原始碼軟體。原始碼公開只供查看和核對，下載、安裝或使用 JMSL 就表示你同意 [授權合約](LICENSE)。

**你可以**

1. 在自己擁有或管理的電腦和伺服器上免費安裝、執行，數量不限，包括有收入的伺服器。
2. 修改 JMSL 的設定，以及它為你的伺服器產生的設定和啟動腳本。
3. 查看原始碼，用於學習、核對安全性或報告問題。
4. 不作修改地編譯原始碼，只供自己使用；為自己備份。
5. 發布截圖、影片、教學和評價，並連結到本儲存庫。

**沒有作者的書面許可，你不可以**

1. 修改、改編 JMSL，或以它為基礎做二次開發、製作衍生作品。
2. 把程式碼、介面、圖片或文件的全部或一部分用到別的專案。
3. 重新發布、上傳或鏡像，改過的和沒改過的都不行。想分享請給本儲存庫的連結。
4. 出售、出租、轉授權，或打包進收費的產品和服務。
5. 去掉或更換名字、標誌、版權聲明和作者署名，或說成是別人做的。
6. 用 JMSL、JinkraTune、JinkraConsole 的名字或標誌給自己的產品、服務或伺服器命名。
7. 反編譯或繞過安全措施，法律明確允許的情況除外。
8. 用它或它的原始碼製作功能相近的競爭產品。

**其他**

- 你的伺服器、存檔、設定和玩家資料都屬於你。
- 違反協議時，使用權自動終止。
- 本軟體按「現狀」提供，不作任何保證。在法律允許的範圍內，作者不對存檔丟失等損失負責，請自己做好備份。
- 隨附或下載的第三方元件適用它們自己的授權條款。JMSL 不是 Minecraft 官方產品，與 Mojang 和 Microsoft 沒有關聯。

這裡是摘要，以 [授權合約全文](LICENSE) 為準。需要其他授權，請提 [Issue](https://github.com/Jinkra/JMSL/issues) 聯絡作者。

<p align="center">© Made by <a href="https://github.com/Jinkra">Jinkra</a></p>
