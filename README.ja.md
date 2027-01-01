<p align="center">
  <img src="images/ui/ja/hero.svg" width="100%" alt="JMSL：ソフトとバージョンを選んでワンクリック。これで完成">
</p>

<p align="center">
  <a href="README.md">简体中文</a> · <a href="README.en.md">English</a> · <a href="README.zh-TW.md">繁體中文</a> · <b>日本語</b>
</p>

<p align="center">
  <a href="https://github.com/Jinkra/JMSL/releases/latest"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/btn-download-dark.svg"><img src="images/ui/ja/btn-download-light.svg" width="200" alt="ダウンロード"></picture></a>
  <a href="https://jmsl.slatt.cn/ja/"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/btn-site-dark.svg"><img src="images/ui/ja/btn-site-light.svg" width="200" alt="公式サイト"></picture></a>
  <a href="#クイックスタート"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/btn-start-dark.svg"><img src="images/ui/ja/btn-start-light.svg" width="200" alt="クイックスタート"></picture></a>
  <a href="https://github.com/Jinkra/JMSL/issues"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/btn-issue-dark.svg"><img src="images/ui/ja/btn-issue-light.svg" width="200" alt="問題を報告"></picture></a>
</p>

<p align="center">
  <a href="https://github.com/Jinkra/JMSL/releases/latest"><img src="https://img.shields.io/github/v/release/Jinkra/JMSL?label=%E3%83%90%E3%83%BC%E3%82%B8%E3%83%A7%E3%83%B3&color=ffda4d&labelColor=141413&style=flat-square" alt="バージョン"></a>
  <a href="https://github.com/Jinkra/JMSL/releases"><img src="https://img.shields.io/github/downloads/Jinkra/JMSL/total?label=%E3%83%80%E3%82%A6%E3%83%B3%E3%83%AD%E3%83%BC%E3%83%89&color=63d392&labelColor=141413&style=flat-square" alt="ダウンロード"></a>
  <a href="#ライセンス"><img src="https://img.shields.io/static/v1?message=%E7%8B%AC%E8%87%AA&label=%E3%83%A9%E3%82%A4%E3%82%BB%E3%83%B3%E3%82%B9&color=ff4d29&labelColor=141413&style=flat-square" alt="ライセンス"></a>
  <a href="https://github.com/Jinkra/JMSL/commits/main"><img src="https://img.shields.io/static/v1?label=%E9%95%B7%E6%9C%9F%E3%83%A1%E3%83%B3%E3%83%86%E3%83%8A%E3%83%B3%E3%82%B9&message=%E7%B6%99%E7%B6%9A%E7%9A%84%E3%81%AB%E6%9B%B4%E6%96%B0%E4%B8%AD&color=238636&labelColor=141413&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCIgZmlsbD0ibm9uZSIgc3Ryb2tlPSIjZmZmIiBzdHJva2Utd2lkdGg9IjIuMiIgc3Ryb2tlLWxpbmVjYXA9InJvdW5kIiBzdHJva2UtbGluZWpvaW49InJvdW5kIj48cGF0aCBkPSJNMTIgMi41IDQgNS42djUuOWMwIDQuOSAzLjMgOC4zIDggMTAgNC43LTEuNyA4LTUuMSA4LTEwVjUuNnoiLz48cGF0aCBkPSJNOC4zIDEybDIuNiAyLjYgNC44LTUiLz48L3N2Zz4%3D&style=flat-square" alt="長期メンテナンス：継続的に更新中"></a>
</p>

JMSL は、Windows 上に Minecraft のサーバーネットワークを作るツールです。Velocity プロキシの導入、ポートの割り当て、異なるバージョンや統合版への対応を済ませ、順番に起動します。その後の起動と停止、メモリ、公開時間、リモート管理にも使えます。

<p align="center">
  <a href="#ワンクリック構築"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/scene-deploy-dark.svg"><img src="images/ui/ja/scene-deploy-light.svg" width="400" alt="ワンクリック構築：サーバーソフトと Java を自動で入れ、プロキシ、ポートなどを設定"></picture></a>
  <a href="#パフォーマンス"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/scene-memory-dark.svg"><img src="images/ui/ja/scene-memory-light.svg" width="400" alt="メモリと性能を自動で管理：再起動なしでメモリを増減。重い時は描画距離を下げ、後で戻す"></picture></a>
  <a href="#時間指定の公開"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/scene-schedule-dark.svg"><img src="images/ui/ja/scene-schedule-light.svg" width="400" alt="時間指定の公開：時刻になると自動で起動。終了前に知らせ、ロビーへ戻してから停止"></picture></a>
  <a href="#リモートパネル"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/scene-restart-dark.svg"><img src="images/ui/ja/scene-restart-light.svg" width="400" alt="スムーズな再起動：再起動中はロビーで待機。準備ができたら元のサーバーへ"></picture></a>
  <a href="#接続チェック"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/scene-connection-dark.svg"><img src="images/ui/ja/scene-connection-light.svg" width="400" alt="接続チェック：Java 版と統合版から入れるか確認。入れない時は理由も表示"></picture></a>
  <a href="#リモートパネル"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/scene-panel-dark.svg"><img src="images/ui/ja/scene-panel-light.svg" width="400" alt="リモートパネル：サーバー、プレイヤー、権限、設定、バックアップをブラウザで管理"></picture></a>
