#!/usr/bin/env python3
"""生成 README 用的 SVG。改文字或配色后运行：python3 images/ui/build.py"""
import math
from html import escape
from pathlib import Path

HERE = Path(__file__).parent
BG, PANEL, RAISED, LINE, EDGE = '#0b0b0a', '#141413', '#1e1d1b', '#2b2a27', '#403e39'
INK, SOFT, FAINT, GOLD, GOOD, LINK = '#f5f2ea', '#aaa598', '#8b867a', '#ffda4d', '#63d392', '#9cc0ff'
FONT = {
    'zh-CN': "'Segoe UI','PingFang SC','Microsoft YaHei','Noto Sans CJK SC',sans-serif",
    'zh-TW': "'Segoe UI','PingFang TC','Microsoft JhengHei','Noto Sans CJK TC',sans-serif",
    'ja': "'Segoe UI','Hiragino Sans','Yu Gothic UI','Meiryo','Noto Sans CJK JP',sans-serif",
    'en': "'Segoe UI',-apple-system,'Helvetica Neue','Noto Sans',Arial,sans-serif",
}
# 字标，画布 358×100，和部署器 brand.ps1 里的一致
MARK = ('<path d="M5.5 62V79.5L20.5 94.5H45.5L60.5 79.5V0M95.5 100V0M168.5 100V0M268 5.5H218.5L203.5 20.5V35L218.5 50H247.5'
        'L262.5 65V79.5L247.5 94.5H198M297.5 0V100" fill="none" stroke="#f5f2ea" stroke-width="11"/>'
        '<path d="M98 0H104L132 47L160 0H166V9L132 63L98 9Z" fill="#f5f2ea"/>'
        '<path class="cur" d="M307 94.5H358" stroke="#ffc93c" stroke-width="11"/>')
ICON = {
    'download': 'M12 4v11M7.5 10.5 12 15l4.5-4.5M4 20h16',
    'start': 'M7 4.5v15l12-7.5z',
    'site': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM3 12h18M12 3c5 5 5 13 0 18M12 3c-5 5-5 13 0 18',
    'issue': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 7.5v5.5M12 16.4v.1',
    'how': 'M9 4h6v5H9zM3 15h6v5H3zM15 15h6v5h-6zM12 9v3M6 15v-3h12v3',
    'ports': 'M9 3v5M15 3v5M6 8h12v4a6 6 0 0 1-12 0zM12 18v3',
    'update': 'M20 11a8 8 0 1 0-1.5 6M20 5v6h-6',
    'faq': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM9.5 9.5a2.5 2.5 0 1 1 3.6 2.2c-.8.4-1.1.9-1.1 1.8M12 16.6v.1',
    'limits': 'M12 4 2.8 20h18.4zM12 10v4.5M12 17.2v.1',
    'license': 'M12 3 4.5 6v5.5c0 4.6 3 7.9 7.5 9.5 4.5-1.6 7.5-4.9 7.5-9.5V6zM8.8 12l2.3 2.3 4.2-4.4',
}
# 功能场景和小目录：文件名 → README 里的第几节（从 0 数）
SCENES = {'deploy': 2, 'memory': 3, 'schedule': 4, 'restart': 6, 'connection': 5, 'panel': 6}
NAV = {'how': 1, 'ports': 8, 'update': 9, 'faq': 10, 'limits': 11, 'license': 14}
NAV_TEXT = {
    'zh-CN': '工作方式|端口和文件|更新|常见问题|已知限制|许可证',
    'zh-TW': '工作方式|連接埠和檔案|更新|常見問題|已知限制|授權條款',
    'en': 'How it works|Ports and files|Updating|FAQ|Known limits|License',
    'ja': '仕組み|ポートとファイル|更新|よくある質問|既知の制限|ライセンス',
}
THEME = {
    'dark': dict(ink='#f5f2ea', soft='#a9a69c', gold='#ffda4d', top='#1d1c1a', left='#121110', right='#0c0c0b', line='#3a3833', off=('#3f3d38', '#2c2a27', '#201f1c'), wire='#a57f22', dot='#fff3b8'),
    'light': dict(ink='#1f2328', soft='#59636e', gold='#9a6b00', top='#f3efe4', left='#ddd6c5', right='#cbc3af', line='#d3cbb8', off=('#d9d3c4', '#beb7a6', '#a59d8b'), wire='#c4941f', dot='#8a5f00'),
}

T = {
    'zh-CN': '快速开始|工作方式|一键部署|性能|定时开放|连接状态|远程控制面板|端口和文件|更新|常见问题|已知限制|从源码编译',
    'zh-TW': '快速開始|工作方式|一鍵部署|效能|定時開放|連線狀態|遠端控制面板|連接埠和檔案|更新|常見問題|已知限制|從原始碼編譯',
    'en': 'Quick start|How it works|One-click deploy|Performance|Scheduled hours|Connection check|Remote panel|Ports and files|Updating|FAQ|Known limits|Build from source',
    'ja': 'クイックスタート|仕組み|ワンクリック構築|パフォーマンス|時間指定の公開|接続チェック|リモートパネル|ポートとファイル|更新|よくある質問|既知の制限|ソースからビルド',
}
ORDER = ['deploy', 'tune', 'memory', 'clock', 'restart', 'link', 'update', 'panel']

