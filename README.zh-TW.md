<p align="center">
  <img src="images/ui/zh-TW/hero.svg" width="100%" alt="JMSL：把分流放進資料夾，按一下，群組伺服器就架好了">
</p>

<p align="center">
  <a href="README.md">简体中文</a> · <a href="README.en.md">English</a> · <b>繁體中文</b> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <a href="https://github.com/Jinkra/JMSL/releases/latest"><img src="images/ui/zh-TW/btn-download.svg" width="200" alt="下載最新版"></a>
  <a href="#快速開始"><img src="images/ui/zh-TW/btn-start.svg" width="200" alt="快速開始"></a>
  <a href="https://github.com/Jinkra/JMSL/issues"><img src="images/ui/zh-TW/btn-issue.svg" width="200" alt="回報問題"></a>
</p>

<p align="center">
  <a href="https://github.com/Jinkra/JMSL/releases/latest"><img src="https://img.shields.io/github/v/release/Jinkra/JMSL?label=%E7%89%88%E6%9C%AC&color=ffda4d&labelColor=141413&style=flat-square" alt="版本"></a>
  <a href="https://github.com/Jinkra/JMSL/releases"><img src="https://img.shields.io/github/downloads/Jinkra/JMSL/total?label=%E4%B8%8B%E8%BC%89&color=63d392&labelColor=141413&style=flat-square" alt="下載"></a>
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011%20%7C%20Server-9cc0ff?color=9cc0ff&labelColor=141413&style=flat-square" alt="Windows 10, 11, Server">
  <img src="https://img.shields.io/badge/Java-25%2B-ffa05c?color=ffa05c&labelColor=141413&style=flat-square" alt="Java 25+">
  <img src="https://img.shields.io/badge/Velocity-Paper%20%7C%20Purpur%20%7C%20Leaf-aaa598?color=aaa598&labelColor=141413&style=flat-square" alt="Velocity, Paper, Purpur, Leaf">
</p>

JMSL 是 Windows 上的 Minecraft 群組伺服器部署工具。它替你架好 Velocity 代理、分配連接埠、接通跨版本和基岩版，再依序啟動。之後的啟動和停止、記憶體、定時開放和遠端管理也都用它。

<p align="center">
  <a href="#一鍵部署"><img src="images/ui/zh-TW/card-deploy.svg" width="400" alt="一鍵部署：認出分流和大廳，設好代理、連接埠和防火牆。加新分流也是按這一下"></a>
  <a href="#效能"><img src="images/ui/zh-TW/card-tune.svg" width="400" alt="自動調校：依機器規格和上線高峰分配資源，卡頓時降低視距，閒置後恢復"></a>
  <a href="#效能"><img src="images/ui/zh-TW/card-memory.svg" width="400" alt="動態記憶體：分流執行中依實際用量伸縮記憶體，不必重新啟動"></a>
  <a href="#定時開放"><img src="images/ui/zh-TW/card-clock.svg" width="400" alt="定時開放：時間到自動開服，關服前提醒，先把玩家送回大廳再關"></a>
  <a href="#一鍵部署"><img src="images/ui/zh-TW/card-restart.svg" width="400" alt="平順重啟：重啟分流時玩家先到大廳，啟動好再送回來"></a>
  <a href="#連線狀態"><img src="images/ui/zh-TW/card-link.svg" width="400" alt="連線狀態：檢查 Java 版和基岩版玩家能不能連上，斷線會寫明原因"></a>
  <a href="#更新"><img src="images/ui/zh-TW/card-update.svg" width="400" alt="檢查更新：自動下載新版並驗證，你按下才安裝，不必停服"></a>
  <a href="#遠端控制面板"><img src="images/ui/zh-TW/card-panel.svg" width="400" alt="遠端控制面板：在瀏覽器裡管理所有分流、玩家、權限組、設定和備份"></a>
</p>

<p align="center">
  <a href="#快速開始">快速開始</a> · <a href="#工作方式">工作方式</a> · <a href="#一鍵部署">一鍵部署</a> · <a href="#效能">效能</a> · <a href="#定時開放">定時開放</a> · <a href="#連線狀態">連線狀態</a><br>
  <a href="#遠端控制面板">遠端控制面板</a> · <a href="#連接埠和檔案">連接埠和檔案</a> · <a href="#更新">更新</a> · <a href="#常見問題">常見問題</a> · <a href="#已知限制">已知限制</a> · <a href="#從原始碼編譯">從原始碼編譯</a>
</p>

> [!NOTE]
> 部署器和控制面板的介面目前**只有簡體中文**，按鈕名稱和本頁的對應字詞相近，例如「一鍵部署」顯示為「一键部署」。

## 快速開始

