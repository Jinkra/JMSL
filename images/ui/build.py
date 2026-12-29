#!/usr/bin/env python3
"""生成 README 用的 SVG。改文字或配色后运行：python3 images/ui/build.py"""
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
    'deploy': 'M12 3l8 4.5v9L12 21l-8-4.5v-9zM4 7.5l8 4.5 8-4.5M12 12v9',
    'tune': 'M4 18a8 8 0 1 1 16 0M12 18l4-6M12 6v2M5.5 11l1.6 1',
    'memory': 'M4 8h16v8H4zM8 8V5M12 8V5M16 8V5M8 19v-3M12 19v-3M16 19v-3',
    'clock': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 7.5V12l3 2',
    'restart': 'M20 11a8 8 0 1 0-1.5 6M20 5v6h-6',
    'link': 'M3 12h4l3-7 4 14 3-7h4',
    'update': 'M12 4v11M7.5 10.5 12 15l4.5-4.5M4 20h16',
    'panel': 'M3 5h18v14H3zM3 9.5h18M8 9.5V19',
    'folder': 'M3 6h6l2 2.5h10V19H3z',
    'play': 'M7 4.5v15l12-7.5z',
    'issue': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 7.5v5.5M12 16.4v.1',
}
ORDER = ['deploy', 'tune', 'memory', 'clock', 'restart', 'link', 'update', 'panel']