T = {
 'zh-CN': dict(
    slogan=('选好核心和版本，', '点一次，', '群组服就搭好了。'), sub='Windows 上的 Minecraft 群组服部署器',
    alt='JMSL：选好核心和版本，点一次，群组服就搭好了',
    cards=[('一键部署', '自动下载核心和 Java，配好代理、', '端口和防火墙，再依次启动'), ('自动管内存和性能', '按实际占用伸缩内存，不用重启；', '卡顿时降视距，空闲后恢复'), ('定时开放', '到点自动开服，关服前提醒，', '把玩家送回大厅再关'), ('平滑重启', '重启子服时玩家先去大厅，', '启动好再送回来'), ('连接状态', '检查 Java 版和基岩版玩家', '能不能连上，断了写明原因'), ('远程控制面板', '在浏览器里管理所有子服、', '玩家、权限组、配置和备份')],
    steps=[('下载并解压', '完整解压，', '不要在压缩包里运行'), ('新建服务器', '双击 JMSL.exe，', '选核心和游戏版本'), ('创建并启动', '下载、配置、启动，', '剩下的交给 JMSL')],
    btn=('下载最新版', '官网', '快速开始', '反馈问题'),
    arch=dict(java='Java 版玩家', bed='基岩版玩家', admin='管理员的浏览器', host='同一台 Windows 机器', proxy='Velocity 代理', fwd='转发密钥',
              db='数据库', dbd='权限组 · 账号', lobby='大厅', sub='子服', local='只监听 127.0.0.1', dep='部署器', depd='启停 · 内存 · 定时开放', pan='远程控制面板', pand='玩家 · 配置 · 备份')),
 'zh-TW': dict(
    slogan=('選好核心和版本，', '按一下，', '群組伺服器就架好了。'), sub='Windows 上的 Minecraft 群組伺服器部署工具',
    alt='JMSL：選好核心和版本，按一下，群組伺服器就架好了',
    cards=[('一鍵部署', '自動下載核心和 Java，設好代理、', '連接埠和防火牆，再依序啟動'), ('自動管理記憶體和效能', '依實際用量伸縮記憶體，不必重啟；', '卡頓時降低視距，閒置後恢復'), ('定時開放', '時間到自動開服，關服前提醒，', '先把玩家送回大廳再關'), ('平順重啟', '重啟分流時玩家先到大廳，', '啟動好再送回來'), ('連線狀態', '檢查 Java 版和基岩版玩家', '能不能連上，斷線會寫明原因'), ('遠端控制面板', '在瀏覽器裡管理所有分流、', '玩家、權限群組、設定和備份')],
    steps=[('下載並解壓縮', '完整解壓縮，', '不要在壓縮檔裡執行'), ('新增伺服器', '按兩下 JMSL.exe，', '選核心和遊戲版本'), ('建立並啟動', '下載、設定、啟動，', '剩下的交給 JMSL')],
    btn=('下載最新版', '官方網站', '快速開始', '回報問題'),
    arch=dict(java='Java 版玩家', bed='基岩版玩家', admin='管理員的瀏覽器', host='同一台 Windows 機器', proxy='Velocity 代理', fwd='轉發密鑰',
              db='資料庫', dbd='權限群組 · 帳號', lobby='大廳', sub='分流', local='只監聽 127.0.0.1', dep='部署器', depd='啟停 · 記憶體 · 定時開放', pan='遠端控制面板', pand='玩家 · 設定 · 備份')),
 'en': dict(
    slogan=('Pick your server software.', 'Click once. ', 'Your network is up.'), sub='Minecraft server network launcher for Windows',
    alt='JMSL: pick your server software, click once, and your network is up',
    cards=[('One-click deploy', 'Downloads server software and Java, then', 'sets up the proxy, ports and firewall'), ('Memory and performance', 'Resizes memory with no restart, and', 'lowers view distance under lag'), ('Scheduled hours', 'Opens on time, warns before closing,', 'and returns players to the lobby first'), ('Smooth restarts', 'Players wait in the lobby and are', 'sent back once the server is ready'), ('Connection check', 'Shows whether Java and Bedrock', 'players can join, and why if they can’t'), ('Remote panel', 'Manage servers, players, ranks,', 'settings and backups in your browser')],
    steps=[('Download and unzip', 'Extract everything first.', 'Don’t run it from the zip'), ('Create a server', 'Open JMSL.exe, then choose', 'the software and version'), ('Create and start', 'Download, setup, launch:', 'JMSL does the rest')],
    btn=('Download', 'Website', 'Quick start', 'Get help'),
    arch=dict(java='Java players', bed='Bedrock players', admin='Admin’s browser', host='One Windows machine', proxy='Velocity proxy', fwd='forwarding secret',
              db='Database', dbd='ranks · accounts', lobby='Lobby', sub='Server', local='127.0.0.1 only', dep='Launcher', depd='power · memory · schedule', pan='Remote panel', pand='players · settings')),
 'ja': dict(
    slogan=('ソフトとバージョンを選んで、', 'ワンクリック。', 'これで完成。'), sub='Windows 用 Minecraft サーバーネットワーク構築ツール',
    alt='JMSL：ソフトとバージョンを選んでワンクリック。これで完成',
    cards=[('ワンクリック構築', 'サーバーソフトと Java を自動で入れ、', 'プロキシ、ポートなどを設定'), ('メモリと性能を自動で管理', '再起動なしでメモリを増減。', '重い時は描画距離を下げ、後で戻す'), ('時間指定の公開', '時刻になると自動で起動。終了前に', '知らせ、ロビーへ戻してから停止'), ('スムーズな再起動', '再起動中はロビーで待機。', '準備ができたら元のサーバーへ'), ('接続チェック', 'Java 版と統合版から入れるか確認。', '入れない時は理由も表示'), ('リモートパネル', 'サーバー、プレイヤー、権限、設定、', 'バックアップをブラウザで管理')],
    steps=[('ダウンロードして展開', '必ずすべて展開する。', 'zip の中では実行しない'), ('サーバーを新規作成', 'JMSL.exe を開き、', 'ソフトとバージョンを選ぶ'), ('作成して起動', 'ダウンロードから起動まで、', 'あとは JMSL にお任せ')],
    btn=('ダウンロード', '公式サイト', 'クイックスタート', '問題を報告'),
    arch=dict(java='Java 版プレイヤー', bed='統合版プレイヤー', admin='管理者のブラウザ', host='1 台の Windows マシン', proxy='Velocity プロキシ', fwd='転送シークレット',
              db='データベース', dbd='権限 · アカウント', lobby='ロビー', sub='サーバー', local='127.0.0.1 のみ', dep='ランチャー', depd='起動 · メモリ · 時間指定', pan='リモートパネル', pand='プレイヤー · 設定 · 保存')),
}