</p>

<p align="center">
  <a href="#仕組み"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/nav-how-dark.svg"><img src="images/ui/ja/nav-how-light.svg" width="130" alt="仕組み"></picture></a>
  <a href="#ポートとファイル"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/nav-ports-dark.svg"><img src="images/ui/ja/nav-ports-light.svg" width="130" alt="ポートとファイル"></picture></a>
  <a href="#更新"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/nav-update-dark.svg"><img src="images/ui/ja/nav-update-light.svg" width="130" alt="更新"></picture></a>
  <a href="#よくある質問"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/nav-faq-dark.svg"><img src="images/ui/ja/nav-faq-light.svg" width="130" alt="よくある質問"></picture></a>
  <a href="#既知の制限"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/nav-limits-dark.svg"><img src="images/ui/ja/nav-limits-light.svg" width="130" alt="既知の制限"></picture></a>
  <a href="#ライセンス"><picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/nav-license-dark.svg"><img src="images/ui/ja/nav-license-light.svg" width="130" alt="ライセンス"></picture></a>
</p>

> [!NOTE]
> ランチャーとパネルの画面は、今のところ**簡体字中国語のみ**です。画面と見比べられるように、ボタン名には中国語の表記を添えています。

## クイックスタート

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/step-1-dark.svg"><img src="images/ui/ja/step-1-light.svg" width="264" alt="1. ダウンロードして展開: 必ずすべて展開する。 zip の中では実行しない"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/step-2-dark.svg"><img src="images/ui/ja/step-2-light.svg" width="264" alt="2. サーバーを新規作成: JMSL.exe を開き、 ソフトとバージョンを選ぶ"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/step-3-dark.svg"><img src="images/ui/ja/step-3-light.svg" width="264" alt="3. 作成して起動: ダウンロードから起動まで、 あとは JMSL にお任せ"></picture>
</p>

**必要なもの**：64 ビットの Windows 10、11 または Windows Server と、インターネット接続。サーバー jar と Java は自動でダウンロードします。