T = {
 'zh-CN': dict(
    slogan=('把子服放进文件夹，', '点一次，', '群组服就搭好了。'), sub='Windows 上的 Minecraft 群组服部署器',
    alt='JMSL：把子服放进文件夹，点一次，群组服就搭好了',
    cards=[('一键部署', '认出子服和大厅，配好代理、端口', '和防火墙。加新子服也点这一下'),
           ('自动调优', '按机器配置和在线高峰分配资源，', '卡顿时降视距，空闲后恢复'),
           ('动态内存', '子服运行中按实际占用伸缩内存，', '不用重启'),
           ('定时开放', '到点自动开服，关服前提醒，', '把玩家送回大厅再关'),
           ('平滑重启', '重启子服时玩家先去大厅，', '启动好再送回来'),
           ('连接状态', '检查 Java 版和基岩版玩家能不能', '连上，断了会写明原因'),
           ('检查更新', '自动下载新版并校验，', '你点一下才安装，不用停服'),
           ('远程控制面板', '在浏览器里管理所有子服、玩家、', '权限组、配置和备份')],
    steps=[('下载并解压', '完整解压，', '不要在压缩包里运行'), ('放入子服', '每个子服一个文件夹，', '大厅叫 lobby'), ('点一键部署', '双击 start-all.bat，', '剩下的交给 JMSL')],
    btn=('下载最新版', '快速开始', '反馈问题'),
    arch=dict(java='Java 版玩家', bed='基岩版玩家', admin='管理员的浏览器', host='同一台 Windows 机器', proxy='Velocity 代理', fwd='转发密钥',
              lobby='大厅', sub='子服', local='只监听 127.0.0.1', dep='部署器', depd='启停 · 内存 · 定时开放', pan='远程控制面板', pand='玩家 · 配置 · 备份')),
 'zh-TW': dict(
    slogan=('把分流放進資料夾，', '按一下，', '群組伺服器就架好了。'), sub='Windows 上的 Minecraft 群組伺服器部署工具',
    alt='JMSL：把分流放進資料夾，按一下，群組伺服器就架好了',
    cards=[('一鍵部署', '認出分流和大廳，設好代理、連接埠', '和防火牆。加新分流也是按這一下'),
           ('自動調校', '依機器規格和上線高峰分配資源，', '卡頓時降低視距，閒置後恢復'),
           ('動態記憶體', '分流執行中依實際用量伸縮記憶體，', '不必重新啟動'),
           ('定時開放', '時間到自動開服，關服前提醒，', '先把玩家送回大廳再關'),
           ('平順重啟', '重啟分流時玩家先到大廳，', '啟動好再送回來'),
           ('連線狀態', '檢查 Java 版和基岩版玩家能不能', '連上，斷線會寫明原因'),
           ('檢查更新', '自動下載新版並驗證，', '你按下才安裝，不必停服'),
           ('遠端控制面板', '在瀏覽器裡管理所有分流、玩家、', '權限組、設定和備份')],
    steps=[('下載並解壓縮', '完整解壓縮，', '不要在壓縮檔裡執行'), ('放入分流', '每個分流一個資料夾，', '大廳叫 lobby'), ('按一鍵部署', '按兩下 start-all.bat，', '剩下的交給 JMSL')],
    btn=('下載最新版', '快速開始', '回報問題'),
    arch=dict(java='Java 版玩家', bed='基岩版玩家', admin='管理員的瀏覽器', host='同一台 Windows 機器', proxy='Velocity 代理', fwd='轉發密鑰',
              lobby='大廳', sub='分流', local='只監聽 127.0.0.1', dep='部署器', depd='啟停 · 記憶體 · 定時開放', pan='遠端控制面板', pand='玩家 · 設定 · 備份')),
 'en': dict(
    slogan=('Drop your servers in a folder.', 'Click once. ', 'Your network is up.'), sub='Minecraft server network launcher for Windows',
    alt='JMSL: drop your servers in a folder, click once, and your network is up',
    cards=[('One-click deploy', 'Finds your lobby and servers, then sets up', 'the proxy, ports and firewall'),
           ('Auto tuning', 'Splits resources by hardware and peak load,', 'and lowers view distance under lag'),
           ('Dynamic memory', 'Grows and shrinks each server’s memory', 'while it runs, with no restart'),
           ('Scheduled hours', 'Opens on time, warns before closing, and', 'returns players to the lobby first'),
           ('Smooth restarts', 'Players wait in the lobby and are sent', 'back once the server is ready'),
           ('Connection check', 'Shows whether Java and Bedrock players', 'can join, and why if they can’t'),
           ('Verified updates', 'Downloads and checks new versions.', 'Installs only when you click'),
           ('Remote panel', 'Manage servers, players, ranks, settings', 'and backups from your browser')],
    steps=[('Download and unzip', 'Extract everything first.', 'Don’t run it from the zip'), ('Add your servers', 'One folder per server.', 'Name the lobby “lobby”'), ('Click deploy', 'Open start-all.bat and', 'JMSL does the rest')],
    btn=('Download', 'Quick start', 'Get help'),
    arch=dict(java='Java players', bed='Bedrock players', admin='Admin’s browser', host='One Windows machine', proxy='Velocity proxy', fwd='forwarding secret',
              lobby='Lobby', sub='Server', local='127.0.0.1 only', dep='Launcher', depd='power · memory · schedule', pan='Remote panel', pand='players · settings')),
 'ja': dict(
    slogan=('サーバーをフォルダに入れて、', 'ワンクリック。', 'これで完成。'), sub='Windows 用 Minecraft サーバーネットワーク構築ツール',
    alt='JMSL：サーバーをフォルダに入れてワンクリック。これで完成',
    cards=[('ワンクリック構築', 'ロビーと各サーバーを見つけ、プロキシ、', 'ポート、ファイアウォールを設定'),
           ('自動チューニング', '性能とピーク人数に合わせて資源を配分。', '重い時は描画距離を下げ、後で戻す'),
           ('動的メモリ', '稼働中に実際の使用量に合わせて', 'メモリを増減。再起動は不要'),
           ('時間指定の公開', '時刻になると自動で起動。終了前に', '知らせ、ロビーへ戻してから停止'),
           ('スムーズな再起動', '再起動中はロビーで待機。', '準備ができたら元のサーバーへ'),
           ('接続チェック', 'Java 版と統合版から入れるか確認。', '入れない時は理由も表示'),
           ('更新の確認', '新しい版を自動で取得して検証。', 'クリックした時だけインストール'),
           ('リモートパネル', 'サーバー、プレイヤー、権限、設定、', 'バックアップをブラウザで管理')],
    steps=[('ダウンロードして展開', '必ずすべて展開する。', 'zip の中では実行しない'), ('サーバーを入れる', '1 サーバーに 1 フォルダ。', 'ロビーの名前は lobby'), ('構築ボタンを押す', 'start-all.bat を開けば、', 'あとは JMSL にお任せ')],
    btn=('ダウンロード', 'クイックスタート', '問題を報告'),
    arch=dict(java='Java 版プレイヤー', bed='統合版プレイヤー', admin='管理者のブラウザ', host='1 台の Windows マシン', proxy='Velocity プロキシ', fwd='転送シークレット',
              lobby='ロビー', sub='サーバー', local='127.0.0.1 のみ', dep='ランチャー', depd='起動 · メモリ · 時間指定', pan='リモートパネル', pand='プレイヤー · 設定 · 保存')),
}