CSS = ('.f{animation:f 1.6s linear infinite}@keyframes f{to{stroke-dashoffset:-24}}'
       '.p{animation:p 3.2s linear infinite}@keyframes p{from{stroke-dashoffset:0}to{stroke-dashoffset:-100}}'
       '.cur{animation:c 1.4s steps(1) infinite}@keyframes c{55%{opacity:.15}}'
       '.u{animation:u 5s ease-in-out infinite}@keyframes u{50%{transform:translateY(-7px)}}'
       '.d{animation:d 6s cubic-bezier(.3,.8,.4,1) infinite backwards}@keyframes d{0%{transform:translateY(-28px);opacity:0}9%,86%{transform:none;opacity:1}94%,100%{opacity:0}}'
       '.m{animation:m 5s ease-in-out infinite}@keyframes m{0%,100%{transform:translateY(0)}50%{transform:translateY(34px)}}'
       '.l{animation:l 6s linear infinite}@keyframes l{0%,8%{opacity:0}14%,72%{opacity:1}80%,100%{opacity:0}}'
       '.g{animation:g 7s ease-in-out infinite}@keyframes g{0%,14%,86%,100%{transform:none}32%,68%{transform:translate(-84px,-42px)}}'
       '.o{animation:o 7s linear infinite}@keyframes o{0%,34%{opacity:1}40%,60%{opacity:0}66%,100%{opacity:1}}'
       '.h{animation:h 6s linear infinite}@keyframes h{to{transform:rotate(360deg)}}'
       '.r{animation:r 3s ease-out infinite backwards;transform-box:fill-box;transform-origin:center}@keyframes r{0%{transform:scale(.35);opacity:.9}100%{transform:scale(1);opacity:0}}'
       '.b{animation:b 4s ease-in-out infinite;transform-box:fill-box}@keyframes b{50%{transform:scaleX(.55)}}'
       '@media(prefers-reduced-motion:reduce){*{animation:none!important}}')

def text(x, y, s, size, fill=INK, weight=400, anchor='start', extra=''):
    return f'<text x="{x}" y="{y}" font-size="{size}" fill="{fill}" font-weight="{weight}" text-anchor="{anchor}" {extra}>{escape(s)}</text>'

def icon(name, x, y, size=24, color=GOLD):
    return f'<path transform="translate({x} {y}) scale({size/24})" d="{ICON[name]}" fill="none" stroke="{color}" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>'

def svg(lang, w, h, body, label):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" role="img" lang="{lang}" xml:lang="{lang}" aria-label="{escape(label, True)}" '
            f'font-family="{FONT[lang]}"><style>{CSS}</style>{body}</svg>\n')

TOOL = ('#8f8a7d', '#625e54', '#474339')
TONE = {'blue': ('#a9c8ff', '#4a7fe0', '#2b4f99'), 'gold': ('#ffe27a', '#dca62c', '#a67612'), 'white': ('#f7f4ec', '#bdb8ab', '#8a8578'), 'dark': ('#3a3833', '#292724', '#1d1c1a')}

def cube(x, y, s, tone, h=None, cls='', style=''):
    """等距方块，(x, y) 是底面中心，s 是半宽，h 是高"""
    h, (t, l, r), k = h or s * 1.1, TONE[tone] if isinstance(tone, str) else tone, s / 2
    f = lambda pts, c: f'<path d="M{"L".join(f"{a:.1f} {b:.1f}" for a, b in pts)}Z" fill="{c}"/>'
    return (f'<g class="{cls}" style="{style}">' + f([(x - s, y), (x, y + k), (x, y + k - h), (x - s, y - h)], l) + f([(x + s, y), (x, y + k), (x, y + k - h), (x + s, y - h)], r)
            + f([(x - s, y - h), (x, y - k - h), (x + s, y - h), (x, y + k - h)], t) + '</g>')

# 标志：和 部署器/exe/icon.py 画的一样，方块搭成的 J，金色方块正要放进来
def logo_mark(s=21):
    c, out = math.cos(math.pi / 6), []
    at = lambda x, y, z: ((x - y) * c * s + s, (x + y) * s / 2 - z * s + s * 3)
    for x, z, y, tone, cls in [(-.12, 1.42, .12, ('#ffe58a', '#ffc93c', '#c98f12'), 'u')] + [(x, z, 0, ('#ffffff', '#f0ebdd', '#b9b2a0'), '') for x, z in ((0, 0), (1, 0), (2, 0), (2, 1), (2, 2), (2, 3))]:
        a, b, e = x + 1, y + 1, z + 1
        faces = [((x, y, e), (a, y, e), (a, b, e), (x, b, e)), ((x, b, z), (a, b, z), (a, b, e), (x, b, e)), ((a, y, z), (a, b, z), (a, b, e), (a, y, e))]
        out.append((x + y + z, f'<g{" class=" + chr(34) + cls + chr(34) if cls else ""}>' + ''.join('<path d="M' + 'L'.join('%.1f %.1f' % at(*p) for p in f) + f'Z" fill="{k}" stroke="{k}" stroke-width=".6"/>' for f, k in zip(faces, tone)) + '</g>'))
    return ''.join(g for _, g in sorted(out, key=lambda i: i[0]))
LOGO = logo_mark()

