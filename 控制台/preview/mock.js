'use strict'
// 预览用的假后端：数据全在内存里，刷新就复原，不连接任何服务器。
{
  const now = Date.now(), MIN = 60000, uuid = n => { let x = 7; for (const c of n) x = (x * 31 + c.charCodeAt(0)) >>> 0; const s = x.toString(16).padStart(8, '0'); return `${s}-4bb9-3517-8202-${(s + s).slice(0, 12)}` }
  let signed = !/login|setup/.test(location.search), step = null, target = null, proxyStart = now - 21 * 3600e3, rev = 1
  const first = ['Jinkra', 'StarRiver', 'Maple_Leaf', 'Time_Keeper_', 'PixelFox', '.Bedrock_Fox', 'SnowLantern']
  const history = Array.from({ length: 170 }, (_, i) => ({ time: now - (170 - i) * 5000, tps: Math.min(20, 19.96 + Math.sin(i / 9) * .05 - (i > 96 && i < 108 ? 1.9 : 0)), mspt: 11 + Math.sin(i / 7) * 2.4 + (i > 96 && i < 108 ? 24 : 0) + (i % 5) * .5, cpu: .21 + Math.sin(i / 11) * .05 + (i > 96 && i < 108 ? .25 : 0) + (i % 3) * .008, memory: (19.4 + Math.sin(i / 30) * .3) * 2 ** 30, players: 7 }))
  const F = (key, group, label, help, type, value, extra = {}) => ({ key, group, label, help, type, value, options: [], min: 0, max: 300, managed: false, applies: key.startsWith('velocity:') ? 'proxy' : 'server', ...extra })
  const fields = [
    F('motd', '基本', '服务器介绍', '', 'text', '星河生存服 / 欢迎回来', { managed: true }), F('max-players', '基本', '子服人数上限', '满了以后代理也送不进来', 'number', '66', { min: 1, max: 1000 }),
    F('gamemode', '基本', '默认游戏模式', '新玩家第一次进来时的模式', 'choice', 'adventure', { options: ['survival=生存', 'creative=创造', 'adventure=冒险', 'spectator=旁观'] }), F('difficulty', '基本', '难度', '', 'choice', 'peaceful', { options: ['peaceful=和平', 'easy=简单', 'normal=普通', 'hard=困难'] }), F('hardcore', '基本', '极限模式', '死亡后变成旁观者', 'toggle', 'false'),
    F('enforce-whitelist', '准入', '立即踢出名单外的玩家', '移出白名单时立即踢出', 'toggle', 'false'), F('player-idle-timeout', '准入', '挂机多久踢出（分钟）', '0 表示不踢', 'number', '0', { max: 1440 }), F('spawn-protection', '准入', '出生点保护半径', '半径内只有 OP 能改方块，0 为关闭', 'number', '16', { max: 1000 }), F('allow-flight', '准入', '允许飞行', '关闭后，被判定飞行的非创造玩家会被踢出', 'toggle', 'true'),
    F('view-distance', '性能', '视距（区块）', '越大越吃 CPU、内存和带宽', 'number', '8', { min: 2, max: 32 }), F('simulation-distance', '性能', '模拟距离（区块）', '生物和红石的运算范围', 'number', '6', { min: 2, max: 32 }), F('entity-broadcast-range-percentage', '性能', '实体可见距离（%）', '影响能从多远看到生物、烟花等', 'number', '100', { min: 10, max: 1000 }), F('sync-chunk-writes', '性能', '同步写入区块', '关闭更流畅，断电时可能丢最近的改动', 'toggle', 'false'),
    F('resource-pack', '资源包', '资源包地址', 'http 或 https 开头，留空为不使用', 'text', ''), F('require-resource-pack', '资源包', '必须使用资源包', '拒绝的玩家会被断开', 'toggle', 'false'),
    F('velocity:motd', '代理', '代理介绍', '', 'text', '星河生存服 / 欢迎回来', { managed: true }), F('velocity:show-max-players', '代理', '显示的人数上限', '只是显示，不限制人数', 'number', '100', { min: 1, max: 100000 })]
  // 每个子服一份自己的数据；PREVIEW_MULTI 时演示三个子服
  const server = (id, name, port, more) => ({ id, name, port, joined: true, problem: '', up: true, start: now - 21.5 * 3600e3, online: [], white: [], whiteOn: false, ops: ['Jinkra'], bans: [], memory: 4.1, cpu: .05, max: 66,
    fields: fields.filter(f => f.applies === 'server').map(f => ({ ...f })), rules: { ...rules }, ...more })
  const proxyFields = fields.filter(f => f.applies === 'proxy'), changed = list => list.filter(f => !f.managed && f.was !== undefined && f.was !== f.value).map(f => f.label), settle = list => list.forEach(f => { delete f.was })
  const setField = (f, v) => { f.was ??= f.value; f.value = v }
  const backups = [[40, 0, { 'max-players': '50', 'view-distance': '8' }], [26 * 60, 0, { 'spawn-protection': '0' }], [27 * 60, 1, { 'velocity:show-max-players': '66' }]].map(([m, p, was]) => { const t = new Date(now - m * MIN), z = n => String(n).padStart(2, '0'); return { name: `${p ? 'velocity.toml' : 'server.properties'}.${t.getFullYear()}${z(t.getMonth() + 1)}${z(t.getDate())}-${z(t.getHours())}${z(t.getMinutes())}${z(t.getSeconds())}-000`, time: +t, proxy: !!p, was } })
  const G = [['default', '玩家', 0, ['#a7a7a7']], ['vip', '贵宾', 10, ['#e3b0ff', '#a96bff']], ['builder', '建筑师', 20, ['#ff6b6b', '#ffd166', '#63d392', '#4cc9f0']], ['zhuguan', '主管', 80, ['#ffe48a', '#ff9d1e']], ['admin', '管理员', 100, ['#ff9a8b', '#ff4d5e']]].map(([name, label, weight, colors]) => ({ name, label, weight, colors, admin: weight > 50 }))
  const users = [...first, 'Alex_Wu', 'Cloudberry', 'Kirin_07', 'MoonCake', 'PaperCrane', 'RedPanda22', 'Steve_Lee', 'TeaTime'].map((name, i) => ({ uuid: uuid(name), name, primary: i === 0 ? 'admin' : i === 1 ? 'zhuguan' : 'default', groups: [i === 0 && 'admin', i === 1 && 'zhuguan', i % 5 === 2 && 'builder', i % 4 === 3 && 'vip'].filter(Boolean).map(group => ({ group, value: true, server: 'global', world: 'global', contexts: '{}', expiry: group === 'vip' ? Math.floor(now / 1000) + 7 * 86400 : 0 })) }))
  const rules = { advance_time: 'false', advance_weather: 'false', pvp: 'false', keep_inventory: 'true', fall_damage: 'false', immediate_respawn: 'true', natural_health_regeneration: 'true', respawn_radius: '0', spawn_mobs: 'false', spawn_monsters: 'false', spawn_phantoms: 'false', mob_griefing: 'false', tnt_explodes: 'false', block_drops: 'true', random_tick_speed: '0', spread_vines: 'false', show_death_messages: 'true', show_advancement_messages: 'false', log_admin_commands: 'true', command_blocks_work: 'true', max_block_modifications: '32768' }
  const servers = [server('lobby', '大厅', 30066, { online: [...first], white: ['StarRiver', 'Maple_Leaf', 'Time_Keeper_', 'PixelFox'], whiteOn: true, memory: 16.9, cpu: .14, bans: [{ name: 'xX_Griefer_Xx', reason: '在大厅放岩浆', created: '2026-12-20 21:14:08 +0800' }] })]
  if (window.PREVIEW_MULTI) {
    servers[0].memory = 10.2
    servers.push(server('survival', '生存服', 30067, { online: ['Alex_Wu', 'Cloudberry', 'Kirin_07', 'MoonCake', 'RedPanda22'], start: now - 5 * 3600e3, memory: 6.4, cpu: .09, max: 40 }), server('bingo', 'Bingo', 30068, { online: ['TeaTime'], memory: 3.1, cpu: .06, max: 40 }), server('creative', '创造服', 30069, { up: false, joined: false, problem: '还没写进代理的 velocity.toml，玩家进不去' }))
    const f = servers[1].fields, set = (key, value) => { const x = f.find(x => x.key === key); x.value = value; delete x.was }
    set('gamemode', 'survival'); set('difficulty', 'hard'); set('max-players', '40')
    Object.assign(servers[1].rules, { advance_time: 'true', advance_weather: 'true', spawn_mobs: 'true', spawn_monsters: 'true', fall_damage: 'true', keep_inventory: 'false', random_tick_speed: '3' })
    setField(f.find(x => x.key === 'simulation-distance'), '8')
  }
  setField(servers[0].fields.find(f => f.key === 'view-distance'), '10')
  const cn = m => new Date(Date.now() + 8 * 3600e3 + m * MIN).toISOString().slice(0, 16).replace('T', ' ')
  const schedule = window.PREVIEW_MULTI ? { survival: { on: true, from: cn(-90), to: cn(150) }, creative: { on: true, from: cn(1500), to: cn(4000) } } : {}
  const of = id => servers.find(s => s.id === id) || servers[0], several = b => b.server === '*' ? servers : [of(b.server)], where = b => servers.length < 2 ? '' : b.server === '*' || b.servers?.length === servers.length ? '全部子服：' : b.servers ? b.servers.map(id => of(id).name).join('、') + '：' : of(b.server).name + '：'
  const audits = [['重载代理配置', 'velocity reload', 12], ['修改配置', '视距（区块）：8 → 10', 18], ['控制台命令', '大厅：jfw schedule list', 25], ['踢出玩家', 'xX_Griefer_Xx：在大厅放岩浆', 63, false], ['白名单', '添加 Time_Keeper_、PixelFox', 1100], ['修改 gamerule', 'minecraft:overworld pvp：true → false', 1190], ['加入权限组', 'Maple_Leaf → builder', 1310], ['登录', '', 1330]].map(([action, detail, m, ok = true]) => ({ time: now - m * MIN, user: 'Jinkra', ip: '192.0.2.10', action, detail, ok }))
  const plug = (name, version, description, file, mb, more = {}) => ({ name, version, description, file, size: mb * 2 ** 20, modified: now - 9e7, pending: false, broken: false, ...more })
  const plugins = { lobby: [plug('AuthMe', '5.7.0', '登录和注册', 'AuthMe-5.7.0.jar', .9), plug('AxiomPaper', '6.0.1+1.21.11', '', 'AxiomPaperPlugin-6.0.1-for-MC1.21.11.jar', 7.1), plug('Citizens', '2.0.43', '', 'Citizens-2.0.43-b4220.jar', 4.2), plug('', '', '', 'core.jar', .1, { broken: true }), plug('JinkraFireworks', '1.6.2', '可热重载的烟花秀', 'JinkraFireworks.jar', .1, { pending: true }), plug('LuckPerms', '5.5.61', 'A permissions plugin', 'LuckPerms-Bukkit-5.5.61.jar', 1.4), plug('JinkraLittleSkin', '1.1.0', 'LittleSkin 和正版皮肤', 'JinkraLittleSkin.jar', .01), plug('ViaVersion', '5.13.2', 'Allow newer clients to join older server versions', 'ViaVersion-5.13.2.jar', 6.3)], proxy: [plug('Geyser', '2.9.0', '', 'Geyser-Velocity.jar', 17), plug('LuckPerms', '5.5.61', 'A permissions plugin', 'LuckPerms-Velocity-5.5.61.jar', 1.4), plug('MiniMOTD', '2.2.4', '', 'minimotd-velocity-2.2.4.jar', .8), plug('JinkraConsole', '1.0.0', '网页控制台的命令通道', 'JinkraConsole.jar', .01), plug('TAB', '6.1.0', '', 'TAB.v6.1.0.jar', 8)] }
  const log = { lobby: ['[18:52:45] [Server thread/INFO]: [JinkraFireworks] 核心已启动，演出 2 场', '[18:52:51] [Server thread/INFO]: Jinkra issued server command: /jfw play newyear2027', '[18:52:51] [Server thread/INFO]: [JinkraFireworks] 播报：烟花燃放开始：新年烟花', '[18:53:20] [Server thread/WARN]: Can\'t keep up! Is the server overloaded? Running 2104ms or 42 ticks behind', '[18:56:03] [Server thread/INFO]: [JinkraFireworks] 播报：烟花燃放结束：新年烟花', '[19:02:11] [Async Chat Thread - #12/INFO]: [大厅][主管] StarRiver: 新年快乐！', '[19:03:40] [ForkJoinPool.commonPool-worker-1/ERROR]: [SkinsRestorer] Error while clearing skin', 'net.skinsrestorer.shared.exception.DataRequestExceptionShared: Failed to get profile', '\tat net.skinsrestorer.shared.connections.MojangAPIImpl.getProfile(MojangAPIImpl.java:240)', '[19:05:02] [Server thread/INFO]: SnowLantern joined the game'], proxy: ['[18:05:20 INFO]: Listening on /[0:0:0:0:0:0:0:0]:25565', '[18:05:21 INFO] [geyser]: Started Geyser on UDP port 19132', '[19:05:01 INFO]: [connected player] SnowLantern (/192.0.2.44:51022) has connected'] }
  for (const s of servers.slice(1)) { plugins[s.id] = plugins.lobby.filter(p => /LuckPerms|ViaVersion/.test(p.name)); log[s.id] = [`[13:58:02] [Server thread/INFO]: Starting minecraft server version 1.21.11`, `[13:58:09] [Server thread/INFO]: Done (6.812s)! For help, type "help"`, ...s.online.map((n, i) => `[1${4 + i % 5}:2${i}:11] [Server thread/INFO]: ${n} joined the game`)] }
  const add = (action, detail, ok = true) => audits.unshift({ time: Date.now(), user: 'Jinkra', ip: '192.0.2.10', action, detail, ok })
  const no = (status, error, confirm = false) => { throw { status, error, confirm } }
  const later = (texts, done) => { const next = () => { step = texts.shift() || null; if (step) setTimeout(next, 2500); else { target = null; done() } }; next() }
  let batch = { running: false, title: '', done: 0, total: 0, changed: 0, skipped: 0, failed: [] }

  const guard = { on: true, secret: true, rev: 'a1', values: { 'qq.app-id': '1020304050', 'qq.group-name': '星河服务器群', 'qq.group-openid': 'A1B2C3D4E5F6', 'env.mode': 'observe', 'bind.grace-until': '2027-01-15', admins: 'Jinkra', 'code.seconds': '180', 'pass.minutes': '10', 'limit.fails-per-ip': '10', 'limit.fails-minutes': '30', 'limit.fail-names-per-ip': '3', 'limit.register-per-ip': '3', 'limit.ip-whitelist': '' },
    blocked: [{ name: 'moonrabbit', place: '广东省 移动', why: 'BIND', at: now - 2 * MIN }, { name: 'steve_lee', place: '北京市 联通', why: 'LOGIN', at: now - 6 * MIN }], limits: [{ ip: '198.51.100.24', reason: 'FAIL_NAMES', until: now + 41 * MIN }],
    players: first.map((n, i) => ({ name: n.toLowerCase(), registered: true, qq: i < 4 ? n + ' 的群名片' : null, frozen: i === 3, alert: i === 1, voucher: i === 5 ? 'Jinkra' : null, exempt: i === 2, env: i < 6 ? ['江苏省 电信', '上海市 联通'].slice(0, i % 2 + 1).join('、') : null })),
    events: [['LOGIN_OK', 'jinkra', 1, 'TRUSTED 江苏省 电信'], ['CODE_ISSUED', 'moonrabbit', 2, 'BIND 广东省 移动'], ['IP_LIMIT', 'maple_leaf', 19, 'FAIL_NAMES'], ['LOGIN_FAIL', 'maple_leaf', 19], ['LOGIN_FAIL', 'pixelfox', 20], ['LOGIN_FAIL', 'starriver', 21], ['WOULD_VERIFY', 'snowlantern', 50, '浙江省 电信'], ['BOUND', 'pixelfox', 95], ['CODE_VERIFIED', 'pixelfox', 97]].map(([type, name, m, detail]) => ({ type, name, at: now - m * MIN, ip: /VERIFIED/.test(type) ? null : m > 15 && m < 30 ? '198.51.100.24' : '192.0.2.' + (10 + m % 40), detail })) }
  const GF = [['qq.app-id', 'QQ 机器人', 'AppID', 'QQ 开放平台里机器人的 AppID'], ['qq.group-name', 'QQ 机器人', '群名称', '玩家被拦时看到“请在……发送”。任何人都能看到，不要写群号'], ['qq.group-openid', 'QQ 机器人', '验证群', '机器人用的群编号，和群号不同。在群里发“验证”后，可以在“概况”里直接选'], ['env.mode', '规则', '陌生环境登录', '换了省份或运营商时。刚上线建议先只记录，看几天再改', 'choice', ['observe=只记录，不拦', 'enforce=要求 QQ 验证']], ['bind.grace-until', '规则', '老账号绑定截止日', '这天之前，没绑定 QQ 的老账号可以直接进。留空表示立即要求绑定', 'date'], ['admins', '规则', '游戏里能用 /yz 的玩家', '用英文逗号隔开'],
    ['code.seconds', '规则', '验证码有效时间（秒）', '', 'number'], ['pass.minutes', '规则', '验证后多久内要进服（分钟）', '管理员放行也用这个时间', 'number'], ['limit.fails-per-ip', '限制', '同一 IP 输错几次密码后限制', '只限制这个 IP，不会锁账号', 'number'], ['limit.fails-minutes', '限制', '限制多久（分钟）', '', 'number'], ['limit.fail-names-per-ip', '限制', '同一 IP 试错几个账号后限制', '', 'number'], ['limit.register-per-ip', '限制', '同一 IP 每天最多注册几个', '', 'number'], ['limit.ip-whitelist', '限制', '不受次数限制的 IP', '例如网吧、学校，用英文逗号隔开']]
  const read = (path, q) => {
    const S = of(q.get('server'))
    switch (path) {
      case '/api/login': return { setup: /setup/.test(location.search) }
      case '/api/me': return signed ? { name: 'Jinkra', csrf: 'preview' } : no(401, '')
      case '/api/status': {
        const t = Date.now(), last = history.at(-1), live = servers.filter(s => s.up), count = live.reduce((n, s) => n + s.online.length, 0)
        if (t - last.time > 4500) history.push({ time: t, cpu: .2 + Math.random() * .06, memory: (2.6 + live.reduce((n, s) => n + s.memory, 0)) * 2 ** 30, tps: 19.97, mspt: 10 + Math.random() * 4 })
        const view = h => ({ time: h.time, cpu: h.cpu, memory: h.memory, players: count, servers: Object.fromEntries(servers.map((s, i) => [s.id, s.up ? { tps: h.tps, mspt: h.mspt * (i ? .6 : 1), players: s.online.length } : { players: 0 }])) })
        const p = history.at(-1), at = view(p)
        return { time: t, step, target, schedule, launcher: true, entrance: { java: { state: 'up', address: 'play.example.com' }, bedrock: { state: window.PREVIEW_DOOR ?? 'up', address: 'play.example.com', port: 19132 } }, pending: { servers: Object.fromEntries(servers.map(s => [s.id, s.up ? changed(s.fields) : []])), proxy: changed(proxyFields) }, missing: window.PREVIEW_MULTI ? ['event'] : [],
          servers: servers.map(s => ({ id: s.id, name: s.name, port: s.port, joined: s.joined, problem: s.problem, up: s.up, players: s.up ? s.online.map(name => ({ name, uuid: uuid(name) })) : [], ...(s.up && { memory: s.memory * 2 ** 30, cpu: s.cpu, started: s.start, maxPlayers: s.max, ...at.servers[s.id], players: s.online.map(name => ({ name, uuid: uuid(name) })) }) })),
          proxy: { up: true, memory: 1.8 * 2 ** 30, cpu: .02, started: proxyStart }, database: { up: true }, cpu: p.cpu, memory: { used: p.memory, total: 24 * 2 ** 30 }, disk: { used: 4.9 * 2 ** 30, total: 160 * 2 ** 30 }, history: history.filter(h => t - h.time < 15 * MIN).map(view) }
      }
      case '/api/ops': return { ops: S.ops.map(name => ({ name, uuid: uuid(name), level: 4 })) }
      case '/api/whitelist': return { on: S.whiteOn, kick: false, easy: false, players: S.white.map(name => ({ name, uuid: uuid(name) })) }
      case '/api/bans': return { bans: S.bans }
      case '/api/settings': return { rev: String(rev), pending: changed(S.fields).length > 0, fields: [...S.fields, ...proxyFields].map(f => ({ ...f, pending: (f.applies === 'proxy' || S.up) && f.was !== undefined && f.was !== f.value })) }
      case '/api/backups': { const mine = backups.filter(b => b.proxy || S === servers[0]); if (!q.get('name')) return { backups: mine }; const b = backups.find(b => b.name === q.get('name')); return { rev: String(rev), changes: Object.entries(b.was).map(([key, was]) => { const f = [...S.fields, ...proxyFields].find(f => f.key === key); return { key, label: f.label, was, now: f.value } }).filter(c => c.was !== c.now) } }
      case '/api/plugins': return { plugins: plugins[q.get('server')] }
      case '/api/log': { const l = log[q.get('server')], from = Number(q.get('from')); return { text: l.slice(Math.max(0, from)).map(x => x + '\n').join(''), pos: l.length, id: 'x', reset: from < 0 } }
      case '/api/groups': return { primaryStored: false, total: users.length, groups: G.map(g => ({ ...g, members: g.name === 'default' ? users.filter(u => !u.groups.length).length : users.filter(u => u.groups.some(x => x.group === g.name)).length })) }
      case '/api/groups/batch': if (batch.running && (batch.done = Math.min(batch.total, batch.done + 3)) === batch.total) batch.running = false; return batch
      case '/api/users': { const hit = users.filter(u => u.name.toLowerCase().includes(q.get('q').toLowerCase()) && (!q.get('group') || (q.get('group') === 'default' ? !u.groups.length : u.groups.some(g => g.group === q.get('group'))))); return { total: hit.length, users: hit.slice(q.get('page') * q.get('size')).slice(0, q.get('size')) } }
      case '/api/users/resolve': { const names = q.get('names').split(','), hit = users.filter(u => names.some(n => n.toLowerCase() === u.name.toLowerCase())); return { users: hit, missing: names.filter(n => !hit.some(u => u.name.toLowerCase() === n.toLowerCase())) } }
      case '/api/worlds': return !S.up ? no(503, '连不上子服，它可能没有运行或正在启动') : { worlds: ['minecraft:overworld', 'minecraft:the_nether', 'minecraft:the_end'] }
      case '/api/gamerules': return S.up ? { rules: S.rules } : no(503, '连不上子服，它可能没有运行或正在启动')
      case '/api/audit': return { records: audits }
      case '/api/guard': return { installed: true, configured: true, rev: guard.rev, on: guard.on, secret: guard.secret, fields: GF.map(([key, group, label, help, type = 'text', options = []]) => ({ key, group, label, help, type, options, min: 1, max: 1440, value: guard.values[key] })), live: { enabled: guard.on, broken: false, bot: '正常', connected: true, ready: true, groups: [{ group: 'A1B2C3D4E5F6', nickname: 'Jinkra', at: now - 3 * MIN }], bound: guard.players.filter(p => p.qq).length, registered: guard.players.length, wouldVerify: 1, limits: guard.limits, blocked: guard.blocked } }
      case '/api/guard/players': return { players: guard.players.filter(p => p.name.includes(q.get('q').toLowerCase())) }
      case '/api/guard/events': return { events: guard.events }
    }
    no(404, '预览里没有这个接口')
  }
  const user = b => users.find(u => u.uuid === b.uuid), join = (u, group, seconds) => { u.groups = u.groups.filter(g => g.group !== group); u.groups.push({ group, value: true, server: 'global', world: 'global', contexts: '{}', expiry: seconds ? Math.floor(Date.now() / 1000) + seconds : 0 }) }
  const write = (path, b) => {
    const S = of(b.server), all = several(b), at = where(b)
    const sure = text => { if (!b.confirm) no(409, text, true) }
    switch (path) {
      case '/api/logout': signed = false; return {}
      case '/api/alive': return {}
      case '/api/power':
        if (step) no(409, '正在处理上一个操作：' + step)
        target = b.action === 'restart-proxy' ? 'proxy' : S.id
        if (b.action === 'start') later(['等待部署器启动' + S.name], () => { S.up = true; S.start = Date.now(); settle(S.fields) })
        else if (b.action === 'restart-proxy') { sure(`重启代理会断开所有在线玩家，大约半分钟后可以重新进服。确定重启吗？`); later(['正在重启代理', '等待代理重新启动'], () => { proxyStart = Date.now(); settle(proxyFields) }) }
        else {
          const re = b.action === 'restart', verb = re ? '重启' : '关闭', move = S !== servers[0]
          sure(`确定${verb}${S.name}吗？现在有 ${S.online.length} 人在线，会先公告倒计时 10 秒，然后${move ? `把他们送到${servers[0].name}${re ? '，重启好再送回来' : ''}` : '断开连接'}。`)
          later([S.name + verb + '倒计时 5 秒', ...(move ? ['把玩家送到' + servers[0].name] : []), '正在保存并关闭' + S.name, ...(re ? [`等待${S.name}重新启动`] : [])], () => { S.up = re; S.start = Date.now(); settle(S.fields) })
        }
        return add('开关服', { start: '启动' + S.name, stop: '关闭' + S.name, restart: '重启' + S.name, 'restart-proxy': '重启代理' }[b.action])
      case '/api/guard/power': sure(b.on === 'true' ? '打开后立即生效：新玩家要先在 QQ 群验证才能进服。确定打开吗？' : '关闭后立即生效：进服不再需要 QQ 验证。绑定和记录都会保留。确定关闭吗？'); guard.on = b.on === 'true'; return add('登录防护', guard.on ? '打开' : '关闭')
      case '/api/guard/settings': Object.assign(guard.values, b.changes); return add('修改登录防护', Object.keys(b.changes).join('、'))
      case '/api/guard/secret': guard.secret = true; return add('更换机器人密钥', '')
      case '/api/guard/act': {
        const p = guard.players.find(p => p.name === b.name.toLowerCase())
        if (/pass|unbind|exempt$|^freeze/.test(b.op) && b.op !== 'unexempt') sure(`确定要对 ${b.name} 这样做吗？`)
        if (p) Object.assign(p, { freeze: { frozen: true }, unfreeze: { frozen: false }, exempt: { exempt: true }, unexempt: { exempt: false }, unbind: { qq: null, env: null }, clear: { env: null } }[b.op])
        if (b.op === 'unlimit') guard.limits = []
        if (b.op === 'pass') guard.blocked = guard.blocked.filter(x => x.name !== b.name)
        add('登录防护', b.op + ' ' + b.name)
        return { reply: '已处理 ' + b.name }
      }
      case '/api/schedule': schedule[S.id] = { on: b.on === 'true', from: b.from, to: b.to }; return add('定时开放', `${S.name}：${b.on === 'true' ? `${b.from} 到 ${b.to}` : '不再定时'}`)
      case '/api/schedule/extend': { const p = schedule[S.id]; p.to = new Date(Date.parse(p.to.replace(' ', 'T') + 'Z') + b.minutes * MIN).toISOString().slice(0, 16).replace('T', ' '); return add('延长开放', `${S.name}：延长到 ${p.to}`) }
      case '/api/proxy/reload': settle(proxyFields); return add('重载代理配置', 'velocity reload')
      case '/api/players/kick': S.online = S.online.filter(n => n !== b.name); return add('踢出玩家', at + b.name + (b.reason && '：' + b.reason))
      case '/api/bans/add': if (all.every(s => s.bans.some(x => x.name === b.name))) no(400, b.name + ' 已经被封禁'); for (const s of all) { s.online = s.online.filter(n => n !== b.name); s.bans = [...s.bans.filter(x => x.name !== b.name), { name: b.name, reason: b.reason, created: '刚刚' }] } return add('封禁玩家', at + b.name)
      case '/api/bans/remove': for (const s of all) s.bans = s.bans.filter(x => x.name !== b.name); return add('解除封禁', at + b.name)
      case '/api/announce': return add('发公告', at + b.text)
      case '/api/ops/add': sure(`OP 拥有服务器的全部命令权限。确定给 ${b.name} OP 吗？请确认名字没有写错。`); for (const s of all) if (!s.ops.includes(b.name)) s.ops.push(b.name); return add('添加 OP', at + b.name)
      case '/api/ops/remove': sure(`确定移除 ${b.name} 的 OP 吗？`); for (const s of all) s.ops = s.ops.filter(n => n !== b.name); return add('移除 OP', at + b.name)
      case '/api/whitelist/power': sure(b.on === 'true' ? `打开后只有名单里的 ${S.white.length} 人和 OP 能进服。确定打开吗？` : '关闭后任何人都能进服。确定关闭吗？'); S.whiteOn = b.on === 'true'; return add('白名单', at + (S.whiteOn ? '打开' : '关闭'))
      case '/api/whitelist/add': S.white = [...new Set([...S.white, ...b.names])]; add('白名单', at + '添加 ' + b.names.join('、')); return { reply: `已添加 ${b.names.length} 人` }
      case '/api/whitelist/remove': S.white = S.white.filter(n => !b.names.includes(n)); add('白名单', at + '移除 ' + b.names.join('、')); return { reply: `已移除 ${b.names.length} 人` }
      case '/api/settings': rev++; add('修改配置', at + Object.entries(b.changes).map(([k, v]) => { const f = [...S.fields, ...proxyFields].find(f => f.key === k), t = `${f.label}：${f.value} → ${v}`; setField(f, v); return t }).join('；')); return {}
      case '/api/gamerules': S.rules[b.rule] = b.value; return add('修改 gamerule', at + `${b.world} ${b.rule} → ${b.value}`)
      case '/api/groups/add': if (G.find(g => g.name === b.group).admin) sure('这个组拥有管理权限，确定加入吗？'); join(user(b), b.group, b.seconds); return add('加入权限组', user(b).name + ' → ' + b.group)
      case '/api/groups/remove': user(b).groups = user(b).groups.filter(g => g.group !== b.group); return add('移出权限组', user(b).name + ' ← ' + b.group)
      case '/api/groups/primary': user(b).primary = b.group; return add('设置主组', user(b).name + ' → ' + b.group)
      case '/api/groups/batch': for (const id of b.uuids) { const u = user({ uuid: id }); b.action === 'add' ? join(u, b.group, b.seconds) : u.groups = u.groups.filter(g => g.group !== b.group) } batch = { running: true, title: b.action === 'add' ? '批量加入' : '批量移出', done: 0, total: b.uuids.length, changed: b.uuids.length, skipped: 0, failed: [] }; return add('批量修改权限组', `${b.group}，${b.uuids.length} 人`)
      case '/api/command': { const c = b.command.replace(/^\//, ''), s = b.server || 'lobby'; if (/^(stop|shutdown|reload|op |deop )/.test(c + ' ')) sure('这条命令影响较大，确定执行吗？\n' + c); add('控制台命令', (s === 'proxy' ? '代理' : S.name) + '：' + c); return { reply: s === 'proxy' ? '' : /^tps/.test(c) ? '§6TPS from last 5s, 1m, 5m, 15m: §a20.0, §a20.0, §a19.9, §a20.0' : /list$/.test(c) && !/jfw/.test(c) ? `There are ${S.online.length} of a max of ${S.max} players online: ${S.online.join(', ')}` : /jfw schedule list/.test(c) ? '#5 §bnewyear2027§r 2026-12-31 23:59:30 首爆，等待' : '§7预览模式，没有真的执行' } }
    }
    no(404, '预览里没有这个接口')
  }
  window.fetch = async (url, opt = {}) => {
    const u = new URL(url, 'https://preview.invalid')
    await new Promise(r => setTimeout(r, 60))
    try { const body = opt.method === 'POST' ? write(u.pathname, JSON.parse(opt.body)) : read(u.pathname, u.searchParams); return new Response(JSON.stringify(body || {})) } catch (e) { if (!e.status) throw e; return new Response(JSON.stringify(e), { status: e.status }) }
  }
  // 预览里任何登录都直接当作成功。网址加 ?login 看登录页，?setup 看第一次设置
  const pass = e => { if (e.target.closest?.('.login')) { e.preventDefault(); e.stopImmediatePropagation(); signed = true; app.replaceChildren(); enter() } }
  addEventListener('submit', pass, true)
  if (BRAND.site) addEventListener('click', e => { if (e.target.closest?.('.login button')) pass(e) }, true)
}