<p align="center">
  <img src="images/ui/zh-TW/step-1.svg" width="264" alt="1. 下載並解壓縮">
  <img src="images/ui/zh-TW/step-2.svg" width="264" alt="2. 放入分流">
  <img src="images/ui/zh-TW/step-3.svg" width="264" alt="3. 按一鍵部署">
</p>

**你需要**：64 位的 Windows 10、11 或 Windows Server；能連上網路；Paper 系的伺服器核心（Paper、Purpur、Leaf 等），1.13 以上。

1. 從 [Releases](https://github.com/Jinkra/JMSL/releases/latest) 下載 `JMSL-版本號.zip`，**完整解壓縮**，不要直接在壓縮檔裡執行。
2. 在 `servers` 裡給每個分流建一個資料夾，放入伺服器核心。大廳的資料夾叫 `lobby`，其他名字隨意。

   ```text
   JMSL/
   ├─ start-all.bat                ← 按兩下這個
   ├─ deploy/
   ├─ console/
   └─ servers/
      ├─ lobby/
      │  └─ paper-1.21.11.jar      ← 大廳
      └─ survival/
         └─ paper-1.21.11.jar      ← 分流
   ```

3. 按兩下 `start-all.bat`，按「一鍵部署」。缺 Java 時會彈一次管理員授權來安裝。

完成後，Java 版玩家連 `伺服器地址:25565`，基岩版玩家連 `19132`。雲端伺服器還要在安全群組裡放行 **TCP 25565**，以及 **19132 的 TCP 和 UDP**。

想在總覽上看到玩家能不能連上，把玩家用的地址寫進 `deploy/address.txt`，見 [連線狀態](#連線狀態)。

> [!TIP]
> 以前用過的分流可以整個資料夾放進來，存檔和外掛都保留。放之前先把它關掉。

> [!NOTE]
> 一鍵部署會替你同意 [Minecraft EULA](https://www.minecraft.net/eula)，按確認前會先提示。

## 工作方式

<p align="center">
  <img src="images/ui/zh-TW/arch.svg" width="100%" alt="工作方式">
</p>

分流只監聽 `127.0.0.1`，並且只接受帶轉發密鑰的連線，外人不能繞過代理直接進分流。部署器和面板也管理代理，圖裡省略了這兩條線。

關掉部署器視窗不影響正在執行的伺服器，但動態記憶體、優先級調整和定時開放會暫停。

## 一鍵部署

![一鍵部署完成](images/deploy.png)

<details>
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

- **下載只走官方來源**：代理和外掛來自 PaperMC、GeyserMC 和 Hangar，逐個核對 SHA-256，不一致就不用。
- **可以放心重複執行**：已經設好的不動。第一次改動 `velocity.toml`、`server.properties` 這類現有設定前，會在旁邊留一份 `.部署前` 備份。
- **正版驗證自動選擇**：新建代理時，大廳裝了 AuthMe 這類登入外掛就允許離線玩家進，沒裝就打開正版驗證，防止有人冒用管理員的名字。

> [!IMPORTANT]
> 大廳用 AuthMe 登入時，代理和**所有分流**都要裝 AuthMeVelocity，否則沒登入的人能用 `/server` 去別的分流。

## 效能

![效能頁](images/performance.png)

每個分流可以單獨選擇記憶體由誰管：

| | 手動 | 自動 | 動態記憶體 |
| --- | --- | --- | --- |
| **記憶體大小** | 自己填 | 每次啟動前重新計算 | 執行中隨時伸縮，填的是上限 |
| **要不要重新啟動** | 改大小後要 | 下次啟動時用新的大小 | 伸縮不用，開關它或改上限要 |
| **垃圾回收** | 啟動腳本裡寫的 | 啟動腳本裡寫的 | ZGC |
| **適合** | 已經調好的伺服器 | 大多數分流 | 幾個分流輪流有人、記憶體緊張的機器 |

新部署的分流預設自動，原來就有的保持手動，不會擅自接管。

<details>
<summary><b>自動分配怎麼算</b></summary>

- 總記憶體先扣掉系統、資料庫、代理和手動的分流，剩下的依外掛數、最近一週的線上高峰和實際用量來分。
- 每個分流通常在 2 到 12 GB 之間，只有一個分流時最多 16 GB。變化不到 1 GB 就不改。
- 第一次執行時測 CPU 單核速度，分三檔決定預設視距和模擬距離。你自己調低過的不會被抬高。

</details>

<details>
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

<details>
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

![定時開放](images/panel-schedule.png)

1. **到點**：自動啟動，並在大廳公告。
2. **關服前 10、5、1 分鐘**：提醒分流裡的玩家。臨時想多玩一會，按「延長 30 分鐘」。
3. **結束**：倒數 10 秒，把玩家送回大廳，再關服。

只在到點那一刻動作：開放時間裡手動關掉的不會又打開，時間外手動開著的不會被關。

> [!IMPORTANT]
> 部署器視窗要一直開著，定時才會執行。如果錯過了關服時間，重新打開後會補上。

想提前開著分流做準備、又不讓玩家進，再給代理裝上 [JinkraGate](https://github.com/Jinkra/JinkraGate)：沒到開放時間只有管理員能進。

## 連線狀態

部署器和網頁面板的總覽都會顯示 Java 版和基岩版玩家現在能不能連上，每 20 秒查一次。

在 `deploy` 資料夾裡新建 `address.txt`，只寫一行玩家用的地址，例如 `play.example.com`，不用重新啟動。連接埠和網域解析出來的不一樣時寫成 `地址:連接埠`。

| 顯示 | 意思 |
| --- | --- |
| **已連線** | 能從這個地址找到伺服器。沒寫 `address.txt` 時只查本機 |
| **未連線**，代理沒有執行 | 代理沒開，或這個入口沒有啟動，重新啟動一次代理通常能恢復 |
| **未連線**，從外網進不來 | 伺服器在執行，但網域、安全群組或連接埠轉發有問題 |

- Java 版和遊戲一樣先查 SRV 記錄，再問一次伺服器狀態，不是只看連接埠開沒開。
- 基岩版只能查到「找得到伺服器」，後面的 UDP 連線要用手機真正進一次服才能確認。
- 檢查是從伺服器自己發起的。少數網路不支援這樣繞回來，會誤報「未連線」。

## 遠端控制面板

![控制面板總覽](images/panel-status.png)

第一次打開時設定自己的帳號和密碼：

1. 在部署器的總覽裡按「控制面板」。憑證是自動產生的，瀏覽器提示不安全時選「繼續前往」。
2. 填帳號和密碼。設定碼會自動填好；沒有自動填的話，它在伺服器的 `console/data/setup-code.txt` 裡。

![登入頁](images/panel-login.png)

> [!TIP]
> 忘記密碼時，在伺服器上刪掉 `console/data/account.json`，重新整理頁面就能重新設定。修改密碼在面板左下角的鑰匙圖示。

除了主控台，每一頁都把所有分流放在一起，不用來回切換。

| 伺服器設定：各分流的值並排改 | 權限群組：批次分配，可限時 |
| --- | --- |
| ![伺服器設定](images/panel-settings.png) | ![權限群組](images/panel-groups.png) |

<details>
<summary><b>全部頁面</b></summary>

| 頁面 | 內容 |
| --- | --- |
| 總覽 | Java 版和基岩版的連線狀態，每個分流和代理的狀態、線上人數、TPS、記憶體、CPU 和曲線，直接啟動、重新啟動、關閉 |
| 主控台 | 實時記錄檔，依文字和級別篩選，發送指令 |
| 定時開放 | 設定開放時間，延長 30 分鐘 |
| 玩家與封鎖 | 踢出、封鎖、解除封鎖 |
| 白名單 | 每個分流一個開關，批次新增和移除 |
| 權限群組 | LuckPerms 的群組，一次最多改 1000 人，可設 1 分鐘到 10 年的期限 |
| OP | 查看、新增、移除 |
| 遊戲規則 | 依世界修改，立即生效 |
| 伺服器設定 | `server.properties` 常用項和代理的介紹、顯示人數，標明什麼時候生效 |
| 外掛 | 所有分流和代理的外掛和版本 |
| 設定備份 | 每次改設定前自動備份，每個檔案留 40 份，可對比和還原 |
| 操作記錄 | 誰在什麼時候做了什麼，失敗的也有 |

權限群組頁面要求 LuckPerms 使用 PostgreSQL。

</details>

<details>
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
| `deploy/address.txt` | 玩家用的地址，自己新建，用來檢查連線狀態 |
| `deploy/backups/` | 「停服並匯出資料庫」匯出的檔案 |
| `deploy/launcher.log` | 部署器的操作記錄 |
| `console/config.properties` | 面板設定 |
| `console/data/account.json` | 面板的帳號，密碼是加密過的 |
| `console/backups/` | 面板自動保存的設定備份 |

> [!CAUTION]
> `forwarding.secret` 和 `deploy/.db-password` 是密鑰，不要傳給別人，也不要上傳到公開儲存庫。

## 更新

部署器打開時會檢查 GitHub 上的新版，之後每 6 小時一次，也可以按左下角的「檢查更新」。

1. 有新版時自動下載，並和 GitHub 給出的 SHA-256 核對，不一致就不用。
2. 左側出現「更新」按鈕，點開能看到改了什麼。**你確認後才安裝**，不會自己重新啟動。
3. 部署器關掉再打開，控制面板有變化時斷開幾秒。分流和代理不停，玩家不會掉線。

設定、`.bat` 和分流裡的外掛都不會動。舊版留在 `deploy/上一版`，安裝中途失敗會自動換回來。個別版本還要手動更新分流或代理裡的外掛，以 [Releases](https://github.com/Jinkra/JMSL/releases) 裡的說明為準。

<details>
<summary><b>從 1.2.0 或更早的版本更新</b></summary>

這些版本還沒有檢查更新，要手動換一次：

1. 用新包 `deploy` 裡的全部檔案覆蓋原來的，關掉部署器視窗重新打開。不用停服。
2. 關掉控制面板，用新包的 `console/console.jar` 覆蓋原來的，再啟動面板。

不要覆蓋 `servers` 和 `console/config.properties`。

</details>

## 常見問題

<details>
<summary><b>支援 Forge、Fabric 或原版嗎？</b></summary>

不支援。Forge、Fabric、Spigot 和原版核心不能安全地接到代理，部署時會直接提示。請換成 Paper、Purpur 或 Leaf。

</details>

<details>
<summary><b>沒有大廳可以用嗎？</b></summary>

可以。沒有叫 `lobby` 的資料夾時，會先把識別到的第一個分流當作大廳。

</details>

<details>
<summary><b>以後怎麼加分流？</b></summary>

把新資料夾放進 `servers`，再按一次「一鍵部署」。代理正在執行時會自動重新載入，玩家不會掉線。

</details>

<details>
<summary><b>怎麼讓所有分流共用權限群組？</b></summary>

每個分流和代理都裝 LuckPerms 並啟動一次，把它們 `config.yml` 裡的 `storage-method` 改成 `postgresql`，再刪掉 `deploy/.setup-done`，重新打開部署器。它會裝好資料庫並填好連線資訊。

</details>

<details>
<summary><b>基岩版連不上？</b></summary>

防火牆、安全群組和連接埠轉發都要同時放行 19132 的 **TCP 和 UDP**，只放行 UDP 不夠。

</details>

<details>
<summary><b>提示找不到 Java？</b></summary>

需要 Java 25 以上，新版 Velocity 要求這個版本。刪除 `deploy/.setup-done` 後重新打開部署器可以自動安裝，也可以在 `deploy/find-java.bat` 裡指定路徑。

</details>

## 已知限制

- 檢查更新要能連上 GitHub。連不上時不影響其他功能，可以手動下載更新。
- 自動安裝 Java 和 PostgreSQL 還沒有在全新的機器上測試過。
- 自動產生的啟動腳本使用 Java 25。較老的核心可能不支援這麼新的 Java，需要自己寫 `run.bat` 指定舊版；資料夾裡已有啟動腳本時，部署器會沿用。
- CPU 分檔的界線只用一台機器校準過。雲端伺服器上如果不合適，在「效能」頁改為手動。
- 資料庫相關功能只支援本機的 PostgreSQL。

## 從原始碼編譯

<details>
<summary><b>編譯步驟、改成自己的版本、目錄說明</b></summary>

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

### 改成自己的版本

名字、標誌和登入方式都集中在幾個檔案裡，其他程式碼不用動。把要換的檔案依同樣的路徑放進一個資料夾，編譯時加 `-Overlay 資料夾` 就會蓋上去。

| 檔案 | 內容 |
| --- | --- |
| `部署器/brand.ps1`、`logo.png` | 視窗的名字、標誌、更新地址 |
| `控制台/resources/web/brand.js`、`logo.png` | 網頁的名字、標誌 |
| `控制台/resources/brand.properties` | 用哪個登入方式。要接自己的網站就寫一個新的 [`Login`](控制台/src/jinkra/console/Login.java) |

### 目錄

| 路徑 | 內容 |
| --- | --- |
| [`部署器/`](部署器) | 視窗程式，PowerShell 5.1 加 WPF。見 [使用說明](部署器/使用说明.md) |
| [`部署器/tune-plugin/`](部署器/tune-plugin) | JinkraTune，分流外掛：卡頓時調視距，伸縮記憶體 |
| [`控制台/`](控制台) | 遠端控制面板，Java，只依賴 Gson 和 PostgreSQL 驅動程式。見 [使用說明](控制台/使用说明.md) |
| [`控制台/proxy-plugin/`](控制台/proxy-plugin) | JinkraConsole，代理外掛：執行面板和部署器傳給代理的指令，不開連接埠 |
| [`控制台/test/`](控制台/test) | 面板的登入、權限和功能測試 |

</details>

## 意見回饋

遇到問題請提 [Issue](https://github.com/Jinkra/JMSL/issues)，附上 Windows 版本、核心和版本，以及 `deploy/launcher.log` 裡相關的幾行。發之前先刪掉密碼、密鑰和玩家的 IP。

<p align="center">© Made by <a href="https://github.com/Jinkra">Jinkra</a></p>