def hero(lang):
    t, W, H = T[lang], 1200, 480
    U, cx, cy = 45, 900, 158
    P = lambda a, b, z=0: (cx + (a - b) * U, cy + (a + b) * U / 2 - z)
    line = lambda *pts: 'M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in (P(*p) for p in pts))
    o = [f'<defs><clipPath id="r"><rect width="{W}" height="{H}" rx="20"/></clipPath><radialGradient id="g" cx=".74" cy=".5" r=".55"><stop stop-color="#3a2f0c" stop-opacity=".75"/><stop offset="1" stop-color="{BG}" stop-opacity="0"/></radialGradient>'
         f'<linearGradient id="top" x2="0" y2="1"><stop stop-color="#1c1b19"/><stop offset="1" stop-color="#151413"/></linearGradient></defs>'
         f'<g clip-path="url(#r)"><rect width="{W}" height="{H}" fill="{BG}"/><rect width="{W}" height="{H}" fill="url(#g)"/>']
    # 平台
    a0, a1, b0, b1 = -1, 5.6, -1, 5.6
    d = 16; q = [P(a0, b0), P(a1, b0), P(a1, b1), P(a0, b1)]; m = lambda pts, c, s='': f'<path d="M{"L".join(f"{x:.1f} {y:.1f}" for x, y in pts)}Z" fill="{c}" {s}/>'
    low = lambda p: (p[0], p[1] + d)
    o += [m([q[3], q[2], low(q[2]), low(q[3])], '#100f0e'), m([q[2], q[1], low(q[1]), low(q[2])], '#0d0c0c'), m(q, 'url(#top)', f'stroke="{LINE}"')]
    n = [a0 + 1.1 * i for i in range(1, 6)]
    o.append(f'<path d="{"".join(line((k, b0), (k, b1)) + line((a0, k), (a1, k)) for k in n)}" stroke="#262521" fill="none"/>')
    # 线路：玩家 → 代理 → 大厅 → 子服
    ways = [((2.3, 7), (2.3, 2.3), (2.3, -.1)), ((2.3, 7), (2.3, 1.2), (4.6, 1.2), (4.6, -.1)), ((2.3, 7), (2.3, 1.2), (0, 1.2), (0, -.1))]
    o += [f'<path class="f" d="{line(*w)}" fill="none" stroke="#8a6a1a" stroke-width="2.5" stroke-dasharray="7 5"/>' for w in ways]
    o += [f'<path class="p" style="animation-delay:-{i*1.1}s" pathLength="100" d="{line(*w)}" fill="none" stroke="#fff3b8" stroke-width="4.5" stroke-linecap="round" stroke-dasharray="2 98"/>' for i, w in enumerate(ways)]
    for a, b, s, tone, h, cls in [(0, 0, 34, 'gold', 44, ''), (2.3, 0, 34, 'gold', 72, ''), (4.6, 0, 34, 'dark', 34, ''), (2.3, 2.3, 34, 'gold', 40, ''), (2.3, 4.6, 40, 'white', 24, '')]:
        x, y = P(a, b); o.append(cube(x, y, s, tone, h, cls))
        if tone == 'gold': o.append(f'<circle cx="{x+s*.5:.1f}" cy="{y-h*.35+s*.25:.1f}" r="3" fill="{GOOD}"/>')
    x, y = P(0, 0); o.append(cube(x, y - 66, 15, 'gold', 17, 'u'))
    x, y = P(4.6, 0); o.append(f'<g style="animation-delay:-2s" class="u">{cube(x, y - 62, 34, "gold", 30)}</g>')
    # 文字
    big = 46 if lang == 'zh-CN' else 41 if lang == 'zh-TW' else 36 if lang == 'en' else 33
    o.append(f'<g transform="translate(72 66)">{LOGO}</g><g transform="translate(180 84) scale(.74)">{MARK}</g>' + text(72, 208, t['sub'], 19, SOFT))
    o.append(text(72, 296, t['slogan'][0], big, weight=700))
    o.append(f'<text x="72" y="{296+big*1.36:.0f}" font-size="{big}" font-weight="700" fill="{INK}" xml:space="preserve">{escape(t["slogan"][1])}<tspan fill="{GOLD}">{escape(t["slogan"][2])}</tspan></text>')
    o.append(text(72, 424, 'Velocity  ·  Paper  ·  Purpur  ·  Leaf  ·  Geyser', 16, FAINT))
    return svg(lang, W, H, ''.join(o) + f'</g><rect x=".5" y=".5" width="{W-1}" height="{H-1}" rx="19.5" fill="none" stroke="{LINE}"/>', t['alt'])

def plate(x, y, w, c, d=9):
    """等距平台，(x, y) 是中心，w 是半宽"""
    h = w / 2
    return (f'<path d="M{x-w} {y}L{x} {y+h}V{y+h+d}L{x-w} {y+d}Z" fill="{c["left"]}"/><path d="M{x+w} {y}L{x} {y+h}V{y+h+d}L{x+w} {y+d}Z" fill="{c["right"]}"/>'
            f'<path d="M{x-w} {y}L{x} {y-h}L{x+w} {y}L{x} {y+h}Z" fill="{c["top"]}" stroke="{c["line"]}"/>')

def flow(d, c, n=1, wide=2.2):
    return (f'<path class="f" d="{d}" fill="none" stroke="{c["wire"]}" stroke-width="{wide}" stroke-dasharray="7 5"/>'
            + ''.join(f'<path class="p" style="animation-delay:-{i*3.2/n:.1f}s" pathLength="100" d="{d}" fill="none" stroke="{c["dot"]}" stroke-width="{wide*1.9:.1f}" stroke-linecap="round" stroke-dasharray="3 97"/>' for i in range(n)))

def ripple(x, y, w, color=GOOD):
    return ''.join(f'<ellipse class="r" style="animation-delay:{i*1.5}s" cx="{x}" cy="{y}" rx="{w}" ry="{w/2}" fill="none" stroke="{color}" stroke-width="2"/>' for i in range(2))

