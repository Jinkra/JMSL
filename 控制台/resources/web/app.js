'use strict'
// 所有来自服务器的文字都用 textContent 写入，页面里不使用 innerHTML。

const $ = id => document.getElementById(id)
const app = $('app')

function h(tag, props = {}, ...children) {
  const e = document.createElement(tag)
  for (const [k, v] of Object.entries(props)) {
    if (v === undefined || v === null || v === false) continue
    if (k.startsWith('on')) e.addEventListener(k.slice(2), v)
    else if (k === 'class') e.className = v
    else if (k in e && k !== 'list') e[k] = v
    else e.setAttribute(k, v)
  }
  e.append(...children.flat(Infinity).filter(c => c !== null && c !== undefined && c !== false))
  return e
}

function svg(tag, props, ...children) {
  const e = document.createElementNS('http://www.w3.org/2000/svg', tag)
  for (const [k, v] of Object.entries(props)) e.setAttribute(k, v)
  e.append(...children)
  return e
}

// ---------- 请求 ----------

let csrf = '', me = ''

class ApiError extends Error {
  constructor(status, body) {
    super(body.error || '请求失败，请重试')
    this.status = status
    this.confirm = body.confirm
  }
}

async function call(path, body) {
  let res
  try {
    res = await fetch(path, body === undefined ? {} : {
      method: 'POST', headers: { 'Content-Type': 'application/json', 'X-CSRF': csrf }, body: JSON.stringify(body)
    })
  } catch {
    throw new ApiError(0, { error: '连不上面板，请检查网络或面板是否在运行' })
  }
  const data = await res.json().catch(() => ({}))
  if (res.ok) return data
  if (res.status === 401 && csrf) signedOut(data.error)
  throw new ApiError(res.status, data)
}

/** 修改操作：服务器要求确认时弹窗，确认后带 confirm 再发一次。返回 null 表示用户取消。 */
async function change(path, body, done) {
  try {
    let result
    try {
      result = await call(path, body)
    } catch (e) {
      if (!e.confirm) throw e
      if (!await ask('请确认', e.message)) return null
      result = await call(path, { ...body, confirm: true })
    }
    if (done) toast(done)
    return result
  } catch (e) {
    toast(e.message, true)
    return null
  }
}

function toast(text, bad) {
  const t = h('div', { class: bad ? 'toast bad' : 'toast' }, text)
  $('toasts').append(t)
  setTimeout(() => t.remove(), bad ? 8000 : 3500)
}

/** 弹窗。content 可以是文字，也可以是元素；more 是额外的按钮；返回是否确认。 */
function ask(title, content, ok = '确定', check = () => true, ...more) {
  const d = $('dialog')
  return new Promise(resolve => {
    let result = false
    const single = ok === '知道了' || ok === '以后再说' // 只有一个按钮的弹窗
    const cancel = h('button', { type: 'button', onclick: () => d.close() }, '取消')
    const form = h('form', { onsubmit: e => {
      e.preventDefault()
      if (!check()) return
      result = true
      d.close()
    } }, h('h2', { id: 'dialog-title' }, title), typeof content === 'string' ? h('p', {}, content) : content,
    h('div', { class: 'actions' }, !single && cancel, h('button', { class: ok === '以后再说' ? '' : 'main' }, ok), more))
    d.replaceChildren(form)
    d.setAttribute('aria-labelledby', 'dialog-title')
    d.onclose = () => resolve(result)
    d.showModal()
    if (typeof content === 'string') (cancel.isConnected ? cancel : form.querySelector('button')).focus()
  })
}

// ---------- 格式 ----------