CSS = ('.f{animation:f 1.6s linear infinite}@keyframes f{to{stroke-dashoffset:-24}}'
       '.p{animation:p 3.2s linear infinite}@keyframes p{from{stroke-dashoffset:0}to{stroke-dashoffset:-100}}'
       '.cur{animation:c 1.4s steps(1) infinite}@keyframes c{55%{opacity:.15}}'
       '.u{animation:u 5s ease-in-out infinite}@keyframes u{50%{transform:translateY(-7px)}}'
       '@media(prefers-reduced-motion:reduce){*{animation:none!important}}')

def text(x, y, s, size, fill=INK, weight=400, anchor='start', extra=''):
    return f'<text x="{x}" y="{y}" font-size="{size}" fill="{fill}" font-weight="{weight}" text-anchor="{anchor}" {extra}>{escape(s)}</text>'

def icon(name, x, y, size=24, color=GOLD):
    return f'<path transform="translate({x} {y}) scale({size/24})" d="{ICON[name]}" fill="none" stroke="{color}" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>'

def svg(lang, w, h, body, label):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" role="img" lang="{lang}" xml:lang="{lang}" aria-label="{escape(label, True)}" '
            f'font-family="{FONT[lang]}"><style>{CSS}</style>{body}</svg>\n')

TONE = {'gold': ('#ffe27a', '#dca62c', '#a67612'), 'white': ('#f7f4ec', '#bdb8ab', '#8a8578'), 'dark': ('#3a3833', '#292724', '#1d1c1a')}

def cube(x, y, s, tone, h=None, cls=''):
    """等距方块，(x, y) 是底面中心，s 是半宽，h 是高"""
    h, (t, l, r), k = h or s * 1.1, TONE[tone], s / 2
    f = lambda pts, c: f'<path d="M{"L".join(f"{a:.1f} {b:.1f}" for a, b in pts)}Z" fill="{c}"/>'
    return (f'<g class="{cls}">' + f([(x - s, y), (x, y + k), (x, y + k - h), (x - s, y - h)], l) + f([(x + s, y), (x, y + k), (x, y + k - h), (x + s, y - h)], r)
            + f([(x - s, y - h), (x, y - k - h), (x + s, y - h), (x, y + k - h)], t) + '</g>')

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
    o.append(f'<g transform="translate(72 78) scale(.86)">{MARK}</g>' + text(72, 208, t['sub'], 19, SOFT))
    o.append(text(72, 296, t['slogan'][0], big, weight=700))
    o.append(f'<text x="72" y="{296+big*1.36:.0f}" font-size="{big}" font-weight="700" fill="{INK}" xml:space="preserve">{escape(t["slogan"][1])}<tspan fill="{GOLD}">{escape(t["slogan"][2])}</tspan></text>')
    o.append(text(72, 424, 'Velocity  ·  Paper  ·  Purpur  ·  Leaf  ·  Geyser', 16, FAINT))
    return svg(lang, W, H, ''.join(o) + f'</g><rect x=".5" y=".5" width="{W-1}" height="{H-1}" rx="19.5" fill="none" stroke="{LINE}"/>', t['alt'])

def card(lang, i):
    name, (t, a, b) = ORDER[i], T[lang]['cards'][i]
    return svg(lang, 420, 124, f'<rect x=".5" y=".5" width="419" height="115" rx="14" fill="{PANEL}" stroke="{LINE}"/>'
               f'<rect x="20" y="22" width="44" height="44" rx="11" fill="#2a2410" stroke="#57470f"/>' + icon(name, 30, 32)
               + text(82, 41, t, 17, weight=650) + text(82, 67, a, 14, SOFT) + text(82, 89, b, 14, SOFT), f'{t}：{a}{b}')