def draw(name, c):
    X, Y = 200, 98
    P = lambda a, b: (X + (a - b) * 60, Y + (a + b) * 30)   # 平台上的位置，a、b 在 -1 到 1 之间
    o = [plate(X, Y, 122, c)]
    if name == 'deploy':
        for i, (a, b) in enumerate([(-.5, -.5), (.5, -.5), (-.5, .5), (.5, .5)]):
            x, y = P(a, b); o.append(f'<path d="M{x-23} {y}L{x} {y-11.5}L{x+23} {y}L{x} {y+11.5}Z" fill="none" stroke="{c["wire"]}" stroke-dasharray="4 3"/>')
        for i, (a, b) in enumerate([(-.5, -.5), (.5, -.5), (-.5, .5), (.5, .5)]):
            o.append(cube(*P(a, b), 22, 'white' if i == 3 else 'gold', 26, 'd', f'animation-delay:{i*.35:.2f}s'))
    if name == 'memory':
        for i, (a, b, h) in enumerate([(-.62, .0, 62), (0, 0, 74), (.62, 0, 54)]):
            x, y = P(a, b + .12); s_ = 20
            o.append(f'<clipPath id="c{i}"><path d="M{x-s_} {y}L{x} {y+s_/2}L{x+s_} {y}V-60H{x-s_}Z"/></clipPath><g clip-path="url(#c{i})">'
                     + cube(x, y + 40, s_, 'gold', h + 40, 'm', f'animation-delay:-{i*1.7}s') + '</g>')
            x2, y2 = P(a, .72); o.append(f'<circle cx="{x2:.0f}" cy="{y2:.0f}" r="3" fill="{GOOD}"/>')
    if name == 'schedule':
        for i, (a, b) in enumerate([(-.55, .1), (.05, .1), (.65, .1)]):
            x, y = P(a, b); h = [34, 46, 30][i]
            o += [cube(x, y, 21, c['off'], h), cube(x, y, 21, 'gold', h, 'l', f'animation-delay:{i*.5}s')]
        o.append(f'<circle cx="292" cy="40" r="25" fill="{c["top"]}" stroke="{c["gold"]}" stroke-width="2.5"/><path d="M292 40l11 6" stroke="{c["ink"]}" stroke-width="2.5" stroke-linecap="round"/>'
                 f'<path class="h" style="transform-origin:292px 40px" d="M292 40V23" stroke="{c["gold"]}" stroke-width="2.5" stroke-linecap="round"/>')
    if name == 'restart':
        a, b = P(-.62, -.3), P(.7, -.3)
        o += [f'<path class="f" d="M{b[0]-22:.0f} {b[1]+29:.0f}l-84 -42" stroke="{c["wire"]}" stroke-width="2.2" stroke-dasharray="7 5"/>',
              cube(*a, 25, 'gold', 34), cube(*b, 25, c['off'], 34), cube(*b, 25, 'gold', 34, 'o')]
        o += [cube(b[0] - 34 + dx, b[1] + 27 + dy, 7, 'white', 13, 'g', f'animation-delay:{k*.18:.2f}s') for k, (dx, dy) in enumerate([(0, 0), (13, 7), (26, 14)])]
    if name == 'connection':
        x, y = P(.1, -.1)
        o += [ripple(x, y + 4, 88), flow(f'M20 {y-90+20:.0f}L{x:.0f} {y+20-20:.0f}', c), flow(f'M20 {y+90:.0f}L{x:.0f} {y:.0f}', c, 1), cube(x, y, 27, 'gold', 40)]
        o += [cube(30, y - 64, 13, 'white', 15), cube(30, y + 85, 13, 'white', 15), f'<circle cx="{x+14:.0f}" cy="{y-10:.0f}" r="3.5" fill="{GOOD}"/>']
    if name == 'panel':
        o.append(flow('M200 104L254 131', c) + cube(262, 133, 14, 'gold', 17) + flow('M170 104L128 125', c) )
        o.append(cube(120, 104, 14, 'gold', 24))
        bars = ''.join(f'<rect class="b" style="animation-delay:-{i*1.1}s" x="34" y="{26+i*13}" width="{[62,46,54][i]}" height="6" rx="3" fill="{[GOLD,GOOD,GOLD][i]}"/>' for i in range(3))
        o.append(f'<path d="M146 24l6 -3 108 54v68l-6 3z" fill="#8a6212"/><g transform="matrix(1 .5 0 1 146 24)"><rect width="108" height="68" rx="5" fill="#141413" stroke="#dca62c" stroke-width="2.5"/>'
                 f'<path d="M0 15H108M24 15V68" stroke="#403e39"/><circle cx="9" cy="8" r="2.4" fill="{GOLD}"/><path d="M7 26h10M7 36h10M7 46h10" stroke="#8b867a" stroke-width="3" stroke-linecap="round"/>{bars}</g>')
    return ''.join(o)

def scene(lang, i, theme):
    name, c, (t, a, b) = list(SCENES)[i], THEME[theme], T[lang]['cards'][i]
    return svg(lang, 400, 262, draw(name, c) + text(200, 200, t, 18, c['ink'], 700, 'middle') + text(200, 224, a, 14, c['soft'], anchor='middle') + text(200, 244, b, 14, c['soft'], anchor='middle'), f'{t}：{a}{b}')

def step(lang, i, theme):
    c, (t, a, b) = THEME[theme], T[lang]['steps'][i]
    o = [flow('M132 74H268', c) if i < 2 else '', flow('M-4 74H132', c) if i else '', plate(132, 74, 74, c, 7)]
    if i == 0:
        o += [f'<g class="u">{cube(132, 78, 28, "white", 34)}<path d="M125 61.5L125 95.5L139 95.5L139 61.5L111 47.5L97 54.5" fill="none"/>'
              f'<path d="M126 89L138 89L138 55L110 41L98 47L126 61Z" fill="#dca62c"/><path d="M126 61L98 47L110 41L138 55Z" fill="#ffe27a"/></g>']
    if i == 1:
        o += [f'<path d="M84 76L132 52L180 76L132 100Z" fill="#a67612"/><path d="M84 76V66L132 90V100Z" fill="#dca62c"/><path d="M180 76V66L132 90V100Z" fill="#c08c1d"/>']
        o += [cube(x, y, 13, 'gold', 17, 'd', f'animation-delay:{k*.5}s') for k, (x, y) in enumerate([(132, 64), (110, 75), (154, 75)])]
        o += ['<path d="M84 76V66L132 90V100Z" fill="#dca62c"/><path d="M180 76V66L132 90V100Z" fill="#b5831a"/>']
    if i == 2:
        o += [ripple(132, 78, 72)] + [cube(x, y, 15, 'gold', h) for x, y, h in [(132, 60, 40), (104, 74, 24), (160, 74, 30), (132, 90, 18)]]
    return svg(lang, 264, 200, ''.join(o) + f'<text x="132" y="148" font-size="17" font-weight="700" text-anchor="middle" fill="{c["ink"]}"><tspan fill="{c["gold"]}">{i+1}</tspan>  {escape(t)}</text>'
               + text(132, 171, a, 13.5, c['soft'], anchor='middle') + text(132, 190, b, 13.5, c['soft'], anchor='middle'), f'{i+1}. {t}')