const gb = n => (n / 2 ** 30).toFixed(1)
const pct = n => Math.round(n * 100) + '%'
const clock = t => new Date(t).toLocaleTimeString('zh-CN', { hour12: false })
const when = t => new Date(t).toLocaleString('zh-CN', { hour12: false, month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit' })
/** 到期时间：不是今年的带上年份。 */
const due = t => (new Date(t).getFullYear() === new Date().getFullYear() ? '' : new Date(t).getFullYear() + '/') + when(t).slice(0, -3)
function span(ms) {
  const m = Math.max(0, Math.floor(ms / 60000)), d = Math.floor(m / 1440), hours = Math.floor(m / 60) % 24
  return d ? `${d} 天 ${hours} 小时` : hours ? `${hours} 小时 ${m % 60} 分` : `${m} 分钟`
}

/** 把 § 颜色码变成带样式的文字。 */
function colored(text) {
  const out = []
  let cls = ''
  for (const part of text.split(/(§.)/)) {
    if (/^§.$/.test(part)) {
      const c = part[1].toLowerCase()
      if (/[0-9a-f]/.test(c)) cls = 'c' + c
      else if (c === 'r') cls = ''
    } else if (part) out.push(cls ? h('span', { class: cls }, part) : part)
  }
  return out
}

// ---------- 图标和小部件 ----------

const ICONS = {
  home: 'M3 11.5 12 4l9 7.5M5.5 9.5V20h13V9.5M10 20v-5.5h4V20', terminal: 'M4 5h16v14H4zM7.5 9.5l3 2.5-3 2.5M12.5 15h4', people: 'M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7M2.5 20c.4-4 3-6 6.5-6s6.100 2 6.500 6M16 4.500a3.500 3.500 0 0 1 0 6.200M18 14.500c2 .8 3.200 2.700 3.500 5.500',
  list: 'M5 4h14v16H5zM8.500 9l1.300 1.300L12 8M8.500 15l1.300 1.300L12 14M14.500 9.500h2M14.500 15.500h2', shield: 'M12 3l7.500 3v5.500c0 4.500-3 8-7.500 9.500-4.500-1.500-7.500-5-7.500-9.500V6z', crown: 'M4 18h16M4.500 15 3.500 7l4.700 3.500L12 5l3.800 5.500L20.500 7l-1 8z',
  sliders: 'M4 7h9M17 7h3M4 17h3M11 17h9M15 4.500v5M9 14.500v5', gear: 'M12 15.200a3.200 3.200 0 1 0 0-6.400 3.200 3.200 0 0 0 0 6.400M12 3v2.500M12 18.500V21M3 12h2.500M18.500 12H21M5.600 5.600l1.800 1.800M16.600 16.600l1.800 1.800M18.400 5.600l-1.800 1.800M7.400 16.600l-1.800 1.800',
  puzzle: 'M4 8h4.500a2.300 2.300 0 1 1 4.500 0H17v4a2.300 2.300 0 1 1 0 4.500V20H4z', history: 'M4 12a8 8 0 1 0 2.500-5.800L4 8.500M4 4v4.500h4.500M12 8v4.500l3 2', note: 'M6 3h9l4 4v14H6zM14.500 3v4.500H19M9 12h7M9 16h7',
  search: 'M10.500 17a6.500 6.500 0 1 0 0-13 6.500 6.500 0 0 0 0 13M15.500 15.500 20.500 20.500', restart: 'M20 12a8 8 0 1 1-2.500-5.800L20 8.500M20 4v4.500h-4.500', power: 'M12 3v8M7 6.200a8 8 0 1 0 10 0', play: 'M7 4.500v15l12-7.500z', horn: 'M4 10v4h3.500L17 19V5L7.500 10zM20 9.500v5', save: 'M5 4h11l3 3v13H5zM8.500 4v5h6V4M8.500 20v-6h7v6',
  swap: 'M4 8h14M14.5 4.5 18 8l-3.500 3.500M20 16H6M9.500 12.500 6 16l3.500 3.500', menu: 'M4 7h16M4 12h16M4 17h16', exit: 'M14 4h5v16h-5M4 12h10M10.500 8.500 14 12l-3.500 3.500', check: 'M5 12.500l4.500 4.500L19 7.500', clock: 'M12 20a8 8 0 1 0 0-16 8 8 0 0 0 0 16M12 8v4.500l3 1.500'
}
const icon = name => svg('svg', { class: 'icon', viewBox: '0 0 24 24', 'aria-hidden': 'true' }, svg('path', { d: ICONS[name] }))
const seg = (label, items, value, pick) => {
  const box = h('div', { class: 'seg', role: 'group', 'aria-label': label }, items.map(([id, text]) => h('button', { type: 'button', 'aria-pressed': String(id === value), onclick: e => {
    for (const b of box.children) b.setAttribute('aria-pressed', String(b === e.currentTarget))
    pick(id)
  } }, text)))
  return box
}
const face = name => h('span', { class: 'face', 'aria-hidden': 'true' }, name.replace(/^\./, '')[0].toUpperCase())

/** 生效方式标签。now 立即生效，server 要重启子服（默认是正在管理的那个），proxy 要重载代理；pending 表示已经保存、还在等。 */
const applies = (kind, pending, name = here().name) => h('span', { class: `when ${kind.split('-')[0]}${pending ? ' pending' : ''}` }, icon(kind === 'now' ? 'check' : 'restart'),
  kind === 'now' ? '立即生效' : (pending ? '等待' : '需') + { server: '重启' + name, proxy: '重载代理', 'proxy-restart': '重启代理' }[kind])

// ---------- 页面框架 ----------

const PAGES = [
  ['status', '总览', statusPage, 'home', '概览'], ['console', '控制台', consolePage, 'terminal'],
  ['players', '玩家与封禁', playersPage, 'people', '玩家'], ['whitelist', '白名单', whitelistPage, 'list'], ['groups', '权限组', groupsPage, 'shield'], ['ops', 'OP', opsPage, 'crown'],
  ['rules', '游戏规则', rulesPage, 'sliders', '服务器'], ['settings', '服务器配置', settingsPage, 'gear'], ['plugins', '插件', pluginsPage, 'puzzle'], ['backups', '配置备份', backupsPage, 'history'],
  ['audit', '操作记录', auditPage, 'note', '记录']
]
let stop = () => {}
let dirty = () => false

function heading(title, note, ...actions) {
  return h('header', { class: 'head' }, h('div', {}, h('h1', {}, title), note && h('p', {}, note)), actions.length > 0 && h('div', { class: 'actions' }, actions))
}

async function route() {
  if (!csrf) return
  const id = location.hash.slice(1), page = PAGES.find(p => p[0] === id) || PAGES[0]
  stop()
  dirty = () => false
  let live = true
  const timers = [], leave = []
  stop = () => { live = false; timers.forEach(clearInterval); leave.forEach(f => f()) }
  const main = h('main', { class: 'page' }, h('p', { class: 'empty' }, '正在读取…'))
  document.querySelector('main').replaceWith(main)
  document.querySelector('.shell').classList.remove('open')
  for (const a of document.querySelectorAll('nav a')) a.hash === '#' + page[0] ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current')
  document.title = page[1] + ' - SLATT团队MC服务器远程控制面板'
  scrollTo(0, 0)
  try {
    await page[2](main, { every: (ms, job) => timers.push(poll(ms, job)), live: () => live, leave: f => leave.push(f) })
  } catch (e) {
    if (live && csrf) main.replaceChildren(heading(page[1]), h('div', { class: 'card empty' }, h('p', {}, e.message), h('button', { onclick: route }, '重试')))
  }
}

/** 页面不可见时不轮询，上一次没做完也不重复开始。 */
function poll(ms, job) {
  let busy = false
  return setInterval(async () => {
    if (busy || document.hidden) return
    busy = true
    try { await job() } catch { /* 下次再试；登录失效由 call 处理 */ } finally { busy = false }
  }, ms)
}

// 正在管理哪个子服。左上角切换，各个页面都跟着它；空的表示还没选过，用默认子服
let current = localStorage.getItem('server') || ''
const here = () => now?.servers.find(s => s.id === current) ?? now?.servers[0] ?? { id: '', name: '子服', players: [], up: false }
const many = () => (now?.servers.length ?? 0) > 1
const on = (path, id = here().id) => path + (path.includes('?') ? '&' : '?') + 'server=' + encodeURIComponent(id)
const everyone = () => now?.servers.flatMap(s => s.players.map(p => ({ ...p, server: s }))) ?? []
const waiting = () => now.servers.reduce((n, s) => n + now.pending.servers[s.id].length, now.pending.proxy.length)
async function manage(id) {
  if (id === here().id) return
  if (dirty() && !await ask('还有未保存的改动', '切换子服后改动会丢失。', '切换')) return drawTop()
  current = id
  localStorage.setItem('server', id)
  drawTop()
  route()
}

// 运行状态全站共用：顶栏、待生效提示和总览都从这里取
let now = null, pulse = 0
const watchers = new Set()
async function refreshStatus() {
  now = await call('/api/status')
  drawTop()
  for (const f of watchers) f(now)
}
const watch = (page, f) => { watchers.add(f); page.leave(() => watchers.delete(f)); if (now) f(now) }

function drawTop() {
  const live = $('live'), chip = $('chip')
  if (!live || !now) return
  const g = here(), n = waiting(), pick = $('pick')
  $('servers').hidden = !many()
  const shape = now.servers.map(s => s.id + s.name + s.up).join() + here().id
  if (pick.dataset.shape !== shape) {
    pick.dataset.shape = shape
    pick.replaceChildren(...now.servers.map(s => h('option', { value: s.id, selected: s.id === g.id }, s.name + (s.up ? '' : '（没有运行）'))))
  }
  pick.value = g.id
  live.replaceChildren(
    h('span', { class: 'state' + (now.step ? ' wait' : g.up ? '' : ' off') }, h('span', { class: 'word' }, now.step || g.name + (g.up ? '运行中' : '已停止'))),
    h('span', {}, h('b', { class: 'num' }, String(g.players.length)), g.maxPlayers ? ` / ${g.maxPlayers} 在线` : ' 在线', many() && `，全部 ${everyone().length}`),
    ...(g.tps === undefined ? [] : [h('span', {}, h('b', { class: 'num' }, g.tps.toFixed(1)), ' TPS')]))
  chip.hidden = !n || !!now.step
  chip.replaceChildren(icon('restart'), h('span', {}, '等待生效'), String(n))
  const mark = document.querySelector('nav a[href="#settings"]')
  mark.querySelector('b')?.remove()
  if (n) mark.append(h('b', { title: `${n} 项改动等待生效` }, String(n)))
}

const power = async (action, server = here().id) => { if (await change('/api/power', { action, server }, '已开始处理')) refreshStatus().catch(() => {}) }
const reloadProxy = async () => {
  if (!await ask('重载代理配置', '重新读取 velocity.toml，在线玩家不受影响。', '重载')) return
  if (await change('/api/proxy/reload', {}, '代理配置已重载')) { await refreshStatus().catch(() => {}); if (/settings|backups/.test(location.hash)) route() }
}

/** 列出还没生效的改动，并给出对应的重启或重载按钮。 */
async function showPending() {
  const p = now.pending, wait = now.servers.filter(s => p.servers[s.id].length), block = (list, kind, text, name) => list.length > 0 && h('div', {}, h('p', {}, applies(kind, true, name)), h('ul', { class: 'diff' }, list.map(t => h('li', {}, t))), h('p', { class: 'small soft' }, text))
  let next = null
  const go = (text, f) => h('button', { type: 'button', class: 'main', onclick: () => { next = f; $('dialog').close() } }, text)
  const body = h('div', { class: 'stack' }, wait.map(s => block(p.servers[s.id], 'server', '重启会先公告倒计时，再保存世界。', s.name)), block(p.proxy, 'proxy', '重载不影响在线玩家。'))
  await ask('这些改动还没生效', body, '以后再说', () => true, p.proxy.length > 0 && go('重载代理', reloadProxy), wait.map(s => go('重启' + s.name, () => power('restart', s.id))))
  if (next) next()
}

async function announce() {
  const text = h('textarea', { rows: 3, maxLength: 200, placeholder: '例如：跨年烟花十分钟后开始，请到广场集合' }), style = h('select', {}, h('option', { value: 'chat' }, '聊天栏'), h('option', { value: 'title' }, '屏幕中央大字'), h('option', { value: 'actionbar' }, '快捷栏上方'))
  const to = scope('发给谁')
  if (!await ask('给在线玩家发公告', h('div', { class: 'stack' }, h('label', {}, '内容', text), h('label', {}, '显示位置', style), to), '发送', () => text.value.trim() !== '')) return
  change('/api/announce', { text: text.value, style: style.value, server: to.pick() }, '公告已发出')
}
const saveWorld = () => change('/api/command', { command: 'minecraft:save-all', server: here().id }, `已让${here().name}保存世界`)

/** “全部子服还是只有当前这个”的选择框；只有一个子服时不显示。pick() 返回要发给服务器的值。 */
function scope(text, value = '*') {
  const box = h('select', {}, h('option', { value: '*' }, `全部 ${now?.servers.length ?? 1} 个子服`), h('option', { value: here().id, selected: value !== '*' }, '只有' + here().name))
  const label = h('label', { hidden: !many() }, text, box)
  label.pick = () => many() ? box.value : here().id
  return label
}
/** 全部子服一起改时，可能有的没成功。 */
const partly = r => { if (r?.reply) ask('有些子服没有处理', r.reply.replaceAll('；', '\n').replace('：', '：\n'), '知道了') }

/** 命令面板：Ctrl K 打开，跳转页面或直接操作。 */
function palette() {
  const d = $('dialog')
  if (d.open) return
  const items = [...PAGES.map(([id, name, , i]) => [name, '打开页面', i, () => { location.hash = id }]),
    ['发公告', '操作', 'horn', announce], ['保存世界', '操作', 'save', saveWorld], ...(now?.servers ?? []).map(s => s.up ? ['重启' + s.name, '操作', 'restart', () => power('restart', s.id)] : ['启动' + s.name, '操作', 'play', () => power('start', s.id)]),
    ...(many() ? now.servers.map(s => ['管理' + s.name, '切换子服', 'swap', () => manage(s.id)]) : []),
    ...(now?.proxy ? [['重启代理', '操作', 'restart', () => power('restart-proxy')], ['重载代理配置', '操作', 'restart', reloadProxy]] : [])]
  let hit = items, at = 0
  const list = h('ul', { role: 'listbox', id: 'palette-list' }), input = h('input', { type: 'text', placeholder: '跳到页面，或输入要做的事', 'aria-label': '搜索页面和操作', role: 'combobox', 'aria-expanded': 'true', 'aria-controls': 'palette-list', autocomplete: 'off', spellcheck: false })
  let picked = null
  const run = i => { picked = hit[i]?.[3]; d.close() }
  const draw = () => {
    list.replaceChildren(...hit.map(([name, kind, i], n) => h('li', { role: 'option', id: 'palette-' + n, 'aria-selected': String(n === at), onclick: () => run(n) }, icon(i), name, h('small', {}, kind))))
    if (!hit.length) list.append(h('li', {}, '没有找到'))
    input.setAttribute('aria-activedescendant', 'palette-' + at)
    list.children[at]?.scrollIntoView({ block: 'nearest' })
  }
  input.addEventListener('input', () => { const q = input.value.trim().toLowerCase(); hit = items.filter(x => x[0].toLowerCase().includes(q)); at = 0; draw() })
  input.addEventListener('keydown', e => {
    if (e.key === 'Enter' && !e.isComposing) { e.preventDefault(); run(at) }
    if (e.key !== 'ArrowDown' && e.key !== 'ArrowUp') return
    e.preventDefault()
    at = Math.max(0, Math.min(hit.length - 1, at + (e.key === 'ArrowDown' ? 1 : -1)))
    draw()
  })
  d.className = 'palette'
  d.setAttribute('aria-label', '快速跳转')
  d.removeAttribute('aria-labelledby')
  d.replaceChildren(input, list)
  // 操作可能会再开一个弹窗，要等这个真正关掉
  d.onclose = () => { d.className = ''; picked?.() }
  draw()
  d.showModal()
  input.focus()
}

function shell() {
  const nav = h('nav', { 'aria-label': '功能' }, PAGES.map(([id, name, , i, group]) => [group && h('h2', {}, group), h('a', { href: '#' + id }, icon(i), name)]))
  const box = h('div', { class: 'shell' },
    h('aside', { class: 'side' },
      h('div', { class: 'brand' }, h('img', { src: 'logo.png', alt: '' }), h('div', {}, 'SLATT团队', h('small', {}, 'MC服务器远程控制面板'))),
      h('label', { class: 'servers', id: 'servers', hidden: true }, h('span', { class: 'small soft' }, '正在管理'), h('select', { id: 'pick', onchange: e => manage(e.target.value) })),
      nav,
      h('div', { class: 'me' }, face(me), h('span', { title: me }, me), h('button', { class: 'square text', title: '退出登录', 'aria-label': '退出登录', onclick: async () => {
        await call('/api/logout', {}).catch(() => {})
        signedOut()
      } }, icon('exit')))),
    h('div', {},
      h('header', { class: 'top' },
        h('button', { class: 'square menu', 'aria-label': '打开菜单', onclick: e => { e.stopPropagation(); box.classList.toggle('open') } }, icon('menu')),
        h('div', { class: 'live', id: 'live' }),
        h('button', { class: 'chip', id: 'chip', hidden: true, title: '查看还没生效的改动', onclick: showPending }),
        h('button', { onclick: announce, 'aria-label': '发公告', class: 'find' }, icon('horn'), h('span', {}, '发公告')),
        h('button', { class: 'find', onclick: palette, 'aria-label': '快速跳转' }, icon('search'), h('span', {}, '快速跳转'), h('kbd', {}, 'Ctrl K'))),
      h('main')))
  box.addEventListener('click', e => { if (!e.target.closest('.side')) box.classList.remove('open') })
  app.replaceChildren(box)
  clearInterval(pulse)
  pulse = poll(5000, refreshStatus)
  // 页面要先知道有哪些子服
  refreshStatus().catch(() => {}).then(route)
}

const ERRORS = {
  not_staff: '只有站务可以登录。如果你是站务，请让超级管理员在网站的用户管理里确认站务标记。',
  site_down: '暂时连不上 slatt.cn，无法确认身份，请稍后再试。',
  login_failed: '登录没有完成，请重新登录。',
  busy: '登录请求太多，请一分钟后再试。'
}

/** 等距方块，三个面分别受光。登录页和总览的链路都用它。 */
const cubeFaces = (x, y, s) => {
  const w = s * .866, p = (...a) => 'M' + a.map(([dx, dy]) => `${(x + dx).toFixed(1)} ${(y + dy).toFixed(1)}`).join('L') + 'Z'
  const top = p([0, -s], [w, -s / 2], [0, 0], [-w, -s / 2]), left = p([-w, -s / 2], [0, 0], [0, s], [-w, s / 2]), right = p([w, -s / 2], [0, 0], [0, s], [w, s / 2])
  return [svg('path', { class: 't', d: top }), svg('path', { class: 'l', d: left }), svg('path', { class: 'r', d: right }), svg('path', { class: 'e', d: `M${x - w} ${y - s / 2}L${x} ${y}L${x + w} ${y - s / 2}M${x} ${y}V${y + s}` })]
}
const cube = kind => svg('svg', { class: 'cube ' + kind, viewBox: '0 0 84 88', 'aria-hidden': 'true' }, ...cubeFaces(42, 44, 40))

/** 登录页的方块地形：金色方块是正在运行的服务，其余是待机的底座。 */
function skyline() {
  const s = 46, w = s * .866, out = []
  const heights = [[0, 0, 1, 0, 0, 1], [0, 2, 1, 0, 1, 0], [1, 1, 4, 2, 0, 0], [0, 3, 1, 1, 1, 0], [0, 0, 1, 1, 2, 0], [1, 0, 0, 0, 0, 0]], lit = new Set(['2,2', '3,1', '4,4'])
  for (let a = 0; a < 6; a++) for (let b = 0; b < 6; b++) for (let z = 0; z <= heights[a][b]; z++) {
    const on = lit.has(`${a},${b}`) && z === heights[a][b]
    out.push(svg('g', { class: 'cube ' + (on ? '' : z ? 'mid' : 'base') }, ...cubeFaces(360 + (b - a) * w, 300 + (a + b) * s / 2 - z * s, s)))
  }
  return svg('svg', { viewBox: '60 40 600 640', preserveAspectRatio: 'xMidYMid slice', 'aria-hidden': 'true' }, ...out)
}

function signedOut(message) {
  csrf = ''
  now = null
  clearInterval(pulse)
  watchers.clear()
  stop()
  if ($('dialog').open) $('dialog').close()
  document.title = 'SLATT团队MC服务器远程控制面板'
  app.replaceChildren(h('main', { class: 'login' },
    h('div', { class: 'form' },
      h('img', { src: 'logo.png', alt: 'SLATT' }),
      h('h1', {}, 'SLATT团队', h('br'), 'MC服务器远程控制面板'),
      h('p', { class: 'soft' }, '仅限站务。登录在 slatt.cn 上完成，这里不会要你的密码。'),
      message && h('p', { class: 'notice bad', role: 'alert' }, message),
      h('button', { class: 'main', onclick: () => location.assign('/login') }, '使用 SLATT 账号登录')),
    h('div', { class: 'art' }, skyline())))
}

// ---------- 总览 ----------

function chart(history, key, format, max) {
  const now = history.at(-1)?.time ?? Date.now(), H = 128, left = 38, bottom = 22
  // 刚打开时数据少，时间轴先短后长，最长 15 分钟
  const minutes = Math.min(15, Math.max(2, Math.ceil((now - (history[0]?.time ?? now)) / 60000))), span = minutes * 60000
  const points = history.filter(p => p[key] !== undefined)
  const top = max || nice(Math.max(...points.map(p => p[key]), 1) * 1.1)
  const y = v => 6 + (H - bottom - 6) * (1 - Math.min(v, top) / top)
  const s = svg('svg', { role: 'img', 'aria-label': `最近 ${minutes} 分钟，当前 ${points.length ? format(points.at(-1)[key]) : '无数据'}` })
  const box = h('div', { class: 'plot' }, s), tip = h('div', { class: 'tip', hidden: true })
  box.append(tip)
  // 按实际宽度画，文字和线条不变形
  const draw = () => {
    const w = box.clientWidth, fx = t => left + (w - left - 6) * (1 - (now - t) / span)
    if (!w) return
    s.setAttribute('viewBox', `0 0 ${w} ${H}`)
    s.replaceChildren()
    for (const v of [0, top / 2, top]) {
      s.append(svg('line', { x1: left, x2: w, y1: y(v), y2: y(v), class: v ? 'grid-line' : 'base' }), svg('text', { x: left - 8, y: y(v) + 4, 'text-anchor': 'end' }, format(v, true)))
    }
    s.append(svg('text', { x: left, y: H - 3 }, minutes + ' 分钟前'), svg('text', { x: w, y: H - 3, 'text-anchor': 'end' }, '现在'))
    // 没人看的时候不采集，间隔太久就断开，不连假线
    const runs = []
    for (const p of points) (runs.at(-1) && p.time - runs.at(-1).at(-1).time < 20000 ? runs.at(-1) : (runs.push([]), runs.at(-1))).push(p)
    for (const run of runs) {
      const d = run.map((p, i) => `${i ? 'L' : 'M'}${fx(p.time).toFixed(1)} ${y(p[key]).toFixed(1)}`).join('')
      s.append(svg('path', { class: 'wash', d: `${d}L${fx(run.at(-1).time)} ${y(0)}L${fx(run[0].time)} ${y(0)}Z` }), svg('path', { class: 'series', d }))
    }
    if (points.length) s.append(svg('circle', { cx: fx(points.at(-1).time), cy: y(points.at(-1)[key]), r: 4 }))
    const cross = svg('line', { class: 'cross', y1: 6, y2: H - bottom, visibility: 'hidden' }), dot = svg('circle', { r: 4, visibility: 'hidden' })
    s.append(cross, dot)
    box.onpointermove = e => {
      if (!points.length) return
      const at = e.clientX - box.getBoundingClientRect().left
      const p = points.reduce((a, b) => Math.abs(fx(b.time) - at) < Math.abs(fx(a.time) - at) ? b : a), px = fx(p.time)
      for (const n of [cross, dot]) n.setAttribute('visibility', 'visible')
      cross.setAttribute('x1', px)
      cross.setAttribute('x2', px)
      dot.setAttribute('cx', px)
      dot.setAttribute('cy', y(p[key]))
      tip.hidden = false
      tip.textContent = `${clock(p.time)}　${format(p[key])}`
      tip.style.left = Math.min(Math.max(0, px - tip.offsetWidth / 2), w - tip.offsetWidth) + 'px'
    }
    box.onpointerleave = () => { tip.hidden = true; for (const n of [cross, dot]) n.setAttribute('visibility', 'hidden') }
  }
  requestAnimationFrame(draw)
  return box
}

function nice(v) {
  const p = 10 ** Math.floor(Math.log10(v))
  return [1, 2, 4, 6, 10].find(n => n * p >= v) * p
}

async function statusPage(main, page) {
  let hovering = false, wasOpen = false
  const title = h('h1'), note = h('p'), chain = h('ol', { class: 'chain' }), body = h('div')
  const buttons = {
    start: h('button', { class: 'main', onclick: () => power('start') }, icon('play'), '启动'), restart: h('button', { onclick: () => power('restart') }, icon('restart'), '重启'),
    save: h('button', { onclick: saveWorld }, icon('save'), '保存世界'), stop: h('button', { class: 'danger', onclick: () => power('stop') }, icon('power'), '关闭')
  }
  body.addEventListener('pointerover', e => { hovering = !!e.target.closest('.plot') })
  body.addEventListener('pointerleave', () => { hovering = false })
  const node = (name, on, facts, kind = '', cut = false) => h('li', { class: cut ? 'cut' : '' }, cube(on ? kind : 'off'), h('b', {}, name), h('dl', { class: 'num' }, facts.map(f => h('dd', {}, f))))
  const metric = (name, value, unit, plot) => h('section', { class: 'card metric' }, h('div', { class: 'row' }, h('h2', {}, name), h('b', { class: 'num' }, value, unit && h('small', {}, unit))), plot)
  const meter = (name, used, total) => {
    const bar = h('i'), at = total ? used / total : 0
    bar.style.setProperty('--at', pct(at))
    return h('div', { class: 'meter' + (at > .9 ? ' hot' : '') }, h('span', {}, name), h('span', { class: 'num soft' }, `${gb(used)} / ${gb(total)} GB`), bar)
  }

  /** 全部子服一览，点名字切换。 */
  const fleet = (s, g) => h('section', { class: 'card fleet' }, h('div', { class: 'row' }, h('h2', {}, `全部子服 ${s.servers.filter(x => x.up).length} / ${s.servers.length} 在运行`)),
    h('ul', { class: 'list' }, s.servers.map(x => h('li', { class: x.id === g.id ? 'now' : '' },
      h('div', { class: 'grow' }, h('button', { class: 'text', title: '切换到' + x.name, onclick: () => manage(x.id) }, h('span', { class: 'state' + (s.target === x.id ? ' wait' : x.up ? '' : ' off') }, h('b', {}, x.name))),
        h('div', { class: 'small ' + (x.problem ? 'managed' : 'soft') }, x.problem || `端口 ${x.port}`)),
      ...[[x.up ? `${x.players.length} 人` : '', '在线'], [x.tps === undefined ? '' : x.tps.toFixed(1), 'TPS'], [x.memory ? gb(x.memory) + ' GB' : '', '内存']].map(([v, t]) => h('div', { class: 'fact num' }, v ? [h('div', {}, v), h('div', { class: 'small soft' }, t)] : '')),
      h('div', { class: 'actions' }, x.up ? h('button', { disabled: !!s.step, onclick: () => power('restart', x.id) }, '重启') : h('button', { disabled: !!s.step, onclick: () => power('start', x.id) }, '启动'))))),
    s.missing.length > 0 && h('p', { class: 'small soft' }, `代理里还写了 ${s.missing.join('、')}，但这台机器上找不到对应的文件夹，可能在别的机器上，这里管不到。`))

  const draw = s => {
    const g = here(), busy = !!s.step, slow = g.up && (g.tps < 19 || g.mspt > 45), all = everyone()
    const history = s.history.map(p => ({ ...p, tps: undefined, mspt: undefined, ...p.servers[g.id] }))
    title.textContent = busy ? s.step : g.name + (!g.up ? '已停止' : slow ? '有点吃力' : '运行正常')
    note.textContent = busy ? '完成后这里会自动更新。' : g.problem ? g.problem + '。' : !g.up ? '玩家现在进不来。' : (g.started ? `已连续运行 ${span(s.time - g.started)}。` : '') + (slow ? 'TPS 偏低，可以在控制台用 spark 查原因。' : '')
    buttons.start.hidden = g.up || busy
    buttons.stop.hidden = buttons.restart.hidden = buttons.save.hidden = !g.up || busy
    const facts = p => p.up ? [p.memory ? gb(p.memory) + ' GB' : '内存未知', p.cpu === undefined ? 'CPU …' : 'CPU ' + pct(p.cpu)] : ['没有运行']
    const mine = busy && s.target === g.id
    chain.replaceChildren(node('玩家', all.length > 0, [`${all.length} 人在线`], 'people'), ...(s.proxy ? [node('代理', s.proxy.up, facts(s.proxy), '', !s.proxy.up)] : []),
      node(g.name, g.up || mine, facts(g), mine ? 'wait' : '', !g.up || s.proxy?.up === false), ...(s.database ? [node('数据库', s.database.up, [s.database.up ? '已连通' : '没有运行'], 'db', !s.database.up)] : []))
    if (hovering && body.childElementCount) return
    wasOpen = body.querySelector('details')?.open ?? wasOpen
    const rows = history.filter((p, i, a) => i === a.length - 1 || (a.length - 1 - i) % 12 === 0).reverse()
    body.replaceChildren(
      ...(many() || s.missing.length ? [fleet(s, g)] : []),
      h('div', { class: 'grid' },
        metric('TPS，满值 20', g.tps === undefined ? '—' : g.tps.toFixed(1), '', chart(history, 'tps', (v, tick) => tick ? String(v) : v.toFixed(1), 20)),
        metric('每刻耗时，50 以内不掉 TPS', g.mspt === undefined ? '—' : g.mspt.toFixed(1), '毫秒', chart(history, 'mspt', (v, tick) => tick ? String(+v.toFixed(1)) : v.toFixed(1) + ' 毫秒'))),
      h('div', { class: 'grid wide' },
        metric('整机 CPU', pct(s.cpu), '', chart(history, 'cpu', v => pct(v), 1)),
        h('section', { class: 'card' }, h('h2', {}, '整机资源'), h('div', { class: 'host' }, meter('内存', s.memory.used, s.memory.total), meter('磁盘', s.disk.used, s.disk.total)))),
      h('div', { class: 'grid' },
        h('section', { class: 'card' }, h('div', { class: 'row' }, h('h2', {}, (many() ? g.name : '') + `在线玩家 ${g.players.length}` + (g.maxPlayers ? ` / ${g.maxPlayers}` : '')), h('a', { href: '#players' }, '管理')),
          g.players.length ? h('div', { class: 'tags gap' }, g.players.map(p => h('span', { class: 'tag' }, p.name))) : h('p', { class: 'empty' }, g.up ? '现在没有人在线' : g.name + '没有运行')),
        recent),
      h('details', { class: 'card', open: wasOpen }, h('summary', {}, '用表格查看最近 15 分钟'),
        h('div', { class: 'table' }, h('table', {}, h('thead', {}, h('tr', {}, ['时间', 'TPS', '每刻耗时', 'CPU', '内存', '在线'].map(t => h('th', {}, t)))),
          h('tbody', {}, rows.map(p => h('tr', {}, [clock(p.time), p.tps?.toFixed(1) ?? '—', p.mspt?.toFixed(1) ?? '—', pct(p.cpu), gb(p.memory) + ' GB', p.players].map(v => h('td', {}, String(v))))))))))
  }
  const recent = h('section', { class: 'card' })
  const records = async () => {
    const list = (await call('/api/audit')).records.filter(r => r.action !== '登录' && r.action !== '退出').slice(0, 4)
    recent.replaceChildren(h('div', { class: 'row' }, h('h2', {}, '最近操作'), h('a', { href: '#audit' }, '全部')),
      list.length ? h('ul', { class: 'list' }, list.map(r => h('li', {}, h('div', { class: 'grow' }, h('div', {}, r.action, !r.ok && h('span', { class: 'soft' }, '，没有成功')), h('div', { class: 'small soft' }, r.detail.slice(0, 60))), h('div', { class: 'small soft' }, `${r.user}　${new Date(r.time).toDateString() === new Date().toDateString() ? clock(r.time).slice(0, 5) : when(r.time).slice(0, -3)}`)))) : h('p', { class: 'empty' }, '还没有操作'))
  }
  await Promise.all([refreshStatus(), records()])
  if (!page.live()) return
  main.replaceChildren(h('section', { class: 'hero' }, h('div', {}, title, note, h('div', { class: 'actions' }, Object.values(buttons))), chain), body)
  watch(page, draw)
  page.every(20000, records)
}

// ---------- 控制台 ----------

const sentCommands = []
let onProxy = false // 控制台和插件页：看当前子服还是代理
const sides = () => [['', here().name], ...(now?.proxy ? [['proxy', '代理']] : [])]
const QUICK = { proxy: [['在线列表', 'glist all'], ['插件', 'velocity plugins'], ['版本', 'velocity version']], other: [['在线列表', 'minecraft:list'], ['TPS', 'tps'], ['每刻耗时', 'mspt'], ['保存世界', 'minecraft:save-all'], ['插件', 'plugins']] }

async function consolePage(main, page) {
  const log = h('div', { class: 'log', role: 'log', tabIndex: 0, 'aria-label': '服务器日志' }), filter = h('input', { type: 'search', placeholder: '筛选日志', 'aria-label': '筛选日志' })
  const input = h('input', { type: 'text', 'aria-label': '命令', maxLength: 900, autocomplete: 'off', spellcheck: false })
  const send = h('button', { class: 'main' }, '发送'), quick = h('div', { class: 'quick' })
  let consoleTarget = onProxy && now?.proxy ? 'proxy' : here().id
  let pos = -1, id = '', at = sentCommands.length, level = '', only = ''
  const match = line => (!only || line.className === 'error' || only === 'warn' && line.className === 'warn') && (!filter.value || line.textContent.toLowerCase().includes(filter.value.toLowerCase()))
  const add = lines => {
    const bottom = log.scrollHeight - log.scrollTop - log.clientHeight < 40
    lines.forEach(l => { l.hidden = !match(l) })
    log.append(...lines)
    while (log.childElementCount > 2000) log.firstElementChild.remove()
    if (bottom) log.scrollTop = log.scrollHeight
  }
  const refresh = async () => {
    const target = consoleTarget, from = pos
    const r = await call(`/api/log?server=${encodeURIComponent(target)}&from=${pos}&id=${id}`)
    if (!page.live() || target !== consoleTarget || from !== pos) return // 等回复时切换过服务器，丢掉旧的
    if (r.reset && pos >= 0) add([h('div', { class: 'soft' }, '—— 服务器重新启动，以下是新日志 ——')])
    pos = r.pos
    id = r.id
    if (r.text) add(r.text.replace(/\r?\n$/, '').split(/\r?\n/).map(t => {
      // 报错的后续行没有时间和级别，沿用上一行的颜色
      const m = t.match(/^\[[^\]]*\](?: \[[^\]]*\/(\w+)\])?/)
      if (m) level = m[1] === 'WARN' ? 'warn' : /ERROR|FATAL/.test(m[1]) ? 'error' : ''
      return h('div', { class: level }, colored(t))
    }))
  }
  const refilter = () => { for (const l of log.children) l.hidden = !match(l); log.scrollTop = log.scrollHeight }
  filter.addEventListener('input', refilter)
  input.addEventListener('keydown', e => {
    if (e.key !== 'ArrowUp' && e.key !== 'ArrowDown') return
    e.preventDefault()
    at = Math.min(sentCommands.length, Math.max(0, at + (e.key === 'ArrowUp' ? -1 : 1)))
    input.value = sentCommands[at] || ''
  })
  const run = async command => {
    send.disabled = true
    const target = consoleTarget
    const r = await change('/api/command', { server: target, command })
    send.disabled = false
    if (!r) return false
    if (sentCommands.at(-1) !== command) sentCommands.push(command)
    at = sentCommands.length
    if (target !== consoleTarget) return true
    add([h('div', { class: 'sent' }, '> ' + command), ...(r.reply.trim() ? [h('div', { class: 'reply' }, colored(r.reply.trimEnd()))] : [])])
    log.scrollTop = log.scrollHeight
    return true
  }
  const form = h('form', { class: 'prompt', onsubmit: async e => {
    e.preventDefault()
    const command = input.value.trim()
    if (!command) return
    if (await run(command)) input.value = ''
    input.focus()
  } }, input, send)
  const label = () => {
    input.placeholder = `向${consoleTarget === 'proxy' ? '代理' : here().name}发送命令，上下键翻历史`
    quick.replaceChildren(...(QUICK[consoleTarget] || QUICK.other).map(([t, c]) => h('button', { type: 'button', title: c, onclick: () => run(c) }, t)))
  }
  const target = seg('选择服务器', sides(), consoleTarget === 'proxy' ? 'proxy' : '', async side => {
    const to = side || here().id
    if (to === consoleTarget) return
    onProxy = !!side
    consoleTarget = to
    pos = -1
    id = level = ''
    log.replaceChildren()
    label()
    try { await refresh() } catch (e) { toast(e.message, true) }
    log.scrollTop = log.scrollHeight
  })
  label()
  main.replaceChildren(heading('控制台', '命令会立即在选中的服务器上执行，并记入操作记录。', target),
    h('section', { class: 'card console' }, h('div', { class: 'tools' }, filter, seg('日志级别', [['', '全部'], ['warn', '警告和报错'], ['error', '只看报错']], '', v => { only = v; refilter() }), h('button', { class: 'text', onclick: () => log.replaceChildren() }, '清屏')), log, quick, form))
  await refresh()
  if (!page.live()) return
  log.scrollTop = log.scrollHeight
  page.every(1500, refresh)
}