def step(lang, i):
    t, a, b = T[lang]['steps'][i]
    return svg(lang, 278, 158, f'<rect x=".5" y=".5" width="277" height="149" rx="14" fill="{PANEL}" stroke="{GOLD if i == 2 else LINE}"/>'
               + text(22, 50, str(i + 1), 32, GOLD, 700) + icon(['update', 'folder', 'play'][i], 230, 24, 26, FAINT)
               + text(22, 86, t, 17, weight=650) + text(22, 110, a, 13.5, SOFT) + text(22, 130, b, 13.5, SOFT), f'{i+1}. {t}')

def button(lang, i):
    s, main = T[lang]['btn'][i], i == 0
    x = 104 - (28 + sum(15.5 if ord(c) > 0x2e7f else 8.6 for c in s)) / 2
    return svg(lang, 208, 48, f'<rect x=".5" y=".5" width="207" height="47" rx="11" fill="{GOLD if main else RAISED}" stroke="{GOLD if main else EDGE}"/>'
               + icon(['update', 'play', 'issue'][i], round(x), 14, 20, '#1c1602' if main else GOLD) + text(round(x) + 28, 29.5, s, 15.5, '#1c1602' if main else INK, 650), s)

def arch(lang):
    t, W, H = T[lang]['arch'], 1000, 430
    box = lambda x, y, w, h, a, b, tone='dark', s=15: (f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="12" fill="{RAISED}" stroke="{EDGE}"/>' + cube(x + 34, y + h / 2 + 7, 14, tone, 14)
                                               + text(x + 60, y + h / 2 - 3, a, s, weight=650) + text(x + 60, y + h / 2 + 17, b, 12.5, SOFT))
    wire = lambda d, c='#c89a1c', extra='class="f"': f'<path {extra} d="{d}" fill="none" stroke="{c}" stroke-width="2" stroke-dasharray="7 5"/>'
    tag = lambda x, y, s, c=GOLD: text(x, y, s, 12.5, c, 600, 'middle')
    o = [f'<rect x=".5" y=".5" width="{W-1}" height="{H-1}" rx="18" fill="{BG}" stroke="{LINE}"/><rect x="290" y="30" width="684" height="370" rx="16" fill="{PANEL}" stroke="{LINE}"/>',
         text(312, 60, t['host'], 14, FAINT, 600),
         wire('M222 112H318'), wire('M222 192H270V132H318'), wire('M222 332H318', LINK), wire('M530 122H596V104H632M596 122V184H632M596 184V264H632'),
         wire('M530 332H578V226H620', '#6f6b61', ''), wire('M786 318V292', '#6f6b61', ''),
         tag(268, 101, 'TCP 25565'), tag(262, 214, '19132'), tag(268, 321, 'HTTPS 8768', LINK), tag(424, 178, t['fwd'], FAINT), tag(554, 354, 'RCON', FAINT),
         box(26, 80, 196, 62, t['java'], 'Java Edition', 'white', 14), box(26, 162, 196, 62, t['bed'], 'Bedrock Edition', 'white', 14), box(26, 302, 196, 62, t['admin'], 'Web', 'white', 14),
         box(318, 88, 212, 68, t['proxy'], ':25565', 'white'), box(318, 298, 212, 68, t['pan'], t['pand']),
         f'<rect x="620" y="58" width="332" height="234" rx="14" fill="none" stroke="{LINE}"/>']
    o += [box(632, 72 + i * 80 - (i > 0) * 4, 308, 62, t['lobby'] if i == 0 else f'{t["sub"]} {i}', f':{30066+i}   {t["local"]}', 'gold') for i in range(3)]
    o.append(box(632, 318, 308, 62, t['dep'], t['depd']))
    return svg(lang, W, H, ''.join(o), ' → '.join([t['java'] + ' / ' + t['bed'], t['proxy'], t['lobby'] + ' / ' + t['sub']]))

for lang in T:
    d = HERE / lang; d.mkdir(exist_ok=True)
    out = {'hero': hero(lang), 'arch': arch(lang)}
    out |= {f'card-{n}': card(lang, i) for i, n in enumerate(ORDER)}
    out |= {f'step-{i+1}': step(lang, i) for i in range(3)}
    out |= {f'btn-{n}': button(lang, i) for i, n in enumerate(['download', 'start', 'issue'])}
    for n, s in out.items(): (d / f'{n}.svg').write_text(s, encoding='utf-8')
print('完成', sum(1 for _ in HERE.glob('*/*.svg')), '个')