# 正文里的小场景，每组三张：文件名 → 文字
CARDS = {
 'zh-CN': dict(
    mode=[('手动', '大小自己填，', '一直不变'), ('自动', '每次启动前，', '重新算一次'), ('动态内存', '运行中随时伸缩，', '不用重启')],
    hours=[('到点开服', '自动启动，', '并在大厅公告'), ('关服前提醒', '提前 10、5、1 分钟，', '可以延长 30 分钟'), ('先送人再关', '倒计时 10 秒，', '玩家回到大厅')],
    status=[('已连接', '能从这个地址', '找到服务器'), ('代理没有运行', '重启一次代理，', '通常能恢复'), ('外网进不来', '检查域名、安全组', '和端口映射')],
    data=[('用到才安装', '有插件要用时，', '自动装好并连上'), ('只给本机用', '只监听 127.0.0.1，', '外网连不到'), ('在线导出', '点一下就备份，', '玩家不受影响')],
    update=[('下载并核对', 'SHA-256 不一致，', '就不用'), ('你来确认', '先看改了什么，', '点了才安装'), ('不停服更新', '只重开 JMSL，', '玩家不掉线')],
    may=('你可以', '免费使用，包括有收入的服务器', '改设置和生成的启动脚本', '查看源码，原样编译给自己用', '发截图、视频和教程'),
    not_=('你不可以', '修改、二次开发或做衍生版', '把代码和界面用到别的项目', '更换名字、标志或作者署名', '转售、转载或重新上传')),
 'zh-TW': dict(
    mode=[('手動', '大小自己填，', '一直不變'), ('自動', '每次啟動前，', '重新算一次'), ('動態記憶體', '執行中隨時伸縮，', '不必重啟')],
    hours=[('時間到開服', '自動啟動，', '並在大廳公告'), ('關服前提醒', '提前 10、5、1 分鐘，', '可以延長 30 分鐘'), ('先送人再關', '倒數 10 秒，', '玩家回到大廳')],
    status=[('已連線', '能從這個地址', '找到伺服器'), ('代理沒有執行', '重啟一次代理，', '通常能恢復'), ('外網進不來', '檢查網域、安全群組', '和連接埠轉發')],
    data=[('用到才安裝', '有外掛要用時，', '自動裝好並連上'), ('只給本機用', '只監聽 127.0.0.1，', '外網連不到'), ('線上匯出', '按一下就備份，', '玩家不受影響')],
    update=[('下載並核對', 'SHA-256 不一致，', '就不用'), ('你來確認', '先看改了什麼，', '按了才安裝'), ('不停服更新', '只重開 JMSL，', '玩家不斷線')],
    may=('你可以', '免費使用，包括有收入的伺服器', '改設定和產生的啟動腳本', '查看原始碼，原樣編譯給自己用', '發截圖、影片和教學'),
    not_=('你不可以', '修改、二次開發或做衍生版', '把程式碼和介面用到別的專案', '更換名字、標誌或作者署名', '轉售、轉載或重新上傳')),
 'en': dict(
    mode=[('Manual', 'You set the size,', 'and it stays there'), ('Auto', 'Worked out again', 'before each start'), ('Dynamic', 'Grows and shrinks', 'with no restart')],
    hours=[('Opens on time', 'Starts by itself and', 'tells the lobby'), ('Warns players', '10, 5 and 1 minutes', 'before closing'), ('Closes gently', '10-second countdown,', 'then back to the lobby')],
    status=[('Connected', 'The server is found', 'at your address'), ('Proxy not running', 'Restarting the proxy', 'usually fixes it'), ('Blocked from outside', 'Check the domain, security', 'group and port forwarding')],
    data=[('Only when needed', 'Installed and connected if', 'a plugin uses it'), ('This machine only', 'Listens on 127.0.0.1,', 'closed to the internet'), ('Export while live', 'One click to back up,', 'players aren’t affected')],
    update=[('Download and check', 'Rejected if the SHA-256', 'doesn’t match'), ('You confirm', 'See what changed', 'before it installs'), ('Servers stay up', 'Only JMSL reopens,', 'players stay connected')],
    may=('You may', 'Use it free, on paid servers too', 'Change settings and start scripts', 'Read the source, build it unchanged', 'Post screenshots, videos and guides'),
    not_=('You may not', 'Modify it or develop it further', 'Reuse its code or interface', 'Replace the name, logo or credit', 'Resell, mirror or re-upload it')),
 'ja': dict(
    mode=[('手動', '自分で決めた量の', 'まま変わらない'), ('自動', '起動のたびに', '計算し直す'), ('動的メモリ', '稼働中に増減し、', '再起動は不要')],
    hours=[('時刻どおりに起動', '自動で起動し、', 'ロビーに知らせる'), ('終了前に通知', '10、5、1 分前。', '30 分の延長も可能'), ('ロビーへ戻して停止', '10 秒の', 'カウントダウン後に停止')],
    status=[('接続済み', 'このアドレスで', 'サーバーが見つかる'), ('プロキシが停止中', 'プロキシの再起動で、', 'たいてい直る'), ('外から入れない', 'ドメイン、ポート転送', 'などを確認')],
    data=[('必要な時だけ導入', 'プラグインが使う時に', '自動で入れて接続'), ('このマシン専用', '127.0.0.1 のみ。', '外からは接続できない'), ('稼働中に書き出し', 'ワンクリックで保存。', 'プレイヤーに影響なし')],
    update=[('取得して照合', 'SHA-256 が違えば', '使わない'), ('あなたが確認', '変更点を見てから', 'インストール'), ('サーバーは止まらない', 'JMSL だけ開き直し、', '切断されない')],
    may=('できること', '無料で利用（収入のあるサーバーも可）', '設定と起動スクリプトの変更', 'ソースの閲覧、自分用の無改変ビルド', '画像、動画、解説の公開'),
    not_=('できないこと', '改変や、これをもとにした開発', 'コードや画面のほかへの流用', '名前、ロゴ、作者表示の差し替え', '転売、転載、再アップロード')),
}
BAD = '#e5705f'