// ---------- 玩家与封禁 ----------

async function playersPage(main, page) {
  let tab = 'online', bans = []
  const list = h('ul', { class: 'list' }), search = h('input', { type: 'search', placeholder: '搜索玩家名', 'aria-label': '搜索玩家名' })
  const why = (title, name, ok, hint, to) => {
    const r = h('input', { type: 'text', maxLength: 100, placeholder: '可以不填，玩家会看到' })
    return ask(title, h('div', { class: 'stack' }, h('p', { class: 'soft' }, hint), name, h('label', {}, '理由', r), to), ok, () => !name || name.firstElementChild.value.trim() !== '').then(yes => yes ? r.value : null)
  }
  const kick = async p => { const r = await why('踢出 ' + p.name, null, '踢出', '踢出后可以马上重新进服。想让他进不来，用封禁。'); if (r === null) return; const done = await change('/api/players/kick', { name: p.name, reason: r, server: p.server.id }, `已踢出 ${p.name}`); if (!done) return; if (done.reply) ask('踢出 ' + p.name, done.reply, '知道了'); refreshStatus().catch(() => {}) }
  const ban = async name => {
    const box = h('input', { type: 'text', value: name || '', maxLength: 17, placeholder: '玩家名', 'aria-label': '玩家名', autocomplete: 'off', spellcheck: false })
    const to = scope('在哪里封禁'), r = await why('封禁玩家', h('label', {}, box), '封禁', '在线的会立即断开，以后不能再进服，直到解除。', to)
    if (r === null) return
    const done = await change('/api/bans/add', { name: box.value.trim(), reason: r, server: to.pick() }, `已封禁 ${box.value.trim()}`)
    if (done) { partly(done); load() }
  }
  const draw = () => {
    const q = search.value.trim().toLowerCase(), pick = l => l.filter(p => p.name.toLowerCase().includes(q))
    const rows = tab === 'online' ? pick(everyone()).map(p => h('li', {}, face(p.name), h('div', { class: 'grow' }, h('div', {}, p.name, ' ', many() && h('span', { class: 'tag' }, p.server.name)), h('div', { class: 'soft uuid' }, p.uuid)),
      h('div', { class: 'actions' }, h('button', { onclick: () => { groupSearch = p.name; location.hash = 'groups' } }, '权限组'), h('button', { onclick: () => kick(p) }, '踢出'), h('button', { class: 'danger', onclick: () => ban(p.name) }, '封禁'))))
      : pick(bans).map(p => h('li', {}, face(p.name), h('div', { class: 'grow' }, h('div', {}, p.name), h('div', { class: 'small soft' }, [p.reason && p.reason !== 'Banned by an operator.' ? p.reason : '没有写理由', p.created?.slice(0, 16)].filter(Boolean).join('　'))),
        h('button', { onclick: async () => { const to = scope('在哪里解除'); if (!await ask('解除封禁', h('div', { class: 'stack' }, h('p', {}, `解除后 ${p.name} 可以重新进服。`), to), '解除')) return; const done = await change('/api/bans/remove', { name: p.name, server: to.pick() }, `已解除 ${p.name} 的封禁`); if (done) { partly(done); load() } } }, '解除封禁')))
    list.replaceChildren(...(rows.length ? rows : [h('li', { class: 'empty' }, q ? '没有找到这个名字。' : tab === 'online' ? '现在没有人在线。' : '没有被封禁的玩家。')]))
  }
  const tabs = h('div')
  const drawTabs = () => tabs.replaceChildren(seg('名单', [['online', `在线 ${everyone().length}`], ['bans', (many() ? here().name : '') + `封禁 ${bans.length}`]], tab, v => { tab = v; draw() }))
  const load = async () => { bans = (await call(on('/api/bans'))).bans; if (page.live()) { drawTabs(); draw() } }
  search.addEventListener('input', draw)
  await Promise.all([refreshStatus(), load()])
  if (!page.live()) return
  main.replaceChildren(heading('玩家与封禁', '踢出和封禁都会立即生效。', h('button', { class: 'danger', onclick: () => ban('') }, '封禁玩家')), h('div', { class: 'bar' }, tabs, search), h('section', { class: 'card' }, list))
  let last = ''
  watch(page, s => { const key = everyone().map(p => p.name + p.server.id).join(); if (key !== last) { last = key; drawTabs(); draw() } })
}