1. [Releases](https://github.com/Jinkra/JMSL/releases/latest) から `JMSL-バージョン.zip` をダウンロードし、**すべて展開**します。zip の中から直接実行しないでください。

   ```text
   JMSL/
   ├─ JMSL.exe                     ← これを開く
   ├─ start-all.bat                ← 予備。exe がウイルス対策に止められた時に使う
   ├─ deploy/
   ├─ console/
   └─ servers/                     ← サーバーはすべてここ
   ```

2. `JMSL.exe` をダブルクリックし、**サーバーの新規作成**（新建服务器）を押して、用途、サーバーソフト、ゲームのバージョンを選びます。
3. 内容を確認し、**作成して起動**（创建并启动）を押します。続けて[ワンクリック構築](#ワンクリック構築)まで行います。Java 25 がなければ、インストールのために管理者の許可を一度だけ求められます。

終わったら、Java 版は `サーバーのアドレス:25565`、統合版はポート `19132` で接続できます。クラウドサーバーでは、セキュリティグループで **TCP 25565** と、**19132 の TCP と UDP の両方**も開けてください。

プレイヤーが接続できるかを概要画面で確認するには、公開アドレスを `deploy/address.txt` に書きます。[接続チェック](#接続チェック)をご覧ください。

<picture><source media="(prefers-color-scheme: dark)" srcset="images/home-dark.png"><img src="images/home.png" alt="ランチャーの概要画面"></picture>

概要画面では、プレイヤー、プロキシ、各サーバー、データベースのつながりを図で確認でき、対応が必要なことも右側に並びます。サーバーは稼働中が緑、停止中が灰色、起動中と再起動中が黄色、問題があるときは赤です。プロキシは紫のポータル、データベースは青で、Web パネルの概要画面も同じ色分けです。右上のボタンでライトとダークを切り替えられます。

> [!NOTE]
> サーバーを作成して起動するか、構築を行うと、[Minecraft EULA](https://www.minecraft.net/eula) に同意したことになります。確定する前に画面でお知らせします。

### サーバーを新しく作る

<picture><source media="(prefers-color-scheme: dark)" srcset="images/create-dark.png"><img src="images/create.png" alt="サーバーの新規作成画面"></picture>

- **用途は 4 種類**：ロビー（大厅）、サバイバル（生存服）、クリエイティブ（创造服）、自分で決める（自己决定）。用途に合わせてゲームモード、難易度、地形が入り、次の画面で変えられます。
- **サーバーソフトは 3 種類**：Paper、Purpur、Leaf。1.18.2 から最新の安定版まで選べます。
- **Java は自動で用意**：1.21.11 以降は Java 25 を使います。それより古い場合は、そのサーバー専用の Java 17 または 21 を別にダウンロードします。
- **続けて作る**：**作成のみ**（只创建，先不启动）を押し、すべて作ってからまとめて構築できます。

### 今あるサーバーを取り込む

フォルダごと `servers` に入れて、**構築ボタン**（一键部署）を押します。ワールドとプラグインはそのまま残ります。ロビーのフォルダ名は `lobby`、ほかは自由です。Paper 系の 1.13 以降に対応しています。先にサーバーを停止してください。

## 仕組み

<p align="center">
  <img src="images/ui/ja/arch.svg" width="100%" alt="仕組み">
</p>

各サーバーは `127.0.0.1` だけで待ち受け、転送シークレットを持つ接続しか受け付けません。プロキシを通らずに外から直接入ることはできません。ランチャーとパネルはプロキシも管理しますが、図ではその線を省いています。

ウィンドウを閉じても JMSL は通知領域に残り、動的メモリ、優先度の調整、時間指定の公開は動き続けます。通知領域のメニューから終了すると、サーバーは動いたままですが、この 3 つは止まります。タスクバーのアイコンには作業の進み具合が出て、止まっているサービスがあると赤い点が付きます。

## ワンクリック構築

<picture><source media="(prefers-color-scheme: dark)" srcset="images/deploy-dark.png"><img src="images/deploy.png" alt="構築が完了した画面"></picture>

<details open>
<summary><b>ワンクリックで行われること</b></summary>

| 手順 | 内容 |
| --- | --- |
| サーバーの確認 | jar の種類とバージョンを調べ、対応していなければ理由を示して止まる |
| プロキシの設定 | なければ Velocity をダウンロードし、`velocity.toml` と転送シークレットを作る |
| 統合版への対応 | プロキシに Geyser と Floodgate を入れる |
| サーバーの設定 | 30066 から重複しないポートを割り当て、転送を設定し、ViaVersion と ViaBackwards を入れる |
| 環境の準備 | 足りなければ Java 25 や PostgreSQL を入れ、ファイアウォールを開ける |
| メモリの割り当て | このマシンの性能から各サーバーのメモリを決める |
| 起動 | データベース、サーバー、プロキシ、パネルの順に起動する |

</details>

- **何度実行しても安全**：設定済みのものは変えません。`velocity.toml` や `server.properties` などを初めて書き換える前に、末尾が `.部署前` のコピーを隣に残します。
- **オンラインモードは自動で選択**：新しいプロキシでは、ロビーに AuthMe などのログインプラグインがある時だけオフラインのプレイヤーを許可します。なければオンラインモードを有効にし、管理者へのなりすましを防ぎます。
- **複数の回線から最速を自動選択**：ダウンロード前に公式、中国内外のミラー、高速化リレーの速度を同時に測り、速いものを数本使って分割ダウンロードします。途中で切れたり遅くなったりしたら別の回線が引き継ぎ、システムのプロキシにつながらないときは直接接続します。
- **信じるのは公式のチェックサムだけ**：バージョンとチェックサムは公式 API からだけ読み、ミラーはファイルを運ぶだけです。すべて SHA-256 で照合し（Purpur は公式が MD5 のみ提供）、合わなければ別の回線を試し、どれも合わなければ使いません。

| ダウンロード | 公式 | ミラーとリレー |
| --- | --- | --- |
| Paper、Velocity | PaperMC | FastMirror |
| Purpur | PurpurMC | FastMirror |
| Leaf | GitHub | GitHub リレー |
| Minecraft 公式サーバー | Mojang | BMCLAPI |
| Java 17、21、25 | Adoptium（GitHub） | 清華大学・南京大学のミラー、GitHub リレー |
| PostgreSQL | EnterpriseDB | GitHub リレー |
| Geyser、Floodgate | GeyserMC | Modrinth |
| ViaVersion、ViaBackwards | GitHub、Hangar | GitHub リレー |
| JMSL の新バージョン | GitHub | GitHub リレー |

> [!IMPORTANT]
> ロビーで AuthMe を使う場合は、プロキシと**すべてのサーバー**に AuthMeVelocity が必要です。ないと、ログインしていない人が `/server` でほかのサーバーへ移動できてしまいます。

## パフォーマンス

<picture><source media="(prefers-color-scheme: dark)" srcset="images/performance-dark.png"><img src="images/performance.png" alt="パフォーマンス画面"></picture>

メモリの管理方法はサーバーごとに選べます。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/mode-1-dark.svg"><img src="images/ui/ja/mode-1-light.svg" width="264" alt="手動: 自分で決めた量の まま変わらない"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/mode-2-dark.svg"><img src="images/ui/ja/mode-2-light.svg" width="264" alt="自動: 起動のたびに 計算し直す"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/mode-3-dark.svg"><img src="images/ui/ja/mode-3-light.svg" width="264" alt="動的メモリ: 稼働中に増減し、 再起動は不要"></picture>
</p>

| | 手動（手动） | 自動（自动） | 動的メモリ（动态内存） |
| --- | --- | --- | --- |
| **メモリ量** | 自分で指定 | 起動のたびに計算し直す | 稼働中に増減する。指定した値が上限 |
| **再起動** | 量を変えたら必要 | 次の起動から新しい量になる | 増減には不要。オンオフや上限の変更には必要 |
| **GC** | 起動スクリプトのまま | 起動スクリプトのまま | ZGC |
| **向いている用途** | 調整済みのサーバー | ほとんどのサーバー | 人のいる時間がずれるサーバーや、メモリの少ないマシン |

新しく構築したサーバーは自動、もともとあったサーバーは手動のままです。

<details open>
<summary><b>自動割り当ての計算方法</b></summary>

- システム、データベース、プロキシ、手動のサーバーの分を先に引き、残りをプラグイン数、直近 1 週間のピーク人数、実際の使用量で分けます。
- 1 サーバーあたり通常 2～12 GB、1 つだけなら最大 16 GB です。1 GB 未満の差なら変えません。
- 初回に CPU のシングルコア性能を測り、3 段階で描画距離とシミュレーション距離の初期値を決めます。自分で下げた値を上げることはありません。

</details>

<details open>
<summary><b>重い時の動作</b></summary>

各サーバーの JinkraTune プラグインが、10 秒ごとに 1 tick の処理時間を確認します。自動にしたサーバーだけが対象で、1.18.2 以降が必要です。

| 状態 | 動作 |
| --- | --- |
| 2 回続けて 45 ミリ秒以上 | 1 段階下げる。まずシミュレーション距離（最低 4）、次に描画距離（最低 5） |
| 60 ミリ秒以上 | 一度に 2 段階下げる |
| 30 ミリ秒未満が約 2 分続く | 1 段階上げる。描画距離が先。戻してすぐ重くなったら、次は長めに待つ |

変えるのは稼働中の値だけです。設定ファイルには書かないので、再起動すれば元の値に戻ります。

ランチャーはプロセスの優先度も調整します。プロキシとロビーは常に高めで、重いサーバーや、人数がロビー以上のサーバーも上げます。CPU 全体が 80% を超えると、誰もいないサーバーが譲ります。

</details>

<details open>
<summary><b>動的メモリの詳細</b></summary>

- ランチャーが 10 秒ごとに、実際の使用量、人数、マシンの空きメモリから目標値を決めます。JinkraTune がそれに合わせて ZGC の `SoftMaxHeapSize` を変え、使わないメモリをシステムに返します。
- 目標値は厳密な制限ではありません。急に必要になれば、指定した上限まで超えられます。
- メモリが少ない時も、目標値はロビーで 4 GB、ほかのサーバーで 1.5 GB を下回りません。
- 有効にすると起動スクリプトを書き換えます。元のファイルは `run.bat.固定内存` に残り、無効にすると戻ります。
- 1.18.2 以降が必要です。

**新しい地形を大量に生成するサーバーには向きません**。毎回マップを変えるミニゲームなどです。実測では生成が約 3 分の 1 遅くなりました。固定のメモリを使ってください。

</details>

## 時間指定の公開

ロビー以外のサーバーに、公開する時間を分単位で設定できます。時刻は**北京時間**（UTC+8、日本時間より 1 時間遅い）です。ランチャーとパネルのどちらで変えても同じ設定になります。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/hours-1-dark.svg"><img src="images/ui/ja/hours-1-light.svg" width="264" alt="時刻どおりに起動: 自動で起動し、 ロビーに知らせる"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/hours-2-dark.svg"><img src="images/ui/ja/hours-2-light.svg" width="264" alt="終了前に通知: 10、5、1 分前。 30 分の延長も可能"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/hours-3-dark.svg"><img src="images/ui/ja/hours-3-light.svg" width="264" alt="ロビーへ戻して停止: 10 秒の カウントダウン後に停止"></picture>
</p>

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-schedule-dark.png"><img src="images/panel-schedule.png" alt="時間指定の公開"></picture>

1. **開始時刻**：自動で起動し、ロビーに知らせます。
2. **終了の 10、5、1 分前**：そのサーバーのプレイヤーに知らせます。もう少し続けたい時は**30 分延長**（延长 30 分钟）を押します。
3. **終了時刻**：10 秒のカウントダウンの後、プレイヤーをロビーへ戻してから停止します。

動作するのはその時刻だけです。公開時間中に手動で止めたサーバーが勝手に起動したり、時間外に手動で起動したサーバーが止められたりすることはありません。

> [!IMPORTANT]
> 時間指定を使うには、JMSL を起動したままにしてください（通知領域にあれば大丈夫です）。終了時刻を逃した場合は、次に開いた時に処理します。

プレイヤーを入れずに早めに起動して準備したい時は、プロキシに [JinkraGate](https://github.com/Jinkra/JinkraGate) を入れます。公開時刻までは管理者だけが入れます。

## 接続チェック

ランチャーとパネルの概要画面に、Java 版と統合版のプレイヤーが今接続できるかを表示します。確認は 20 秒ごとです。

`deploy` フォルダに `address.txt` を作り、プレイヤーが使うアドレスを 1 行だけ書きます。例：`play.example.com`。再起動は不要です。ドメインから分かるポートと違う場合は `アドレス:ポート` と書きます。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/status-1-dark.svg"><img src="images/ui/ja/status-1-light.svg" width="264" alt="接続済み: このアドレスで サーバーが見つかる"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/status-2-dark.svg"><img src="images/ui/ja/status-2-light.svg" width="264" alt="プロキシが停止中: プロキシの再起動で、 たいてい直る"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/status-3-dark.svg"><img src="images/ui/ja/status-3-light.svg" width="264" alt="外から入れない: ドメイン、ポート転送 などを確認"></picture>
</p>

| 表示 | 意味 |
| --- | --- |
| **接続済み**（已连接） | そのアドレスでサーバーが見つかる。`address.txt` がなければこのマシンだけを確認する |
| **未接続**（未连接）、プロキシが停止中 | プロキシが動いていないか、この入口が起動していない。プロキシを再起動するとたいてい直る |
| **未接続**（未连接）、外から入れない | サーバーは動いているが、ドメイン、セキュリティグループ、ポート転送のどれかに問題がある |

- Java 版は、ゲームと同じように SRV レコードを調べてからサーバーの状態を問い合わせます。ポートが開いているかだけの確認ではありません。
- 統合版で分かるのは、サーバーが見つかることまでです。その先の UDP 通信は、スマートフォンなどで実際に入って確かめてください。
- 確認はサーバー自身から行います。折り返しの通信ができない一部のネットワークでは、誤って「未接続」と出ます。

## リモートパネル

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-status-dark.png"><img src="images/panel-status.png" alt="パネルの概要画面"></picture>

初めて開く時に、自分のユーザー名とパスワードを決めます。

1. ランチャーの概要画面で**コントロールパネルを開く**（打开控制面板）を押します。証明書は自動で作られたものなので、ブラウザの警告が出たら続行を選びます。
2. ユーザー名とパスワードを入力します。セットアップコードは自動で入ります。入らない時は、サーバーの `console/data/setup-code.txt` にあります。

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-login-dark.png"><img src="images/panel-login.png" alt="ログイン画面"></picture>

> [!TIP]
> パスワードを忘れたら、サーバーで `console/data/account.json` を削除し、ページを再読み込みすれば設定し直せます。パスワードの変更は、パネル右上のアイコンからできます。

コンソール以外の画面では、すべてのサーバーをまとめて表示します。切り替える必要はありません。

| サーバー設定：値を並べて変更 | 権限グループ：一括で、期限付きでも設定 |
| --- | --- |
| <picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-settings-dark.png"><img src="images/panel-settings.png" alt="サーバー設定"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-groups-dark.png"><img src="images/panel-groups.png" alt="権限グループ"></picture> |

<details open>
<summary><b>すべての画面</b></summary>

パネルは普段サーバーを管理する人向けで、スマートフォンからも使えます。日常的に使う 6 つの画面は一番上にあります。

| 画面 | 内容 |
| --- | --- |
| 概要（总览） | 各サーバーが開いているか、誰が遊んでいるか、いつ開いていつ閉じるか。起動、再起動、停止もここから。接続先のアドレスと接続状態、対応が必要なことも表示 |
| プレイヤーと BAN（玩家与封禁） | キック、BAN、BAN 解除 |
| ホワイトリスト（白名单） | サーバーごとのスイッチ、一括での追加と削除 |
| 権限グループ（权限组） | LuckPerms のグループ。一度に最大 1000 人、期限は 1 分から 10 年 |
| OP | 確認、追加、削除 |
| 時間指定の公開（定时开放） | 公開時間の設定、30 分延長 |

保守の時だけ使う画面は**その他**（更多）にまとめています。

| 画面 | 内容 |
| --- | --- |
| [ログイン保護](#ログイン保護)（登录防护） | 参加前の QQ グループ確認。サブアカウントと総当たりを防止。通過、凍結、連携解除、ログイン記録 |
| 稼働データ（运行数据） | 各サーバーとプロキシの TPS、メモリ、CPU、グラフ。マシン全体の使用状況も |
| コンソール（控制台） | リアルタイムのログ、文字とレベルでの絞り込み、コマンド送信 |
| ゲームルール（游戏规则） | ワールドごとに変更、すぐに反映 |
| サーバー設定（服务器配置） | `server.properties` の主な項目と、プロキシの説明文、表示人数。いつ反映されるかも表示 |
| プラグイン（插件） | すべてのサーバーとプロキシのプラグインとバージョン |
| 設定のバックアップ（配置备份） | 変更前に自動保存。1 ファイルにつき 40 個まで、比較と復元が可能 |
| 操作履歴（操作记录） | 誰がいつ何をしたか。失敗も記録 |

権限グループの画面を使うには、LuckPerms の保存先を PostgreSQL にする必要があります。

</details>

<details open>
<summary><b>セキュリティ</b></summary>

- **初期状態では外部に非公開**：`127.0.0.1:8768` だけで待ち受け、常に HTTPS です。外から使うには自分で設定を変えます。
- **初回設定にはコードが必要**：コードはサーバー上のファイルにしかないので、他人が先にページを開いてもアカウントは奪えません。
- **パスワードをそのまま保存しない**：ソルト付き PBKDF2-SHA256（60 万回）の結果だけを保存します。
- **総当たり対策**：5 回続けて間違えると 30 秒待ちます。その後は待ち時間が延び、最長 5 分です。
- **自動ログアウト**：30 分操作がないか、ログインから 8 時間たつと、もう一度ログインが必要です。パスワードを変えると全端末がログアウトします。
- **クロスサイトとリバインディング対策**：設定したアドレスだけを受け付け、リクエストの送信元と頻度も確認します。
- **秘密情報は表示しない**：ポート、RCON、データベースのパスワード、転送シークレットは表示せず、パネルから変更もできません。
- **危険な操作は確認してから**：停止、再起動、OP の付与などはもう一度確認します。人がいる時は 10 秒のカウントダウンがあります。

</details>

開き方、外部公開、証明書の設定は[パネルの説明書](控制台/使用说明.md)（中国語）をご覧ください。

### ログイン保護

<picture><source media="(prefers-color-scheme: dark)" srcset="images/panel-guard-dark.png"><img src="images/panel-guard.png" alt="ログイン保護"></picture>

正規認証のないサーバーは、サブアカウント、パスワードの総当たり、他人の名前でのなりすましの標的になりがちです。ログイン保護を有効にすると、新しいプレイヤーは参加前に QQ グループで確認コードを送り、アカウントがその QQ に結び付きます。その後、別の省や回線から入る時は同じ QQ でもう一度確認します（記録だけにもできます）。総当たりは送信元 IP だけを制限し、アカウントはロックしないので、わざと間違えて他人を締め出すことはできません。

QQ グループと中国国内の IP 地域を使うため、主に中国本土のコミュニティ向けです。

<details open>
<summary><b>有効にする手順</b></summary>

**必要なもの**：ロビーの AuthMe（保存先は PostgreSQL）、プロキシとロビー両方の AuthMeVelocity、グループに参加済みの QQ 公式ボット。

1. [リリースページ](https://github.com/Jinkra/JMSL/releases/latest)から `SlattGuard-Velocity` と `SlattGuard-Lobby` をダウンロードし、それぞれプロキシとロビーの `plugins` に入れて、両方を再起動します。JMSL のパッケージには入っていません。
2. `plugins/slattguard/config.properties` を開き、データベースを設定します。JMSL が自動で入れたものなら次のとおりです。

   ```properties
   db.name=jmsl
   db.user=jmsl
   db.password-file=../../deploy/.db-password
   ```

3. パネルの「その他（更多）→ ログイン保護（登录防护）→ 設定（设置）」で AppID とグループ名を入力し、「填写」からボットのシークレットを貼り付けます。
4. グループでボットにメンションして `验证` と送り、「概要（概况）」に戻って「用这个群」を押します。
5. ボットが「正常」になったらスイッチを入れます。準備ができていない間は有効にできないので、全員が入れなくなることはありません。

手順 3 以降はすぐに反映され、再起動は不要です。登録済みのプレイヤーも QQ の登録が必要ですが、先に期限を設定できます。グループ名は接続した全員に見えるので、グループ番号は書かないでください。

</details>

## データベース

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/data-1-dark.svg"><img src="images/ui/ja/data-1-light.svg" width="264" alt="必要な時だけ導入: プラグインが使う時に 自動で入れて接続"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/data-2-dark.svg"><img src="images/ui/ja/data-2-light.svg" width="264" alt="このマシン専用: 127.0.0.1 のみ。 外からは接続できない"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/data-3-dark.svg"><img src="images/ui/ja/data-3-light.svg" width="264" alt="稼働中に書き出し: ワンクリックで保存。 プレイヤーに影響なし"></picture>
</p>

権限グループとプレイヤーのアカウントを PostgreSQL データベースに保存し、全サーバーで共有できます。使うプラグインがなければインストールされず、この画面も表示されません。

<picture><source media="(prefers-color-scheme: dark)" srcset="images/database-dark.png"><img src="images/database.png" alt="データベース画面"></picture>

- **自動インストール**：プラグインが PostgreSQL を使う設定なら、構築時に PostgreSQL 17 を入れ、データベースとアカウントを作り、LuckPerms、AuthMe、HuskHomes を接続します。有効にする方法は[よくある質問](#よくある質問)をご覧ください。
- **バックアップ**：**データベースの書き出し**（导出数据库）を押すと `deploy/backups` に保存されます。接続中のプレイヤーに影響はありません。引っ越しやシャットダウンの前には、先にサーバーを停止することも選べます。
- **新しいマシンへの移行**：書き出したファイルを `import.sql` に変え、新しいマシンの `deploy` に入れると、構築時に自動で取り込まれます。すでにデータがあれば上書きしません。

> [!IMPORTANT]
> 書き出されるのはデータベースだけで、ワールドは含まれません。ワールドは各サーバーのフォルダにあるので、別にバックアップしてください。

## ポートとファイル

| ポート | 用途 | 外部への公開 |
| --- | --- | --- |
| 25565 TCP | Java 版の入口 | 必要 |
| 19132 TCP と UDP | 統合版の入口 | 統合版に対応するなら必要 |
| 30066 以降 TCP | 各サーバー | 不要。このマシンだけで待ち受け |
| 8768 TCP | リモートパネル | 初期状態ではこのマシンからのみ |

<details open>
<summary><b>ファイルの場所</b></summary>

| ファイル | 内容 |
| --- | --- |
| `deploy/tuning.json` | 自動または動的メモリを使うサーバー |
| `deploy/schedule.json` | 時間指定の公開 |
| `deploy/address.txt` | プレイヤーが使うアドレス。接続チェック用に自分で作る |
| `deploy/backups/` | 書き出したデータベース |
| `deploy/java/` | 古いバージョンのサーバー用に別に用意した Java |
| `deploy/launcher.log` | ランチャーの操作履歴 |
| `console/config.properties` | パネルの設定 |
| `console/data/account.json` | パネルのアカウント。パスワードはハッシュ化済み |
| `console/backups/` | パネルが自動で保存した設定のバックアップ |

</details>

> [!CAUTION]
> `forwarding.secret`、`deploy/.db-password`、`plugins/slattguard/qq-secret.txt` は秘密情報です。人に送ったり、公開リポジトリに上げたりしないでください。

## 更新

ランチャーは起動時と、その後 6 時間ごとに GitHub の新しい版を確認します。左下の**更新を確認**（检查更新）からも確認できます。

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/update-1-dark.svg"><img src="images/ui/ja/update-1-light.svg" width="264" alt="取得して照合: SHA-256 が違えば 使わない"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/update-2-dark.svg"><img src="images/ui/ja/update-2-light.svg" width="264" alt="あなたが確認: 変更点を見てから インストール"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/update-3-dark.svg"><img src="images/ui/ja/update-3-light.svg" width="264" alt="サーバーは止まらない: JMSL だけ開き直し、 切断されない"></picture>
</p>

1. 新しい版があれば自動でダウンロードし、GitHub の SHA-256 と照合します。一致しなければ使いません。
2. 左側に**更新**ボタン（更新）が出て、変更点を確認できます。**確定するまでインストールしません**。
3. ランチャーが一度閉じて開き直します。パネルも変わる場合は数秒だけ切れます。サーバーとプロキシは止まらず、プレイヤーも切断されません。

設定、`.bat`、サーバーのプラグインは変わりません。前の版は `deploy/上一版` に残り、途中で失敗すると自動で戻ります。プラグインを手動で入れ替える必要がある版もあります。その場合は [Releases](https://github.com/Jinkra/JMSL/releases) に書いてあります。

<details open>
<summary><b>1.2.0 以前から更新する場合</b></summary>

これらの版には更新の確認機能がないため、一度だけ手動で入れ替えます。

1. 新しいパッケージの `deploy` の中身をすべて上書きし、ランチャーを開き直します。サーバーを止める必要はありません。
2. パネルを止め、`console/console.jar` を新しいものに置き換えて、もう一度起動します。

`servers` と `console/config.properties` は上書きしないでください。

</details>

## よくある質問

<details open>
<summary><b>Forge、Fabric、バニラに対応していますか？</b></summary>

いいえ。Forge、Fabric、Spigot、バニラは安全にプロキシへつなげないため、構築時にお知らせします。Paper、Purpur、Leaf を使ってください。

</details>

<details open>
<summary><b>ロビーなしでも使えますか？</b></summary>

はい。`lobby` というフォルダがなければ、最初に見つかったサーバーをロビーとして扱います。

</details>

<details open>
<summary><b>後からサーバーを追加するには？</b></summary>

**サーバーの新規作成**を押すか、今あるフォルダを `servers` に入れて構築ボタンを押します。動いているプロキシは自動で再読み込みされ、プレイヤーは切断されません。

</details>

<details open>
<summary><b>全サーバーで権限グループを共有するには？</b></summary>

すべてのサーバーとプロキシに LuckPerms を入れて一度起動し、それぞれの `config.yml` の `storage-method` を `postgresql` に変えます。次に `deploy/.setup-done` を削除してランチャーを開き直すと、データベースのインストールと接続設定が行われます。

</details>

<details open>
<summary><b>統合版から接続できません</b></summary>

ファイアウォール、セキュリティグループ、ポート転送のすべてで、19132 の **TCP と UDP** を両方許可してください。UDP だけでは足りません。

</details>

<details open>
<summary><b>Java が見つからないと出ます</b></summary>

新しい Velocity の条件に合わせて、Java 25 以降が必要です。`deploy/.setup-done` を削除してランチャーを開き直すと自動で入ります。`deploy/find-java.bat` でパスを指定することもできます。

</details>

## 既知の制限

- ランチャーとパネルの画面は簡体字中国語のみです。
- 更新の確認には GitHub への接続が必要です。つながらなくてもほかの機能は使え、手動で更新できます。
- Java と PostgreSQL の自動インストールは、まっさらなマシンではまだ試していません。
- `JMSL.exe` にはコード署名がないため、初回に「発行元不明」と表示されることがあります。「詳細情報」から「実行」を選ぶか、`start-all.bat` を使ってください。
- 1.18 より古いバージョンには Java を自動で用意しません。古い Java を指定した `run.bat` が必要になることがあります。すでにある起動スクリプトはそのまま使います。
- CPU の段階分けは 1 台のマシンでしか調整していません。クラウドサーバーで合わなければ、パフォーマンス画面で手動に変えてください。
- データベース関連の機能は、同じマシンの PostgreSQL だけに対応しています。

## ソースからビルド

<details open>
<summary><b>ビルドの手順とフォルダの説明</b></summary>

Windows と JDK 25 以降が必要です。JDK は `C:\Program Files\Eclipse Adoptium` に入れるか、リポジトリのルートに `openjdk-26` として置きます。

リポジトリには第三者のファイルが含まれていません。先に次の場所へ置いてください。

| 置き場所 | 入手先 |
| --- | --- |
| `server/servers/lobby/libraries/` | Leaf または Paper 1.21.11 を一度起動するとできる `libraries` フォルダ |
| `server/servers/lobby/libraries/org/postgresql/postgresql/42.7.5/postgresql-42.7.5.jar` | [Maven Central](https://repo1.maven.org/maven2/org/postgresql/postgresql/42.7.5/)。サーバー jar には含まれていません |
| `server/velocity-4.4.1-1.jar` | [Velocity](https://papermc.io/downloads/velocity) 4.4.1 |

次の順に実行します。

```powershell
powershell -ExecutionPolicy Bypass -File 控制台\build.ps1
powershell -ExecutionPolicy Bypass -File 部署器\build.ps1
```

`部署器\dist\JMSL` にできたフォルダを、丸ごとサーバーへコピーすれば使えます。

**画面だけ見たい場合**：`部署器/` にある 3 つの `部署器预览` を開くか、`python3 控制台/preview/build.py` でパネルのプレビューを作ります。どちらもサンプルデータで、実際のサーバーには触れません。

### フォルダ

| パス | 内容 |
| --- | --- |
| [`部署器/`](部署器) | ランチャー本体。PowerShell 5.1 と WPF。[説明書](部署器/使用说明.md)（中国語） |
| [`部署器/exe/`](部署器/exe) | `JMSL.exe` のソースとアイコン。Windows 付属のコンパイラでビルド |
| [`部署器/tune-plugin/`](部署器/tune-plugin) | JinkraTune。描画距離とメモリを調整するサーバープラグイン |
| [`控制台/`](控制台) | リモートパネル。Java 製で、使うのは Gson と PostgreSQL ドライバーだけ。[説明書](控制台/使用说明.md)（中国語） |
| [`控制台/proxy-plugin/`](控制台/proxy-plugin) | JinkraConsole。パネルとランチャーの命令を実行するプロキシプラグイン。ポートは開かない |
| [`控制台/test/`](控制台/test) | ログイン、権限、機能のテスト |

</details>

## フィードバック

問題があれば [Issue](https://github.com/Jinkra/JMSL/issues) へお寄せください。Windows のバージョン、サーバー jar とそのバージョン、`deploy/launcher.log` の関連する行を添えてください。送る前に、パスワード、シークレット、プレイヤーの IP を消してください。

## ライセンス

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/may-dark.svg"><img src="images/ui/ja/may-light.svg" width="400" alt="できること: 無料で利用（収入のあるサーバーも可）；設定と起動スクリプトの変更；ソースの閲覧、自分用の無改変ビルド；画像、動画、解説の公開"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="images/ui/ja/not-dark.svg"><img src="images/ui/ja/not-light.svg" width="400" alt="できないこと: 改変や、これをもとにした開発；コードや画面のほかへの流用；名前、ロゴ、作者表示の差し替え；転売、転載、再アップロード"></picture>
</p>

**Copyright © 2026 Jinkra. All rights reserved.** JMSL はオープンソースではなく、プロプライエタリソフトウェアです。ソースは、内容を確認できるように公開しているだけです。ダウンロード、インストール、使用のいずれかを行うと、[ライセンス契約](LICENSE)に同意したことになります。

**できること**

1. 自分が所有または管理するコンピューターとサーバーに、台数の制限なく無料で導入して使う。収入のあるサーバーも含みます。
2. JMSL の設定と、JMSL がサーバー用に作った設定や起動スクリプトを変更する。
3. 学習、安全性の確認、問題の報告のためにソースを読む。
4. ソースを変更せずに自分用にビルドする。自分用にバックアップを取る。
5. スクリーンショット、動画、解説、レビューを公開し、このリポジトリにリンクする。

**作者の書面による許可なしにできないこと**

1. JMSL を改変する、これをもとに開発する、派生物を作る。
2. コード、画面、画像、文書の全部または一部をほかのプロジェクトで使う。
3. 改変の有無にかかわらず、再配布、アップロード、ミラーを行う。共有する時はこのリポジトリのリンクを使ってください。
4. 販売、貸与、再許諾をする。有料の製品やサービスに同梱する。
5. 名前、ロゴ、著作権表示、作者表示を消す、差し替える、または別の人が作ったものとして示す。
6. JMSL、JinkraTune、JinkraConsole の名前やロゴを、自分の製品、サービス、サーバーに使う。
7. 逆コンパイルする、または安全対策を回避する。法律が明確に認める場合を除きます。
8. JMSL やそのソースを使って、似た機能の競合製品を作る。

**そのほか**

- サーバー、ワールド、設定、プレイヤーのデータはあなたのものです。
- 契約に違反すると、使用する権利は自動的に終わります。
- JMSL は「現状のまま」提供され、いかなる保証もありません。法律が認める範囲で、作者はワールドの消失などの損害に責任を負いません。バックアップは自分で取ってください。
- サードパーティの部品には、それぞれのライセンスが適用されます。JMSL は Minecraft の公式製品ではなく、Mojang や Microsoft とは関係ありません。

これは要約です。正式な内容は[ライセンス契約の全文](LICENSE)（中国語と英語）をご覧ください。ほかの許可が必要な場合は [Issue](https://github.com/Jinkra/JMSL/issues) でご連絡ください。

<p align="center">© Made by <a href="https://github.com/Jinkra">Jinkra</a></p>