def card(lang, kind, i, theme):
    c, (t, a, b) = THEME[theme], CARDS[lang][kind][i]
    X, Y = 132, 78
    o = []
    if kind in ('hours', 'update'):   # 有先后顺序的，用线连起来
        o += [flow(f'M132 {Y}H268', c) if i < 2 else '', flow(f'M-4 {Y}H132', c) if i else '']
    o.append(plate(X, Y, 74, c, 7))
    box = lambda x, y, s, h: f'<path d="M{x-s} {y}V{y-h}L{x} {y-h-s/2}L{x+s} {y-h}V{y}L{x} {y+s/2}ZM{x-s} {y-h}L{x} {y-h+s/2}L{x+s} {y-h}M{x} {y-h+s/2}V{y+s/2}" fill="none" stroke="{c["wire"]}" stroke-width="1.5" stroke-dasharray="4 3"/>'
    badge = lambda x, y, color, d: f'<circle cx="{x}" cy="{y}" r="12" fill="{c["top"]}" stroke="{color}" stroke-width="2"/><path d="{d}" transform="translate({x} {y})" fill="none" stroke="{color}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>'
    YES, NO = 'M-5 0l3.5 3.5L5 -4', 'M-4 -4l8 8M4 -4l-8 8'
    if kind == 'mode':
        if i == 0: o += [cube(X, Y, 25, 'gold', 38), f'<path d="M{X+34} {Y-42}V{Y-2}M{X+30} {Y-42}h8M{X+30} {Y-2}h8" stroke="{c["gold"]}" stroke-width="2" stroke-linecap="round"/>']
        if i == 1: o += [box(X, Y, 25, 50), cube(X, Y, 25, 'gold', 30, 'd')]
        if i == 2: o += [f'<clipPath id="k"><path d="M{X-25} {Y}L{X} {Y+12.5}L{X+25} {Y}V-60H{X-25}Z"/></clipPath><g clip-path="url(#k)">{cube(X, Y + 34, 25, "gold", 84, "m")}</g>', box(X, Y, 25, 52)]
    if kind == 'hours':
        if i == 0: o += [cube(X, Y, 25, c['off'], 36), cube(X, Y, 25, 'gold', 36, 'l'), f'<circle cx="194" cy="30" r="16" fill="{c["top"]}" stroke="{c["gold"]}" stroke-width="2"/><path d="M194 30l7 4" stroke="{c["ink"]}" stroke-width="2" stroke-linecap="round"/><path class="h" style="transform-origin:194px 30px" d="M194 30V19" stroke="{c["gold"]}" stroke-width="2" stroke-linecap="round"/>']
        if i == 1: o += [ripple(X, Y + 3, 68, c['gold']), cube(X, Y, 25, 'gold', 36), ''.join(f'<text x="{x}" y="{y}" class="u" style="animation-delay:-{d}s" font-size="{s}" font-weight="700" fill="{c["gold"]}" text-anchor="middle">{n}</text>' for n, x, y, s, d in [('10', 72, 44, 17, 0), ('5', 190, 34, 19, 1.5), ('1', 208, 62, 21, 3)])]
        if i == 2: o += [cube(X + 18, Y - 9, 25, c['off'], 36), cube(X + 18, Y - 9, 25, 'gold', 36, 'o')] + [cube(150 + k * 11, 98 + k * 5.5, 6, 'white', 11, 'g', f'animation-delay:{k*.18:.2f}s') for k in range(3)]
    if kind == 'status':
        if i == 0: o += [ripple(X, Y + 3, 68), cube(X, Y, 25, 'gold', 36), badge(188, 30, GOOD, YES)]
        if i == 1: o += [cube(X, Y, 25, c['off'], 36), badge(188, 30, BAD, NO)]
        if i == 2: o += [f'<path d="M10 24L74 56" stroke="{c["wire"]}" stroke-width="2.2" stroke-dasharray="7 5"/>', cube(22, 34, 10, 'white', 12), cube(X + 14, Y, 25, 'gold', 36), badge(82, 58, BAD, NO)]
    if kind == 'data':
        lock = f'<g transform="translate(188 32)"><rect x="-10" y="-3" width="20" height="15" rx="3" fill="{c["gold"]}"/><path d="M-6 -3v-4a6 6 0 0 1 12 0v4" fill="none" stroke="{c["gold"]}" stroke-width="2.6"/></g>'
        if i == 0: o += [box(X, Y, 25, 34), cube(X, Y, 25, 'blue', 34, 'd')]
        if i == 1: o += [cube(X, Y, 25, 'blue', 34), lock]
        if i == 2: o += [ripple(X - 16, Y - 4, 56), cube(X - 16, Y - 8, 23, 'blue', 34), flow(f'M{X-4} {Y}L{X+40} {Y+22}', c), cube(X + 38, Y + 18, 11, 'white', 13, 'u')]
    if kind == 'update':
        if i == 0: o += [box(X, Y, 25, 30), cube(X, Y, 25, 'white', 30, 'd'), badge(188, 34, GOOD, YES)]
        if i == 1: o += [cube(X, Y, 25, 'gold', 30), f'<g class="u"><path d="M146 40l0 25 6 -5 5 11 5 -2 -5 -11 8 0z" fill="{c["ink"]}" stroke="{c["top"]}" stroke-width="1.5"/></g>']
        if i == 2: o += [ripple(X, Y + 3, 70)] + [cube(x, y, 15, 'gold', h) for x, y, h in [(132, 60, 36), (104, 74, 24), (160, 74, 30), (132, 90, 18)]]
    return svg(lang, 264, 200, ''.join(o) + text(132, 148, t, 17, c['ink'], 700, 'middle') + text(132, 171, a, 13.5, c['soft'], anchor='middle') + text(132, 190, b, 13.5, c['soft'], anchor='middle'), f'{t}: {a} {b}')

def terms(lang, ok, theme):
    """许可证的两张卡片"""
    c, (t, *rows), k = THEME[theme], CARDS[lang]['may' if ok else 'not_'], GOOD if ok else BAD
    o = [f'<rect x="1" y="1" width="398" height="226" rx="16" fill="{c["top"]}" stroke="{c["line"]}" stroke-width="1.5"/><path d="M17 1H60" stroke="{k}" stroke-width="3" stroke-linecap="round"/>',
         text(26, 47, t, 20, c['ink'], 700),
         plate(338, 48, 40, c, 5) + (cube(338, 48, 15, 'gold', 22, 'u') if ok else cube(338, 48, 15, c['off'], 22) + f'<path d="M322 24l32 32M354 24l-32 32" stroke="{BAD}" stroke-width="3.5" stroke-linecap="round"/>')]
    for i, r in enumerate(rows):
        y = 100 + i * 32
        o += [f'<circle cx="35" cy="{y-5}" r="9" fill="{k}" fill-opacity=".16"/><path transform="translate(35 {y-5})" d="{"M-4 0l2.8 2.8L4 -3" if ok else "M-3 -3l6 6M3 -3l-6 6"}" fill="none" stroke="{k}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>', text(55, y, r, 15, c['ink'])]
    return svg(lang, 400, 228, ''.join(o), t + ': ' + '; '.join(rows))

def button(lang, i, theme):
    s, main, c = T[lang]['btn'][i], i == 0, THEME[theme]
    x = 100 - (28 + sum(15.5 if ord(k) > 0x2e7f else 8.6 for k in s)) / 2
    return svg(lang, 200, 48, f'<rect x="1" y="1" width="198" height="46" rx="23" fill="{GOLD if main else "none"}" stroke="{GOLD if main else c["wire"]}" stroke-width="1.5"/>'
               + icon(['download', 'site', 'start', 'issue'][i], round(x), 14, 20, '#1c1602' if main else c['gold']) + text(round(x) + 28, 29.5, s, 15.5, '#1c1602' if main else c['ink'], 650), s)