// ---------- 权限组 ----------

const PER_PAGE = 50
let groupSearch = '' // 从玩家页跳过来时带的名字

async function groupsPage(main, page) {
  let data = await call('/api/groups')
  if (!page.live()) return
  let labels = {}, group = '', at = 0, total = 0, shown = [], turn = 0, wait, working = false
  const label = n => n === 'default' && (labels[n]?.label ?? n) === 'default' ? '默认组' : labels[n]?.label || n
  // 圆点用称号的颜色，多种颜色时画成渐变
  const dot = n => { const c = labels[n]?.colors ?? []; return c.length ? h('span', { class: 'dot', style: `background: ${c.length > 1 ? `linear-gradient(90deg, ${c.join(', ')})` : c[0]}` }) : null }
  const chosen = new Map() // uuid -> 名字，翻页和换筛选条件后仍保留
  const search = h('input', { type: 'search', placeholder: '搜索玩家名', 'aria-label': '搜索玩家名', value: groupSearch })
  groupSearch = ''
  const filters = h('div', { class: 'tabs', role: 'group', 'aria-label': '按权限组筛选' })
  const list = h('ul', { class: 'list people' }), pager = h('div', { class: 'pager' })
  const count = h('span', { class: 'grow soft' }), every = h('input', { type: 'checkbox', 'aria-label': '选中本页全部玩家', onchange: () => {
    for (const u of shown) every.checked ? chosen.set(u.uuid, u.name) : chosen.delete(u.uuid)
    mark()
  } })
  const bar = h('div', { class: 'save', role: 'region', 'aria-label': '批量修改', hidden: true })

  const query = (n, size) => call(`/api/users?q=${encodeURIComponent(search.value.trim())}&group=${encodeURIComponent(group)}&page=${n}&size=${size}`)
  const drawFilters = () => {
    labels = Object.fromEntries(data.groups.map(g => [g.name, g]))
    const one = (id, text, n, admin) => h('button', { type: 'button', class: admin ? 'admin' : '', title: admin ? '拥有管理权限' : undefined, 'aria-pressed': String(group === id), onclick: () => { group = id; at = 0; drawFilters(); safe() } }, id && dot(id), text, h('span', { class: 'num soft' }, String(n)))
    filters.replaceChildren(one('', '全部', data.total), ...data.groups.map(g => one(g.name, label(g.name), g.members, g.admin)))
  }
  const load = async () => {
    const mine = ++turn, r = await query(at, PER_PAGE)
    if (mine !== turn || !page.live()) return
    if (!r.users.length && at > 0) { at = Math.max(0, Math.ceil(r.total / PER_PAGE) - 1); return load() }
    shown = r.users
    total = r.total
    count.textContent = `共 ${total} 位玩家`
    list.replaceChildren(...shown.map(row))
    if (!shown.length) list.append(h('li', { class: 'empty' }, '没有找到玩家。只有进过服务器的玩家才会出现在这里。'))
    const pages = Math.ceil(total / PER_PAGE), go = n => () => { at = n; load().then(() => card.scrollIntoView({ block: 'start' })).catch(e => toast(e.message, true)) }
    pager.hidden = pages < 2
    pager.replaceChildren(h('button', { disabled: at === 0, onclick: go(at - 1) }, '上一页'), h('span', { class: 'soft num' }, `第 ${at + 1} / ${pages} 页`), h('button', { disabled: at >= pages - 1, onclick: go(at + 1) }, '下一页'))
    mark()
  }
  const reload = async () => { data = await call('/api/groups'); drawFilters(); await load() }
  const safe = () => load().catch(e => toast(e.message, true)), again = () => reload().catch(e => toast(e.message, true))

  const row = u => h('li', {},
    h('label', { class: 'who' }, h('input', { type: 'checkbox', value: u.uuid, onchange: e => { e.target.checked ? chosen.set(u.uuid, u.name) : chosen.delete(u.uuid); mark() } }), h('span', {}, u.name)),
    h('div', { class: 'tags grow' }, u.groups.filter(n => n.value && n.group !== 'default').map(n => tag(u, n)), !u.groups.some(n => n.value && n.group !== 'default') && h('span', { class: 'soft small plain' }, dot('default'), label('default'))),
    h('button', { onclick: () => edit(u) }, '分配'))
  const tag = (u, n) => {
    const extra = [n.server !== 'global' && n.server, n.world !== 'global' && n.world, n.contexts !== '{}' && '有附加条件', n.expiry && '到 ' + due(n.expiry * 1000)].filter(Boolean).join('，')
    return h('span', { class: 'tag' + (labels[n.group]?.admin ? ' admin' : '') }, dot(n.group), label(n.group) + (n.group === u.primary ? ' · 主组' : '') + (extra ? `（${extra}）` : ''),
      h('button', { title: '移出', 'aria-label': `把 ${u.name} 移出 ${label(n.group)}`, onclick: async () => {
        if (!await ask('移出权限组', `把 ${u.name} 移出“${label(n.group)}”？`, '移出')) return
        if (await change('/api/groups/remove', { uuid: u.uuid, group: n.group, temporary: n.expiry > 0, server: n.server, world: n.world, contexts: n.contexts }, '已移出')) again()
      } }, '×'))
  }

  /** 让勾选框和底部操作栏跟上当前的选择。 */
  const mark = () => {
    for (const box of list.querySelectorAll('input')) box.checked = chosen.has(box.value)
    const n = shown.filter(u => chosen.has(u.uuid)).length
    every.checked = shown.length > 0 && n === shown.length
    every.indeterminate = n > 0 && n < shown.length
    every.disabled = !shown.length
    if (working) return
    bar.hidden = !chosen.size
    const whole = every.checked && total > shown.length && chosen.size < Math.min(total, 1000)
    bar.replaceChildren(h('div', { class: 'picked' }, h('b', {}, `已选 ${chosen.size} 位`), whole && h('button', { class: 'text', onclick: pickAll }, `选中全部 ${total} 位`), h('button', { class: 'text', onclick: () => { chosen.clear(); mark() } }, '清空')),
      h('div', { class: 'actions' }, h('button', { onclick: () => bulk('remove') }, '批量移出'), h('button', { class: 'main', onclick: () => bulk('add') }, '批量加入')))
  }
  const pickAll = async () => {
    try {
      const r = await query(0, 1000)
      for (const u of r.users) chosen.set(u.uuid, u.name)
      if (r.total > r.users.length) toast('一次最多处理 1000 位，先选中了前 1000 位', true)
      mark()
    } catch (e) { toast(e.message, true) }
  }

  const options = () => data.groups.filter(g => g.name !== 'default').map(g => h('option', { value: g.name, selected: g.name === group }, g.label + (g.label === g.name ? '' : `（${g.name}）`) + (g.admin ? '，管理权限' : '')))
  const terms = [['3600', '1 小时'], ['86400', '1 天'], ['604800', '7 天'], ['2592000', '30 天']]
  /** 期限选“自定义”时出现的一行：数字加单位，并写明到什么时候为止。 */
  const custom = select => {
    const amount = h('input', { type: 'number', min: 1, step: 1, value: 3, required: true, inputmode: 'numeric', 'aria-label': '时长' })
    const unit = h('select', { 'aria-label': '时间单位' }, h('option', { value: '60' }, '分钟'), h('option', { value: '3600', selected: true }, '小时'), h('option', { value: '86400' }, '天'))
    const until = h('p', { class: 'small soft', 'aria-live': 'polite' }), row = h('div', { class: 'term' }, h('div', {}, amount, unit), until)
    const seconds = () => select.value === 'custom' ? Math.round(amount.value * unit.value) : Number(select.value)
    const draw = () => {
      row.hidden = amount.disabled = select.value !== 'custom' // 藏起来时停用，免得空着的数字挡住保存
      amount.max = 3650 * 86400 / unit.value
      until.textContent = amount.validity.valid ? `到 ${due(Date.now() + seconds() * 1000)} 自动移出` : '请填整数，最长 3650 天'
    }
    select.addEventListener('change', () => { draw(); if (!row.hidden) amount.select() })
    amount.addEventListener('input', draw)
    unit.addEventListener('change', draw)
    draw()
    return { row, seconds }
  }
  const edit = async u => {
    const target = h('select', {}, options())
    const what = h('select', {}, h('option', { value: '0' }, '加入，永久'), terms.map(([v, t]) => h('option', { value: v }, '加入，限时 ' + t)), h('option', { value: 'custom' }, '加入，自定义时长…'), h('option', { value: 'primary' }, '设为主组')), term = custom(what)
    const note = h('p', { class: 'small soft' }, data.primaryStored ? '主组决定玩家默认显示的称号。' : '服务器现在按权重决定显示哪个组，“设为主组”只做记录，不改变显示。')
    if (!await ask('给 ' + u.name + ' 分配权限组', h('div', { class: 'stack' }, h('label', {}, '权限组', target), h('label', {}, '操作', what), term.row, note), '保存')) return
    const r = what.value === 'primary' ? await change('/api/groups/primary', { uuid: u.uuid, group: target.value }, '已设为主组')
      : await change('/api/groups/add', { uuid: u.uuid, group: target.value, seconds: term.seconds() }, '已加入')
    if (r) again()
  }
  const bulk = async action => {
    const adding = action === 'add', target = h('select', {}, options()), term = h('select', {}, h('option', { value: '0' }, '永久'), terms.map(([v, t]) => h('option', { value: v }, t)), h('option', { value: 'custom' }, '自定义时长…')), limit = custom(term)
    const names = [...chosen.values()], who = names.slice(0, 8).join('、') + (names.length > 8 ? ` 等 ${names.length} 位` : '')
    if (!await ask(`批量${adding ? '加入' : '移出'} ${names.length} 位玩家`, h('div', { class: 'stack' }, h('p', { class: 'soft small' }, who), h('label', {}, adding ? '加入哪个组' : '移出哪个组', target), adding && h('label', {}, '期限', term), adding && limit.row,
      h('p', { class: 'small soft' }, adding ? '已经在组里的会自动跳过，原有的其他组不受影响。' : '不在这个组里的会自动跳过，其他组不受影响。')), adding ? '加入' : '移出')) return
    if (await change('/api/groups/batch', { action, group: target.value, seconds: adding ? limit.seconds() : 0, uuids: [...chosen.keys()] })) follow()
  }
  /** 显示批量修改的进度，直到做完。 */
  const follow = async () => {
    working = true
    bar.hidden = false
    const text = h('b', {}, '正在开始…'), progress = h('progress', { max: 1, value: 0, 'aria-label': '批量修改进度' })
    bar.replaceChildren(text, progress)
    let r, misses = 0
    while (page.live()) {
      try {
        r = await call('/api/groups/batch')
        misses = 0
        text.textContent = `${r.title}　${r.done} / ${r.total}`
        progress.max = r.total
        progress.value = r.done
        if (!r.running) break
      } catch (e) {
        if (++misses > 5) { toast(e.message, true); break }
      }
      await new Promise(next => setTimeout(next, 600))
    }
    working = false
    if (!page.live()) return
    if (r && !r.running) {
      const summary = [`成功 ${r.changed} 位`, r.skipped && `无需修改 ${r.skipped} 位`, r.failed.length && `失败 ${r.failed.length} 位`].filter(Boolean).join('，')
      if (r.error || r.failed.length) await ask(r.title, [summary, r.error && `处理到 ${r.done} / ${r.total} 时中断：${r.error}`, r.failed.length && '失败的玩家：' + r.failed.join('、')].filter(Boolean).join('\n'), '知道了')
      else { toast(`${r.title}：${summary}`); chosen.clear() }
    }
    if (page.live()) { mark(); again() }
  }
  const paste = async () => {
    const box = h('textarea', { rows: 8, placeholder: '每行一个，也可以用空格或逗号隔开', 'aria-label': '玩家名单', spellcheck: false })
    if (!await ask('按名单选人', h('div', { class: 'stack' }, h('label', {}, '玩家名单', box), h('p', { class: 'small soft' }, '找到的玩家会加进已选名单，然后可以批量加入或移出。')), '选中', () => box.value.trim() !== '')) return
    try {
      const names = box.value.split(/[\s,，;；、]+/).filter(Boolean), r = await call('/api/users/resolve?names=' + encodeURIComponent(names.join(',')))
      for (const u of r.users) chosen.set(u.uuid, u.name)
      mark()
      if (r.missing.length) await ask('有些玩家没找到', `选中了 ${r.users.length} 位，没找到 ${r.missing.length} 位：\n${r.missing.join('、')}\n\n请检查名字；没进过服务器的玩家要先进一次服。`, '知道了')
      else toast(`选中了 ${r.users.length} 位`)
    } catch (e) { toast(e.message, true) }
  }

  search.addEventListener('input', () => { clearTimeout(wait); wait = setTimeout(() => { at = 0; safe() }, 300) })
  const card = h('section', { class: 'card people-card' }, h('div', { class: 'people-head' }, h('label', { class: 'who' }, every, h('span', { class: 'soft' }, '本页全选')), count), list, pager)
  drawFilters()
  await load()
  if (!page.live()) return
  main.replaceChildren(heading('权限组', '点组名筛选，勾选玩家后可以批量修改。带金色边框的组拥有管理权限。改动立即生效。', h('button', { onclick: paste }, '按名单选人')), filters, h('div', { class: 'bar' }, search), card, bar)
  if ((await call('/api/groups/batch')).running && page.live()) follow()
}

// ---------- 白名单 ----------

async function whitelistPage(main, page) {
  const chosen = new Set()
  let data, shown = []
  const toggle = h('input', { type: 'checkbox', class: 'switch', role: 'switch', id: 'whitelist-on', onchange: async () => {
    const yes = toggle.checked
    toggle.checked = data.on // 等服务端确认后再变
    if (await change('/api/whitelist/power', { on: String(yes), server: here().id }, yes ? '白名单已打开' : '白名单已关闭')) load()
  } })
  const state = h('div', { class: 'small soft' }), warn = h('p', { class: 'notice', hidden: true }, 'EasyWhitelist 插件的白名单也打开了，玩家要同时在它的名单里才能进服。这个页面管理的是原版白名单，不包含它。')
  const search = h('input', { type: 'search', placeholder: '搜索名单', 'aria-label': '搜索名单' }), list = h('ul', { class: 'list people' }), count = h('span', { class: 'grow soft' })
  const every = h('input', { type: 'checkbox', onchange: () => { for (const p of shown) every.checked ? chosen.add(p.name) : chosen.delete(p.name); mark() } })
  const bar = h('div', { class: 'save', hidden: true })
  const mark = () => {
    for (const box of list.querySelectorAll('input')) box.checked = chosen.has(box.value)
    const n = shown.filter(p => chosen.has(p.name)).length
    every.checked = shown.length > 0 && n === shown.length
    every.indeterminate = n > 0 && n < shown.length
    every.disabled = !shown.length
    bar.hidden = !chosen.size
    bar.replaceChildren(h('div', { class: 'picked' }, h('b', {}, `已选 ${chosen.size} 位`), h('button', { class: 'text', onclick: () => { chosen.clear(); mark() } }, '清空')),
      h('div', { class: 'actions' }, h('button', { class: 'danger', onclick: () => remove([...chosen]) }, '移出白名单')))
  }
  const draw = () => {
    const q = search.value.trim().toLowerCase()
    shown = data.players.filter(p => p.name.toLowerCase().includes(q))
    count.textContent = q ? `找到 ${shown.length} 位，共 ${data.players.length} 位` : `共 ${data.players.length} 位`
    list.replaceChildren(...shown.map(p => h('li', {},
      h('label', { class: 'who' }, h('input', { type: 'checkbox', value: p.name, onchange: e => { e.target.checked ? chosen.add(p.name) : chosen.delete(p.name); mark() } }), h('span', {}, p.name)),
      h('div', { class: 'grow small soft uuid' }, p.uuid), h('button', { onclick: () => remove([p.name]) }, '移除'))))
    if (!shown.length) list.append(h('li', { class: 'empty' }, q ? '名单里没有这个名字。' : '名单是空的。'))
    mark()
  }
  const load = async () => {
    const r = await call(on('/api/whitelist'))
    if (!page.live()) return
    data = r
    toggle.checked = r.on
    state.textContent = r.on ? '已打开，只有名单里的玩家和 OP 能进服' : '已关闭，任何人都能进服，名单会保留'
    warn.hidden = !r.easy
    for (const n of chosen) if (!r.players.some(p => p.name === n)) chosen.delete(n)
    draw()
  }
  const report = r => { r.reply.includes('；') ? ask('白名单', r.reply.replaceAll('；', '\n'), '知道了') : toast(r.reply.split('：')[0]) }
  const remove = async names => {
    if (!await ask('移出白名单', `把 ${names.slice(0, 8).join('、')}${names.length > 8 ? ` 等 ${names.length} 位` : ''} 移出白名单？` + (data.on && data.kick ? '在线的会立即被踢出。' : '已经在线的不会被踢出。'), '移除')) return
    const r = await change('/api/whitelist/remove', { names, server: here().id })
    if (r) { report(r); load() }
  }
  const add = async () => {
    const box = h('textarea', { rows: 8, placeholder: '每行一个，也可以用空格或逗号隔开', spellcheck: false })
    if (!await ask('添加到白名单', h('div', { class: 'stack' }, h('label', {}, '玩家名', box), h('p', { class: 'small soft' }, '可以一次粘贴很多人，最多 500 个。没进过服的玩家也能加，但名字的大小写要和他进服时完全一样。')), '添加', () => box.value.trim() !== '')) return
    const r = await change('/api/whitelist/add', { names: box.value.split(/[\s,，;；、]+/).filter(Boolean), server: here().id })
    if (r) { report(r); load() }
  }
  search.addEventListener('input', draw)
  await load()
  if (!page.live()) return
  main.replaceChildren(heading('白名单', '控制谁能进服，改动立即生效，不用重启。OP 不受白名单限制。' + (many() ? `这里是${here().name}的名单；玩家都先进${now.servers[0].name}，一般只管${now.servers[0].name}的就够了。` : ''), h('button', { class: 'main', onclick: add }, '添加玩家')), warn,
    h('section', { class: 'card' }, h('div', { class: 'row' }, h('div', {}, h('label', { htmlFor: 'whitelist-on' }, h('b', {}, (many() ? here().name : '') + '白名单 '), applies('now')), state), toggle)),
    h('div', { class: 'bar after' }, search),
    h('section', { class: 'card' }, h('div', { class: 'people-head' }, h('label', { class: 'who' }, every, h('span', { class: 'soft' }, '全选')), count), list), bar)
}