def nav(lang, i, theme):
    s, c = NAV_TEXT[lang].split('|')[i], THEME[theme]
    return svg(lang, 130, 64, icon(list(NAV)[i], 53, 6, 24, c['gold']) + text(65, 52, s, 13, c['ink'], 600, 'middle'), s)

def arch(lang):
    t, c, W, H, U = T[lang]['arch'], THEME['dark'], 1000, 484, 46
    P = lambda a, b: (548 + (a - b) * U, 76 + (a + b) * U / 2)
    way = lambda *pts: 'M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in (P(*p) for p in pts))
    q, d = [P(0, 0), P(9.3, 0), P(9.3, 6), P(0, 6)], 14
    poly = lambda pts, fill, e='': f'<path d="M{"L".join(f"{x:.1f} {y:.1f}" for x, y in pts)}Z" fill="{fill}" {e}/>'
    low = lambda p: (p[0], p[1] + d)
    grey = lambda *pts: f'<path d="{way(*pts)}" fill="none" stroke="#6f6b61" stroke-width="2" stroke-dasharray="4 5"/>'
    blue = dict(c, wire='#5f7fb8', dot='#cfe0ff')
    grid = ''.join(way((k, 0), (k, 6)) for k in range(1, 10)) + ''.join(way((0, k), (9.3, k)) for k in range(1, 6))
    def node(a, b, name, sub, tone='gold', s=26, h=36, at='up'):
        x, y = P(a, b); o = cube(x, y, s, tone, h)
        if tone in ('gold', 'blue'): o += f'<circle cx="{x+s/2:.1f}" cy="{y-h*.3:.1f}" r="2.8" fill="{GOOD}"/>'
        if at == 'up': return o + text(round(x), round(y - h - s / 2 - 25), name, 16, INK, 700, 'middle') + text(round(x), round(y - h - s / 2 - 8), sub, 13.5, SOFT, anchor='middle')
        if at == 'right': return o + text(round(x + s + 12), round(y + 16), name, 16, INK, 700) + text(round(x + s + 12), round(y + 35), sub, 13.5, SOFT)
        return o + text(round(x - s - 14), round(y - 8), name, 16, INK, 700, 'end') + text(round(x - s - 14), round(y + 11), sub, 13.5, LINK if sub.startswith('HTTPS') else GOLD, 600, 'end')
    o = [f'<defs><clipPath id="r"><rect width="{W}" height="{H}" rx="17"/></clipPath><radialGradient id="g" cx=".6" cy=".45" r=".55"><stop stop-color="#3a2f0c" stop-opacity=".75"/><stop offset="1" stop-color="{BG}" stop-opacity="0"/></radialGradient></defs>'
         f'<g clip-path="url(#r)"><rect width="{W}" height="{H}" fill="{BG}"/><rect width="{W}" height="{H}" fill="url(#g)"/>',
         poly([q[3], q[2], low(q[2]), low(q[3])], '#100f0e'), poly([q[2], q[1], low(q[1]), low(q[2])], '#0d0c0c'), poly(q, '#181715', f'stroke="{LINE}"'), f'<path d="{grid}" stroke="#262521" fill="none"/>',
         flow(way((2.2, 1.4), (8.6, 1.4), (8.6, 3.7)), blue), grey((4.6, 5), (4.6, 2.7)), grey((6.7, 5), (6.7, 2.7)), flow(way((-1.9, 4.6), (2.2, 4.6)), c), flow(way((2.2, 8.4), (2.2, 4.6)), c), flow(way((4.6, 8.2), (4.6, 5)), blue),
         flow(way((2.2, 4.6), (2.2, 1.5)), c), flow(way((2.2, 4.6), (2.2, 2.6), (4.5, 2.6), (4.5, 1.4)), c), flow(way((2.2, 4.6), (2.2, 2.6), (6.8, 2.6), (6.8, 1.4)), c),
         node(2.2, 1.5, t['lobby'], ':30066'), node(-1.9, 4.6, t['java'], 'TCP 25565', 'white', 20, 22, 'left'), node(4.5, 1.4, t['sub'] + ' 1', ':30067', h=50), node(6.8, 1.4, t['sub'] + ' 2', ':30068', h=30),
         node(8.6, 3.7, t['db'], t['dbd'], 'blue', 25, 28, 'right'),
         node(2.2, 4.6, t['proxy'], t['fwd'], 'white', 29, 26), node(4.6, 5, t['pan'], 'RCON', TOOL, 24, 26), node(6.7, 5, t['dep'], t['depd'].split(' · ')[0], TOOL, 24, 26),
         node(2.2, 8.4, t['bed'], '19132 TCP + UDP', 'white', 20, 22, 'left'), node(4.6, 8.2, t['admin'], 'HTTPS 8768', 'white', 20, 22, 'left'),
         text(966, 440, t['host'], 16, INK, 700, 'end'), text(966, 461, ':30066+  ' + t['local'], 13.5, SOFT, anchor='end')]
    return svg(lang, W, H, ''.join(o) + f'</g><rect x=".5" y=".5" width="{W-1}" height="{H-1}" rx="16.5" fill="none" stroke="{LINE}"/>', ' → '.join([t['java'] + ' / ' + t['bed'], t['proxy'], t['lobby'] + ' / ' + t['sub'], t['db']]))

for lang in T:
    d = HERE / lang; d.mkdir(exist_ok=True)
    for f in d.glob('*.svg'): f.unlink()
    out = {'hero': hero(lang), 'arch': arch(lang)}
    for th in THEME:
        out |= {f'scene-{n}-{th}': scene(lang, i, th) for i, n in enumerate(SCENES)}
        out |= {f'step-{i+1}-{th}': step(lang, i, th) for i in range(3)}
        out |= {f'btn-{n}-{th}': button(lang, i, th) for i, n in enumerate(['download', 'site', 'start', 'issue'])}
        out |= {f'{k}-{i+1}-{th}': card(lang, k, i, th) for k in ('mode', 'hours', 'status', 'data', 'update') for i in range(3)}
        out |= {'may-' + th: terms(lang, True, th), 'not-' + th: terms(lang, False, th)}
        out |= {f'nav-{n}-{th}': nav(lang, i, th) for i, n in enumerate(NAV)}
    for n, s in out.items(): (d / f'{n}.svg').write_text(s, encoding='utf-8')
print('完成', sum(1 for _ in HERE.glob('*/*.svg')), '个')