// ---------- OP ----------

async function opsPage(main, page) {
  const to = scope('添加和移除的范围', ''), list = h('ul', { class: 'list' }), name = h('input', { type: 'text', placeholder: '玩家名', 'aria-label': '玩家名', maxLength: 17, autocomplete: 'off', spellcheck: false })
  const load = async () => {
    const r = await call(on('/api/ops'))
    if (!page.live()) return
    list.replaceChildren(...r.ops.map(o => h('li', {}, face(o.name), h('div', { class: 'grow' }, h('div', {}, o.name), h('div', { class: 'small soft' }, `等级 ${o.level}　${o.uuid}`)),
      h('button', { class: 'danger', onclick: async () => { const done = await change('/api/ops/remove', { name: o.name, server: to.pick() }, `已移除 ${o.name} 的 OP`); if (done) { partly(done); load() } } }, '移除'))))
    if (!r.ops.length) list.append(h('li', { class: 'empty' }, here().name + '现在没有 OP。'))
  }
  await load()
  if (!page.live()) return
  main.replaceChildren(heading('OP', 'OP 不受权限组限制，拥有全部命令权限。日常管理建议用权限组，只给少数人 OP。改动立即生效。' + (many() ? `下面是${here().name}的 OP。` : '')),
    h('form', { class: 'bar', onsubmit: async e => {
      e.preventDefault()
      const n = name.value.trim()
      const done = n && await change('/api/ops/add', { name: n, server: to.pick() }, `已给 ${n} OP`)
      if (done) { partly(done); name.value = ''; load() }
    } }, name, to, h('button', { class: 'main' }, '添加 OP')),
    h('section', { class: 'card' }, list))
}

// ---------- 游戏规则 ----------

// 名称来自服务端，这里只补中文说明；没有说明的规则照样显示
const RULES = {
  时间与天气: { advance_time: '时间流逝', advance_weather: '天气变化', players_sleeping_percentage: '跳过夜晚需要的睡觉人数（%）', max_snow_accumulation_height: '积雪最高层数' },
  玩家: { pvp: '玩家互相伤害', keep_inventory: '死亡不掉落', immediate_respawn: '死亡后立即重生', natural_health_regeneration: '自然回血', fall_damage: '摔落伤害', fire_damage: '火焰伤害', drowning_damage: '溺水伤害', freeze_damage: '冰冻伤害',
    respawn_radius: '出生点随机范围（格）', limited_crafting: '只能合成已解锁的配方', ender_pearls_vanish_on_death: '死亡后末影珍珠消失', locator_bar: '显示玩家定位条', player_movement_check: '检查移动过快', elytra_movement_check: '检查鞘翅过快',
    allow_entering_nether_using_portals: '允许走传送门进下界', players_nether_portal_default_delay: '下界传送门等待（刻）', players_nether_portal_creative_delay: '创造模式传送门等待（刻）', spectators_generate_chunks: '旁观者可生成区块', reduced_debug_info: '隐藏 F3 里的坐标' },
  生物: { spawn_mobs: '自然生成生物', spawn_monsters: '生成怪物', spawn_phantoms: '生成幻翼', spawn_patrols: '生成掠夺者巡逻队', spawn_wandering_traders: '生成流浪商人', spawn_wardens: '生成监守者', raids: '袭击事件', spawner_blocks_work: '刷怪笼工作',
    mob_griefing: '生物破坏方块', universal_anger: '中立生物对所有人发怒', forgive_dead_players: '玩家死亡后生物息怒', max_entity_cramming: '实体挤压上限' },
  方块与掉落: { block_drops: '方块掉落物品', mob_drops: '生物掉落物品', entity_drops: '矿车等实体掉落物品', tnt_explodes: 'TNT 可以爆炸', block_explosion_drop_decay: '方块爆炸减少掉落', mob_explosion_drop_decay: '生物爆炸减少掉落', tnt_explosion_drop_decay: 'TNT 爆炸减少掉落',
    projectiles_can_break_blocks: '弹射物可破坏方块', fire_spread_radius_around_player: '火在玩家周围多远内蔓延（格）', spread_vines: '藤蔓蔓延', water_source_conversion: '水可形成新水源', lava_source_conversion: '岩浆可形成新岩浆源', random_tick_speed: '随机刻速度（作物生长等）' },
  提示与命令: { show_death_messages: '显示死亡消息', show_advancement_messages: '显示进度消息', global_sound_events: '全局音效事件', send_command_feedback: '显示命令反馈', command_block_output: '命令方块输出到聊天', log_admin_commands: '记录管理员命令', command_blocks_work: '命令方块工作',
    max_command_sequence_length: '命令链最大长度', max_command_forks: '命令分支上限', max_block_modifications: '单条命令改动方块上限' }
}
const WORLDS = { 'minecraft:overworld': '主世界', 'minecraft:the_nether': '下界', 'minecraft:the_end': '末地' }

async function rulesPage(main, page) {
  const { worlds } = await call(on('/api/worlds'))
  if (!page.live()) return
  const world = h('select', { 'aria-label': '世界' }, worlds.map(w => h('option', { value: w }, WORLDS[w] ? `${WORLDS[w]}（${w.slice(10)}）` : w)))
  const search = h('input', { type: 'search', placeholder: '搜索规则', 'aria-label': '搜索规则' }), body = h('div')

  const show = async () => {
    const at = world.value, { rules } = await call(on('/api/gamerules?world=' + encodeURIComponent(at)))
    if (!page.live() || at !== world.value) return
    const left = new Set(Object.keys(rules)), cards = []
    const groups = Object.entries(RULES).map(([g, names]) => [g, Object.keys(names).filter(n => left.delete(n)), names])
    groups.push(['其他', [...left], {}])
    for (const [g, names, text] of groups) if (names.length) cards.push(h('section', { class: 'card' }, h('h2', {}, g), names.map(n => field(at, n, text[n] || n, rules[n]))))
    body.replaceChildren(...cards)
    filter()
  }
  const field = (at, name, text, value) => {
    const id = 'rule-' + name, info = h('div', {}, h('label', { htmlFor: id }, text), h('div', {}, h('code', {}, name)))
    const save = v => change('/api/gamerules', { world: at, rule: name, value: v, server: here().id }, `${text}：${v === 'true' ? '开' : v === 'false' ? '关' : v}`)
    if (value === 'true' || value === 'false') {
      const box = h('input', { type: 'checkbox', class: 'switch', role: 'switch', id, checked: value === 'true', onchange: async () => {
        box.disabled = true
        if (!await save(String(box.checked))) box.checked = !box.checked
        box.disabled = false
        box.focus()
      } })
      return h('div', { class: 'field inline' }, info, h('div', { class: 'control' }, box))
    }
    const input = h('input', { type: 'number', id, value, step: 1 }), apply = h('button', { disabled: true }, '应用')
    input.addEventListener('input', () => { apply.disabled = input.value === value || !input.value })
    return h('form', { class: 'field', onsubmit: async e => {
      e.preventDefault()
      apply.disabled = true
      if (await save(input.value)) value = input.value
      else apply.disabled = false
    } }, info, h('div', { class: 'control' }, input, apply))
  }
  const filter = () => {
    const q = search.value.trim().toLowerCase()
    for (const c of body.children) {
      for (const f of c.querySelectorAll('.field')) f.hidden = !f.textContent.toLowerCase().includes(q)
      c.hidden = !c.querySelector('.field:not([hidden])')
    }
  }
  search.addEventListener('input', filter)
  world.addEventListener('change', () => show().catch(e => toast(e.message, true)))
  await show()
  if (!page.live()) return
  main.replaceChildren(heading('游戏规则', `只影响${many() ? here().name + '里' : ''}选中的世界。`, applies('now')), h('div', { class: 'bar' }, world, search), body)
}

// ---------- 服务器配置 ----------

async function settingsPage(main, page) {
  const data = await call(on('/api/settings'))
  if (!page.live()) return
  const edits = new Map(), cards = h('div'), count = h('span'), search = h('input', { type: 'search', placeholder: '搜索配置项', 'aria-label': '搜索配置项' })
  const saveBar = h('div', { class: 'save', hidden: true }, count, h('div', { class: 'actions' }, h('button', { onclick: route }, '放弃'), h('button', { class: 'main', onclick: save }, '保存')))
  let group = ''
  dirty = () => edits.size > 0

  async function save() {
    const changed = [...edits].map(([k, v]) => [data.fields.find(x => x.key === k), v]), kinds = new Set(changed.map(([f]) => f.applies))
    if (!await ask('保存配置', h('div', {}, h('ul', { class: 'diff' }, changed.map(([f, v]) => h('li', {}, f.label, ' ', applies(f.applies), h('br'), h('s', {}, show(f, f.value)), '　', h('b', {}, show(f, v))))), h('p', { class: 'small soft' }, '保存前会自动备份原文件。')), '保存')) return
    if (!await change('/api/settings', { rev: data.rev, changes: Object.fromEntries(edits), server: here().id }, '已保存')) return
    edits.clear()
    saveBar.hidden = true
    await refreshStatus().catch(() => {})
    if (now && waiting() > 0 && kinds.size) await showPending()
    route()
  }
  const show = (f, v) => f.type === 'toggle' ? (v === 'true' ? '开' : '关') : f.type === 'choice' ? options(f).find(o => o[0] === v)?.[1] || v : v || '（空）'
  const options = f => f.options.map(o => o.split('='))
  const groups = [...new Set(data.fields.map(f => f.group))]

  for (const name of groups) {
    const card = h('section', { class: 'card' }, h('h2', {}, name), data.fields.filter(f => f.group === name).map(f => {
      const id = 'set-' + f.key.replace(/\W/g, '-')
      const input = f.type === 'toggle' ? h('input', { type: 'checkbox', class: 'switch', role: 'switch', id, checked: f.value === 'true' })
        : f.type === 'choice' ? h('select', { id }, options(f).map(([v, t]) => h('option', { value: v, selected: v === f.value }, t)))
          : h('input', { type: f.type === 'number' ? 'number' : 'text', id, value: f.value, min: f.type === 'number' ? f.min : undefined, max: f.type === 'number' ? f.max : undefined, maxLength: f.type === 'text' ? f.max : undefined })
      const row = h('div', { class: 'field' + (f.type === 'toggle' ? ' inline' : '') },
        h('div', {}, h('label', { htmlFor: id }, f.label), !f.managed && applies(f.applies, f.pending),
          f.managed ? h('div', { class: 'managed small' }, '已由 MiniMOTD 插件接管，这里只显示它的实际内容') : f.help && h('div', { class: 'small soft' }, f.help), h('code', {}, f.key.replace('velocity:', ''))), h('div', { class: 'control' }, input))
      input.disabled = !!f.managed
      input.addEventListener('input', () => {
        const v = f.type === 'toggle' ? String(input.checked) : input.value
        if (v === f.value) edits.delete(f.key)
        else edits.set(f.key, v)
        row.classList.toggle('changed', edits.has(f.key))
        saveBar.hidden = !edits.size
        count.textContent = `${edits.size} 项未保存`
      })
      return row
    }))
    card.dataset.group = name
    cards.append(card)
  }
  const filter = () => {
    const q = search.value.trim().toLowerCase()
    for (const c of cards.children) {
      for (const f of c.querySelectorAll('.field')) f.hidden = !f.textContent.toLowerCase().includes(q)
      c.hidden = !!group && c.dataset.group !== group || !c.querySelector('.field:not([hidden])')
    }
    const first = [...cards.children].find(c => !c.hidden)
    for (const c of cards.children) c.style.marginTop = c === first ? '0' : ''
  }
  search.addEventListener('input', filter)
  main.replaceChildren(heading((many() ? here().name : '服务器') + '配置', '端口、数据库、RCON 和转发密钥由部署器管理，这里不显示也不能改。', h('a', { href: '#backups' }, '查看备份')),
    h('div', { class: 'legend' }, h('span', {}, applies('server'), many() && here().id !== now.servers[0].id && now.proxy ? `重启时玩家会先被送到${now.servers[0].name}，好了再送回来` : '重启时在线玩家会断开'), now?.proxy && h('span', {}, applies('proxy'), '保存后点一下重载，玩家不受影响')),
    h('div', { class: 'bar' }, seg('分类', [['', '全部'], ...groups.map(g => [g, g])], '', v => { group = v; filter() }), search), cards, saveBar)
  filter()
}

// ---------- 插件 ----------

async function pluginsPage(main, page) {
  let target = onProxy && now?.proxy ? 'proxy' : here().id, all = []
  const list = h('ul', { class: 'list' }), search = h('input', { type: 'search', placeholder: '搜索插件', 'aria-label': '搜索插件' }), count = h('p', { class: 'soft small' })
  const draw = () => {
    const q = search.value.trim().toLowerCase(), hit = all.filter(p => `${p.name} ${p.file} ${p.description}`.toLowerCase().includes(q)), wait = all.filter(p => p.pending).length
    count.textContent = `共 ${all.length} 个` + (wait ? `，其中 ${wait} 个是启动之后放进来的，重启后才会加载` : '')
    list.replaceChildren(...hit.map(p => h('li', {}, h('div', { class: 'grow' }, h('div', {}, h('b', {}, p.name || p.file), ' ', h('span', { class: 'soft num' }, p.version), ' ', p.pending && applies(target === 'proxy' ? 'proxy-restart' : 'server', true)),
      p.broken ? h('div', { class: 'small managed' }, '认不出这个文件，它可能不是插件，或放错了位置') : p.description && h('div', { class: 'small soft' }, p.description)), h('div', { class: 'small soft num' }, `${p.file}　${p.size < 2 ** 20 ? Math.ceil(p.size / 1024) + ' KB' : (p.size / 2 ** 20).toFixed(1) + ' MB'}`))))
    if (!hit.length) list.append(h('li', { class: 'empty' }, '没有找到插件。'))
  }
  const load = async () => { const at = target, r = await call('/api/plugins?server=' + encodeURIComponent(at)); if (page.live() && at === target) { all = r.plugins; draw() } }
  search.addEventListener('input', draw)
  await load()
  if (!page.live()) return
  main.replaceChildren(heading('插件', '这里只能查看。增删或更新插件要在服务器上换文件，然后重启。', seg('选择服务器', sides(), target === 'proxy' ? 'proxy' : '', v => { onProxy = !!v; target = v || here().id; load().catch(e => toast(e.message, true)) })),
    h('div', { class: 'bar' }, search), h('section', { class: 'card' }, count, list))
}

// ---------- 配置备份 ----------

async function backupsPage(main, page) {
  const { backups } = await call(on('/api/backups'))
  if (!page.live()) return
  let only = ''
  const list = h('ul', { class: 'list' })
  const open = async b => {
    let r
    try { r = await call('/api/backups?name=' + encodeURIComponent(b.name)) } catch (e) { return toast(e.message, true) }
    if (!r.changes.length) return ask('没有差别', '这份备份和现在的配置相同，不用还原。', '知道了')
    const kind = b.proxy ? 'proxy' : 'server'
    if (!await ask('还原到 ' + when(b.time), h('div', {}, h('p', {}, applies(kind)), h('ul', { class: 'diff' }, r.changes.map(c => h('li', {}, c.label, h('br'), h('s', {}, c.now || '（空）'), '　', h('b', {}, c.was || '（空）')))), h('p', { class: 'small soft' }, '只还原上面这些项。现在的配置会先备份一份，端口和密码不受影响。')), '还原')) return
    if (!await change('/api/settings', { rev: r.rev, changes: Object.fromEntries(r.changes.map(c => [c.key, c.was])), server: here().id }, '已还原')) return
    await refreshStatus().catch(() => {})
    if (now && waiting() > 0) await showPending()
    route()
  }
  const draw = () => {
    const hit = backups.filter(b => !only || b.proxy === (only === 'proxy'))
    list.replaceChildren(...hit.map(b => h('li', {}, h('div', { class: 'grow' }, h('div', { class: 'num' }, when(b.time)), h('div', { class: 'small soft' }, b.proxy ? '代理 velocity.toml' : here().name + ' server.properties')), applies(b.proxy ? 'proxy' : 'server'), h('button', { onclick: () => open(b) }, '对比并还原'))))
    if (!hit.length) list.append(h('li', { class: 'empty' }, '还没有备份。在“服务器配置”保存改动时会自动生成。'))
  }
  draw()
  main.replaceChildren(heading('配置备份', '每次保存配置前自动备份，每个文件保留最近 40 份。还原前会先列出差别。', seg('文件', [['', '全部'], ['server', here().name], ['proxy', '代理']], '', v => { only = v; draw() })), h('section', { class: 'card' }, list))
}

// ---------- 操作记录 ----------

async function auditPage(main, page) {
  const { records } = await call('/api/audit')
  if (!page.live()) return
  let bad = ''
  const search = h('input', { type: 'search', placeholder: '搜索人名、操作或内容', 'aria-label': '搜索操作记录' }), body = h('div')
  const day = t => new Date(t).toLocaleDateString('zh-CN', { month: 'long', day: 'numeric', weekday: 'long' })
  const draw = () => {
    const q = search.value.trim().toLowerCase(), hit = records.filter(r => (!bad || !r.ok) && `${r.user} ${r.action} ${r.detail} ${r.ip}`.toLowerCase().includes(q)), days = new Map()
    for (const r of hit) days.has(day(r.time)) ? days.get(day(r.time)).push(r) : days.set(day(r.time), [r])
    body.replaceChildren(...[...days].map(([d, list]) => h('section', { class: 'card' }, h('h2', {}, d), h('ul', { class: 'list' }, list.map(r => h('li', {},
      h('div', { class: 'small soft num' }, clock(r.time)),
      h('div', { class: 'grow' }, h('div', {}, r.action, !r.ok && h('span', { class: 'managed' }, '　没有成功')), h('div', { class: 'small soft' }, r.detail)),
      h('div', { class: 'small soft', title: '来源地址 ' + r.ip }, r.user)))))))
    if (!hit.length) body.append(h('section', { class: 'card empty' }, '没有记录。'))
  }
  search.addEventListener('input', draw)
  draw()
  main.replaceChildren(heading('操作记录', '最近 500 条，只能查看，不能删除。', h('button', { onclick: route }, icon('restart'), '刷新')), h('div', { class: 'bar' }, seg('结果', [['', '全部'], ['bad', '没有成功的']], '', v => { bad = v; draw() }), search), body)
}

// ---------- 启动 ----------

let lastAlive = Date.now()
function alive() {
  // 有真实操作才延长登录；挂着刷新状态不算
  if (!csrf || Date.now() - lastAlive < 60000) return
  lastAlive = Date.now()
  call('/api/alive', {}).catch(() => {})
}
addEventListener('pointerdown', alive)
addEventListener('keydown', alive)
addEventListener('keydown', e => {
  if (csrf && (e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); palette() }
  if (e.key === 'Escape') document.querySelector('.shell')?.classList.remove('open')
})
addEventListener('beforeunload', e => { if (csrf && dirty()) e.preventDefault() })
let skip = false
addEventListener('hashchange', async e => {
  if (skip) { skip = false; return }
  if (dirty() && !await ask('还有未保存的改动', '离开后改动会丢失。', '离开')) {
    skip = true
    location.hash = new URL(e.oldURL).hash
    return
  }
  route()
})

;(async () => {
  const error = new URLSearchParams(location.search).get('error')
  if (error) history.replaceState(null, '', '/')
  try {
    const r = await call('/api/me')
    csrf = r.csrf
    me = r.name
    shell()
  } catch (e) {
    signedOut(error ? ERRORS[error] || ERRORS.login_failed : e.status === 401 ? '' : e.message)
  }
})()
