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
    d.className = ''
    d.onclose = () => { if (!d.open) resolve(result) } // 上一个弹窗的关闭事件可能迟到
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

// ---------- 深浅模式和动画 ----------

const calm = matchMedia('(prefers-reduced-motion: reduce)')
let theme = localStorage.getItem('theme') || (matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light')
// 定制版的合作标志：BRAND.partner = { dark, light }，深浅色各一张，paint 里换
const partner = () => BRAND.partner ? h('span', { class: 'pair', 'aria-hidden': 'true' }, h('img', { src: BRAND.partner[theme], alt: '', 'data-pair': '' })) : null
/** 字标图片里的字是浅色的，浅色模式下换成深色。 */
const wordmark = () => theme === 'dark' ? BRAND.wordmark : BRAND.wordmark.replaceAll('%23F5F1E6', '%23191C1B')
function paint() {
  document.documentElement.dataset.theme = theme
  document.querySelector('meta[name=theme-color]').content = theme === 'dark' ? '#121514' : '#eceeed'
  for (const i of document.querySelectorAll('img[data-word]')) i.src = wordmark()
  for (const i of document.querySelectorAll('img[data-pair]')) i.src = BRAND.partner[theme]
  for (const b of document.querySelectorAll('.theme')) { b.replaceChildren(icon(theme === 'dark' ? 'sun' : 'moon')); b.title = theme === 'dark' ? '换成浅色' : '换成深色'; b.setAttribute('aria-label', b.title) }
}
/** 从按钮的位置把新的颜色圈出来。浏览器不支持时直接换。 */
function switchTheme(e) {
  const r = e.currentTarget.getBoundingClientRect(), x = r.left + r.width / 2, y = r.top + r.height / 2
  theme = theme === 'dark' ? 'light' : 'dark'
  localStorage.setItem('theme', theme)
  if (!document.startViewTransition || calm.matches) return paint()
  document.startViewTransition(paint).ready.then(() => document.documentElement.animate({ clipPath: [`circle(0 at ${x}px ${y}px)`, `circle(${Math.hypot(Math.max(x, innerWidth - x), Math.max(y, innerHeight - y))}px at ${x}px ${y}px)`] },
    { duration: 480, easing: 'cubic-bezier(.2, .7, .2, 1)', pseudoElement: '::view-transition-new(root)' })).catch(() => {})
}
const themeButton = () => h('button', { class: 'square theme', onclick: switchTheme })

// ---------- 图标和小部件 ----------

const ICONS = {
  sun: 'M12 16.500a4.500 4.500 0 1 0 0-9 4.500 4.500 0 0 0 0 9M12 2.500V4M12 20v1.500M2.500 12H4M20 12h1.500M5.300 5.300l1 1M17.700 17.700l1 1M5.300 18.700l1-1M17.700 6.300l1-1', moon: 'M20 14.200A8.500 8.500 0 1 1 9.800 4a6.800 6.800 0 0 0 10.200 10.200', pulse: 'M3 12h4l3-7 4 14 3-7h4',
  home: 'M3 11.5 12 4l9 7.5M5.5 9.5V20h13V9.5M10 20v-5.5h4V20', terminal: 'M4 5h16v14H4zM7.5 9.5l3 2.5-3 2.5M12.5 15h4', people: 'M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7M2.5 20c.4-4 3-6 6.5-6s6.100 2 6.500 6M16 4.500a3.500 3.500 0 0 1 0 6.200M18 14.500c2 .8 3.200 2.700 3.500 5.500',
  list: 'M5 4h14v16H5zM8.500 9l1.300 1.300L12 8M8.500 15l1.300 1.300L12 14M14.500 9.500h2M14.500 15.500h2', shield: 'M12 3l7.500 3v5.500c0 4.500-3 8-7.500 9.500-4.500-1.500-7.500-5-7.500-9.500V6z', crown: 'M4 18h16M4.500 15 3.500 7l4.700 3.500L12 5l3.800 5.500L20.500 7l-1 8z',
  sliders: 'M4 7h9M17 7h3M4 17h3M11 17h9M15 4.500v5M9 14.500v5', gear: 'M12 15.200a3.200 3.200 0 1 0 0-6.400 3.200 3.200 0 0 0 0 6.400M12 3v2.500M12 18.500V21M3 12h2.500M18.500 12H21M5.600 5.600l1.800 1.800M16.600 16.600l1.800 1.800M18.400 5.600l-1.800 1.800M7.400 16.600l-1.800 1.800',
  puzzle: 'M4 8h4.500a2.300 2.300 0 1 1 4.500 0H17v4a2.300 2.300 0 1 1 0 4.500V20H4z', history: 'M4 12a8 8 0 1 0 2.500-5.800L4 8.500M4 4v4.500h4.500M12 8v4.500l3 2', note: 'M6 3h9l4 4v14H6zM14.500 3v4.500H19M9 12h7M9 16h7',
  search: 'M10.500 17a6.500 6.500 0 1 0 0-13 6.500 6.500 0 0 0 0 13M15.500 15.500 20.500 20.500', restart: 'M20 12a8 8 0 1 1-2.500-5.800L20 8.500M20 4v4.500h-4.500', power: 'M12 3v8M7 6.200a8 8 0 1 0 10 0', play: 'M7 4.500v15l12-7.500z', horn: 'M4 10v4h3.500L17 19V5L7.500 10zM20 9.500v5', save: 'M5 4h11l3 3v13H5zM8.500 4v5h6V4M8.500 20v-6h7v6',
  swap: 'M4 8h14M14.5 4.5 18 8l-3.500 3.500M20 16H6M9.500 12.500 6 16l3.500 3.500', menu: 'M4 7h16M4 12h16M4 17h16', exit: 'M14 4h5v16h-5M4 12h10M10.500 8.500 14 12l-3.500 3.500', check: 'M5 12.500l4.500 4.500L19 7.500', key: 'M8 19a4 4 0 1 0 0-8 4 4 0 0 0 0 8M11 12.200 19 4.500M15.500 8l2.500 2.500M18 5.500l2 2', clock: 'M12 20a8 8 0 1 0 0-16 8 8 0 0 0 0 16M12 8v4.500l3 1.500'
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

/** 生效方式标签。now 立即生效，server 要重启子服（name 写明是哪个），proxy 要重载代理；pending 表示已经保存、还在等。 */
const applies = (kind, pending, name = '') => h('span', { class: `when ${kind.split('-')[0]}${pending ? ' pending' : ''}` }, icon(kind === 'now' ? 'check' : 'restart'),
  kind === 'now' ? '立即生效' : (pending ? '等待' : '需') + { server: '重启' + name, proxy: '重载代理', 'proxy-restart': '重启代理' }[kind])

// ---------- 页面框架 ----------

// 前六个是日常要用的，放在最上面；后面的给会维护服务器的人用，收在“更多”里
const DAILY = 6
const PAGES = [
  ['status', '总览', statusPage, 'home'], ['players', '玩家与封禁', playersPage, 'people', '玩家'], ['whitelist', '白名单', whitelistPage, 'list'], ['groups', '权限组', groupsPage, 'shield'], ['ops', 'OP', opsPage, 'crown'], ['schedule', '定时开放', schedulePage, 'clock', '定时'],
  ['guard', '登录防护', guardPage, 'key'], ['data', '运行数据', dataPage, 'pulse'], ['console', '控制台', consolePage, 'terminal'], ['rules', '游戏规则', rulesPage, 'sliders'], ['settings', '服务器配置', settingsPage, 'gear'], ['plugins', '插件', pluginsPage, 'puzzle'], ['backups', '配置备份', backupsPage, 'history'], ['audit', '操作记录', auditPage, 'note']
]
let pageAt = 0 // 现在是第几页，决定新的一页从左边还是右边滑进来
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
  const main = h('main', { class: 'page' }, h('p', { class: 'empty loading' }, '正在读取…')), to = PAGES.indexOf(page)
  main.style.setProperty('--dx', to < pageAt ? '-28px' : '28px')
  pageAt = to
  document.querySelector('main').replaceWith(main)
  fold()
  for (const a of document.querySelectorAll('nav a')) a.hash === '#' + page[0] ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current')
  document.title = page[1] + ' - ' + BRAND.name + BRAND.product + (BRAND.note ? `（${BRAND.note}）` : '')
  scrollTo(0, 0)
  try {
    if (!now) await refreshStatus() // 各个页面都要先知道有哪些子服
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

// 所有子服放在一起管理，只有控制台要选是哪一个
const PROXY = { id: 'proxy', name: '代理' }
const fleet = () => now?.servers ?? []
/** 大厅，玩家都先进它。 */
const hub = () => fleet()[0] ?? { id: '', name: '大厅', players: [], up: false }
const many = () => fleet().length > 1
const on = (path, id) => path + (path.includes('?') ? '&' : '?') + 'server=' + encodeURIComponent(id)
const everyone = () => fleet().flatMap(s => s.players.map(p => ({ ...p, server: s })))
const waiting = () => now.servers.reduce((n, s) => n + now.pending.servers[s.id].length, now.pending.proxy.length)

/** 向每个子服各问一次。问不到的带上 error，不影响其他子服。 */
const gather = path => Promise.all(fleet().map(async server => {
  try { return { server, ...await call(on(path, server.id)) } } catch (e) { if (!csrf) throw e; return { server, error: e.message } }
}))
const unread = list => h('p', { class: 'notice', hidden: !list.some(x => x.error) }, list.filter(x => x.error).map(x => `${x.server.name}：${x.error}`).join('；'))
/** 把各个子服的名单合成一份，servers 是哪些子服里有他。 */
function combine(list, key) {
  const m = new Map()
  for (const r of list) for (const p of r[key] ?? []) { const id = p.name.toLowerCase(); m.has(id) ? m.get(id).servers.push(r.server) : m.set(id, { ...p, servers: [r.server] }) }
  return [...m.values()]
}
/** 名单里标明在哪些子服。 */
const places = servers => !many() ? [] : servers.length === fleet().length ? [h('span', { class: 'tag' }, '全部子服')] : servers.map(s => h('span', { class: 'tag' }, s.name))

/** 在几个子服上做同一件事，只确认一次，有没成功的一起说明。body 可以是按子服算内容的函数。取消或全部失败返回 null。 */
async function across(servers, path, body, done) {
  let sure = false
  const bad = [], replies = []
  for (const s of servers) {
    const b = { ...(typeof body === 'function' ? body(s) : body), server: s.id }
    for (;;) try { replies.push([s, (await call(path, sure ? { ...b, confirm: true } : b)).reply]); break } catch (e) {
      if (!e.confirm || sure) { bad.push([s, e.message]); break }
      if (!await ask('请确认', e.message)) return null
      sure = true
    }
  }
  if (!replies.length) { toast(bad[0]?.[1] ?? '没有选服务器', true); return null }
  if (bad.length) await ask('有些子服没有处理', bad.map(([s, t]) => `${s.name}：${t}`).join('\n'), '知道了')
  else if (done) toast(done)
  return replies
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

/** 定时开放现在到哪一步：before 没到、open 开放中、after 结束了；没有定时为空。时间都是北京时间。 */
const beijing = t => new Date(t + 8 * 3600e3).toISOString().slice(0, 16).replace('T', ' ')
function phase(id) {
  const p = now?.schedule?.[id], t = beijing(now?.time ?? Date.now())
  return !p?.on ? '' : t < p.from ? 'before' : t < p.to ? 'open' : 'after'
}
function moment(text) {
  const day = beijing(now?.time ?? Date.now()).slice(0, 10), [d, t] = text.split(' '), next = beijing(Date.parse(day + 'T00:00Z') + 16 * 3600e3).slice(0, 10), [y, m, n] = d.split('-').map(Number)
  return `${d === day ? '今天' : d === next ? '明天' : `${d.slice(0, 4) === day.slice(0, 4) ? '' : y + ' 年 '}${m} 月 ${n} 日`} ${t}`
}
/** 玩家从 Java 版、基岩版能不能连上。 */
const WAITS = { BIND: '首次验证', LOGIN: '陌生环境', BOT_DOWN: '机器人断线，暂时进不来', REG_LIMIT: '这个 IP 注册太多' }
const DOORS = { up: ['', '已连接', ''], local: ['', '已连接', '没有写外网地址，只查了本机'], blocked: ['off', '未连接', '服务器在运行，但从外网进不来，请检查域名和端口映射'], down: ['off', '未连接', '代理没有运行'], checking: ['wait', '正在检查', ''] }
const doors = () => Object.entries({ java: 'Java 版', bedrock: '基岩版' }).filter(([k]) => now?.entrance?.[k]).map(([k, name]) => ({ name, ...now.entrance[k] }))
const shut = () => doors().filter(d => d.state === 'blocked' || d.state === 'down')
const resting = s => !s.up && ['before', 'after'].includes(phase(s.id))

function drawTop() {
  const live = $('live'), chip = $('chip')
  if (!live || !now) return
  const n = waiting(), down = fleet().filter(s => !s.up && !resting(s))
  live.replaceChildren(
    h('span', { class: 'state' + (now.step ? ' wait' : down.length || shut().length ? ' off' : '') }, h('span', { class: 'word' }, now.step || (down.length ? `${down.map(s => s.name).join('、')}没有运行` : shut().length ? `${shut().map(d => d.name).join('、')}连不上` : '运行正常'))),
    h('span', {}, h('b', { class: 'num' }, String(everyone().length)), ' 人在线'))
  chip.hidden = !n || !!now.step
  chip.replaceChildren(icon('restart'), h('span', {}, '等待生效'), String(n))
  const mark = document.querySelector('nav a[href="#settings"]')
  mark.querySelector('b')?.remove()
  if (n) mark.append(h('b', { title: `${n} 项改动等待生效` }, String(n)))
}

const power = async (action, server = hub().id) => { if (await change('/api/power', { action, server }, '已开始处理')) refreshStatus().catch(() => {}) }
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
  const text = h('textarea', { rows: 3, maxLength: 200, placeholder: '例如：烟花十分钟后开始，请到广场集合' }), style = h('select', {}, h('option', { value: 'chat' }, '聊天栏'), h('option', { value: 'title' }, '屏幕中央大字'), h('option', { value: 'actionbar' }, '快捷栏上方'))
  const to = checks('发送到哪些服务器')
  if (!await ask('给在线玩家发公告', h('div', { class: 'stack' }, h('label', {}, '内容', text), h('label', {}, '显示位置', style), to), '发送', () => text.value.trim() !== '' && to.valid())) return
  change('/api/announce', { text: text.value, style: style.value, servers: to.pick() }, '公告已发出')
}
const saveWorld = s => change('/api/command', { command: 'minecraft:save-all', server: s.id }, `已让${s.name}保存世界`)

/** 勾选几个子服，按现有的子服自动列出，默认全选。没有运行的选不了。只有一个子服时不显示。 */
function checks(title) {
  const boxes = fleet().map(s => h('input', { type: 'checkbox', value: s.id, checked: s.up || !many(), disabled: !s.up && many() }))
  const usable = boxes.filter(b => !b.disabled), every = h('input', { type: 'checkbox', onchange: () => { for (const b of usable) b.checked = every.checked; draw() } }), note = h('p', { class: 'small managed', role: 'alert', hidden: true }, '至少选一个服务器')
  const draw = () => { const n = usable.filter(b => b.checked).length; every.checked = n > 0 && n === usable.length; every.indeterminate = n > 0 && n < usable.length; if (n) note.hidden = true }
  for (const b of boxes) b.addEventListener('change', draw)
  const box = h('fieldset', { class: 'checks', hidden: !many() }, h('legend', {}, title), h('label', { class: 'all' }, every, '全选'),
    fleet().map((s, i) => h('label', {}, boxes[i], h('span', {}, s.name), h('span', { class: 'small soft' }, s.up ? `${s.players.length} 人在线` : '没有运行'))), note)
  draw()
  box.pick = () => boxes.filter(b => b.checked).map(b => b.value)
  box.valid = () => { note.hidden = box.pick().length > 0; return note.hidden }
  return box
}

/** 选全部还是某一个子服；可选的只有一个时不显示。pick() 返回选中的子服。 */
function scope(text, servers = fleet(), first = '') {
  const box = h('select', {}, h('option', { value: '' }, servers.length === fleet().length ? `全部 ${servers.length} 个子服` : servers.map(s => s.name).join('、')), servers.map(s => h('option', { value: s.id, selected: s.id === first }, '只有' + s.name)))
  const label = h('label', { hidden: servers.length < 2 }, text, box)
  label.pick = () => servers.length > 1 && box.value ? servers.filter(s => s.id === box.value) : servers
  return label
}

/** 命令面板：Ctrl K 打开，跳转页面或直接操作。 */
function palette() {
  const d = $('dialog')
  if (d.open) return
  const items = [...PAGES.map(([id, name, , i]) => [name, '打开页面', i, () => { location.hash = id }]),
    ['发公告', '操作', 'horn', announce], ...[...fleet(), ...(now?.proxy ? [PROXY] : [])].map(s => [s.name + '控制台', '打开页面', 'terminal', () => openConsole(s.id)]), ...fleet().filter(s => s.up).map(s => ['保存' + s.name + '的世界', '操作', 'save', () => saveWorld(s)]), ...fleet().map(s => s.up ? ['重启' + s.name, '操作', 'restart', () => power('restart', s.id)] : ['启动' + s.name, '操作', 'play', () => power('start', s.id)]),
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
  d.onclose = () => { if (d.open) return; d.className = ''; picked?.() }
  draw()
  d.showModal()
  input.focus()
}

/** 收起“更多”和账号菜单。 */
const fold = except => { for (const d of document.querySelectorAll('details.menu[open]')) if (d !== except) d.open = false }

function shell() {
  const link = ([id, name, , i, short]) => h('a', { href: '#' + id, title: short ? name : null }, icon(i), short ?? name)
  const menu = (cls, head, ...inside) => h('details', { class: 'menu ' + cls }, h('summary', {}, head), h('div', { class: 'sheet' }, inside))
  const box = h('div', { class: 'shell' },
    h('header', { class: 'top' },
      h('a', { class: 'brand' + (BRAND.wordmark ? ' word' : ''), href: '#status', 'aria-label': BRAND.name + BRAND.product }, partner(), BRAND.wordmark ? h('span', { class: 'name' }, h('img', { src: wordmark(), alt: BRAND.name, 'data-word': '' }), BRAND.note && h('small', {}, BRAND.note)) : [h('img', { src: 'logo.png', alt: '' }), BRAND.name]),
      h('nav', { 'aria-label': '功能' }, PAGES.slice(0, DAILY).map(link),
        menu('more', [icon('menu'), '更多'], h('p', { class: 'small soft' }, '维护服务器用的，平时不用管'), PAGES.slice(DAILY).map(link), h('button', { class: 'text find', onclick: () => { fold(); palette() } }, icon('search'), '快速跳转', h('kbd', {}, 'Ctrl K')))),
      h('div', { class: 'live', id: 'live' }),
      h('button', { class: 'chip', id: 'chip', hidden: true, title: '查看还没生效的改动', onclick: showPending }),
      h('button', { onclick: announce, 'aria-label': '发公告', class: 'say' }, icon('horn'), h('span', {}, '发公告')), themeButton(),
      menu('me', face(me), h('p', { class: 'small soft' }, me), !BRAND.site && h('button', { class: 'text', onclick: () => { fold(); newPassword() } }, icon('key'), '修改密码'), h('button', { class: 'text', onclick: async () => {
        await call('/api/logout', {}).catch(() => {})
        signedOut()
      } }, icon('exit'), '退出登录'))),
    h('main'))
  box.addEventListener('click', e => fold(e.target.closest('details.menu')))
  for (const a of box.querySelectorAll('.sheet a')) a.addEventListener('click', e => { e.stopPropagation(); fold() })
  app.replaceChildren(box)
  paint()
  clearInterval(pulse)
  pulse = poll(5000, refreshStatus)
  // 页面要先知道有哪些子服
  refreshStatus().catch(() => {}).then(route)
}

/** 账号密码的输入框。浏览器和密码管理器靠 autocomplete 认出它们。 */
const secret = (label, auto, note) => {
  const input = h('input', { type: 'password', autocomplete: auto, required: true, maxLength: 128, minLength: auto === 'new-password' ? 8 : undefined })
  return { input, label: h('label', {}, label, input, note && h('span', { class: 'small soft' }, note)) }
}

async function newPassword() {
  const old = secret('现在的密码', 'current-password'), fresh = secret('新密码', 'new-password', '至少 8 位'), again = secret('再输一次新密码', 'new-password')
  const bad = h('p', { class: 'small managed', role: 'alert', hidden: true }, '两次输入的新密码不一样')
  if (!await ask('修改密码', h('div', { class: 'stack' }, h('p', { class: 'soft' }, '改完后所有设备都要重新登录。'), old.label, fresh.label, again.label, bad), '修改', () => (bad.hidden = fresh.input.value === again.input.value))) return
  if (await change('/api/password', { old: old.input.value, password: fresh.input.value })) signedOut('密码已修改，请用新密码登录。', true)
}

/** 登录或第一次设置账号。设置码由部署器打开网页时带在 # 后面，这部分不会发给服务器。 */
function passwordForm(setup) {
  const code = h('input', { type: 'text', autocomplete: 'off', required: true, maxLength: 20, spellcheck: false, value: decodeURIComponent(location.hash.match(/^#setup=([\w-]+)$/)?.[1] ?? '') })
  if (location.hash.startsWith('#setup=')) history.replaceState(null, '', '/')
  const name = h('input', { type: 'text', autocomplete: 'username', required: true, maxLength: 20, autocapitalize: 'none', spellcheck: false })
  const word = secret('密码', setup ? 'new-password' : 'current-password', setup && '至少 8 位'), again = secret('再输一次密码', 'new-password')
  const bad = h('p', { class: 'notice bad', role: 'alert', hidden: true }), go = h('button', { class: 'main' }, setup ? '保存并登录' : '登录')
  const fail = text => { bad.textContent = text; bad.hidden = false }
  const form = h('form', { onsubmit: async e => {
    e.preventDefault()
    if (setup && word.input.value !== again.input.value) return fail('两次输入的密码不一样')
    go.disabled = true
    try {
      await call('/api/login/' + (setup ? 'setup' : 'password'), { name: name.value, password: word.input.value, ...(setup && { code: code.value }) })
      await enter()
    } catch (e) {
      fail(e.message)
      if (!setup) { word.input.value = ''; word.input.focus() }
    }
    go.disabled = false
  } }, setup && h('label', {}, '设置码', code, h('span', { class: 'small soft' }, '在服务器的 console\\data\\setup-code.txt 里')),
  h('label', {}, '账号', name), word.label, setup && again.label, bad, go)
  setTimeout(() => (setup && !code.value ? code : name).focus())
  return form
}

/** 等距方块，三个面分别受光。登录页用它。 */
const cubeFaces = (x, y, s) => {
  const w = s * .866, p = (...a) => 'M' + a.map(([dx, dy]) => `${(x + dx).toFixed(1)} ${(y + dy).toFixed(1)}`).join('L') + 'Z'
  const top = p([0, -s], [w, -s / 2], [0, 0], [-w, -s / 2]), left = p([-w, -s / 2], [0, 0], [0, s], [-w, s / 2]), right = p([w, -s / 2], [0, 0], [0, s], [w, s / 2])
  return [svg('path', { class: 't', d: top }), svg('path', { class: 'l', d: left }), svg('path', { class: 'r', d: right }), svg('path', { class: 'e', d: `M${x - w} ${y - s / 2}L${x} ${y}L${x + w} ${y - s / 2}M${x} ${y}V${y + s}` })]
}

/** 总览的沙盘：玩家、代理、子服、数据库摆在等距的地板上，和部署器里的是同一张。u 往右下，v 往右上。子服多于四个排两排，多于八个合成一个。 */
function sandbox(list, front, base, people) {
  const Q = (u, v, z = 0) => [(u + v) * 58, (u - v) * 33.5 - z], line = (points, close) => 'M' + points.map(p => p.map(n => n.toFixed(1)).join(' ')).join('L') + (close ? 'Z' : '')
  const block = (u, v, r, tall, z = 0, deep = r) => { const a = [u - r, v - deep], b = [u + r, v - deep], c = [u + r, v + deep], d = [u - r, v + deep], at = (p, h) => Q(...p, z + h)
    return [svg('path', { class: 'l', d: line([at(a, tall), at(a, 0), at(b, 0), at(b, tall)], true) }), svg('path', { class: 'r', d: line([at(b, tall), at(b, 0), at(c, 0), at(c, tall)], true) }), svg('path', { class: 't', d: line([at(a, tall), at(b, tall), at(c, tall), at(d, tall)], true) }), svg('path', { class: 'e', d: line([at(a, tall), at(b, tall), at(c, tall)]) + line([at(b, tall), at(b, 0)]) })] }
  // 左面上的指示灯，运行时轮流亮
  const lamps = (u, v, zs) => zs.map((z, i) => { const [x, y] = Q(u, v); return svg('path', { class: 's', style: `animation-delay:${-.45 * (zs.length - 1 - i)}s`, d: `M${(x - 17).toFixed(1)} ${(y + 2.8 - z).toFixed(1)}l7.5 4.3` }) })
  // 代理是一座传送门：两根柱子、一根横梁，中间一片光幕，里面有光点往上飘
  const gate = u => { const sheet = (v1, v2, z1, z2) => line([Q(u, v1, z1), Q(u, v2, z1), Q(u, v2, z2), Q(u, v1, z2)], true)
    return [...block(u, 0, .25, 7, 0, .57), ...block(u, .41, .125, 54, 7), svg('path', { class: 'veil', d: sheet(-.29, .29, 7, 61) }), ...[[-.2, 12], [.12, 23], [-.04, 35], [.19, 7]].map(([v, z], i) => svg('path', { class: 'spark', style: `animation-delay:${-.9 * i}s;animation-duration:${2.6 + .5 * (i % 3)}s`, d: sheet(v, v + .06, z, z + 5) })), ...block(u, -.41, .125, 54, 7), ...block(u, 0, .125, 13, 61, .535)] }
  const merged = list.length > 8, show = merged ? [{ id: '', name: list.length + ' 个子服', kind: ['bad', 'wait', 'up'].find(k => list.some(s => s.kind === k)) ?? 'off', note: list.filter(s => s.kind === 'up').length + ' 个在运行' }] : list
  const two = show.length > 4, per = two ? Math.ceil(show.length / 2) : show.length, gap = two ? 2.1 : 1.75, from = front ? 1.9 : 0, bus = from + 1.25, end = bus + 1.05 + (two ? 2.5 : 0), join = end + 1.05
  const spots = show.map((s, i) => { const row = Math.floor(i / per); return [bus + 1.05 + row * 2.5, ((per - 1) / 2 - i % per) * gap - (row ? gap / 2 : 0)] })
  const wires = [], nodes = [], wire = (points, kind, back) => wires.push(svg('path', { class: 'wire ' + kind + (back ? ' back' : ''), d: line(points.map(p => Q(...p))) }))
  const node = (u, v, kind, shape, name, note, go, tip) => {
    const [x, y] = Q(u, v), glow = kind !== 'off' && kind !== 'people', text = (dy, t, c) => svg('text', { x: x.toFixed(1), y: (y + dy).toFixed(1), class: c }, t)
    const ring = ['up', 'db', 'proxy'].includes(kind) && svg('path', { class: 'ring ' + kind, d: line([Q(u - .36, v - .36), Q(u + .36, v - .36), Q(u + .36, v + .36), Q(u - .36, v + .36)], true) })
    // 各个方块错开一点，不同时亮灭
    const g = svg('g', { class: 'node ' + kind, style: `--shift:${-(nodes.length * .7 % 2.2).toFixed(1)}s`, ...(go && { tabindex: 0, role: 'button', 'aria-label': `${name}，${note}。${tip}` }) }, ...(glow ? [svg('ellipse', { class: 'glow', cx: x, cy: y + 4, rx: 76, ry: 45, fill: `url(#glow-${kind})` })] : []), ...(ring ? [ring] : []), svg('g', { class: 'cube ' + kind }, ...shape))
    if (go) { g.append(svg('title', {}, tip)); g.addEventListener('click', go); g.addEventListener('keydown', e => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); go() } }) }
    nodes.push([u - v, g, svg('g', { class: 'name' }, text(47, name, ''), text(64, note, 'note'))])
  }
  if (front) wire([[0, 0], [from, 0]], front.kind)
  // 主干跟着代理的颜色；远的先画，近的盖在上面，每一段都是离它最近的那个的颜色
  wire([[from, 0], [bus, 0]], front ? front.kind : show.some(s => s.kind === 'up') ? 'up' : 'off')
  show.map((s, i) => [s, spots[i]]).sort((a, b) => Math.abs(b[1][1]) - Math.abs(a[1][1])).forEach(([s, [u, v]]) => { wire([[bus, 0], [bus, v], [u, v]], s.kind); if (base) wire([[join + 1.25, 0], [join, 0], [join, v], [u, v]], s.kind === 'up' ? base.kind : 'off', true) })
  node(0, 0, people ? 'people' : 'off', [[-.27, .27], [-.27, -.27], [.27, .27], [.27, -.27]].sort((a, b) => a[0] - a[1] - b[0] + b[1]).map(([u, v], i) => svg('g', { class: i < people ? 'hop' : 'cube off', style: `animation-delay:${-.35 * i}s` }, ...block(u, v, .13, 22))), '玩家', people + ' 人在线', () => { location.hash = 'players' }, '看在线玩家')
  if (front) node(from, 0, front.kind, gate(from), '代理', front.note)
  show.forEach((s, i) => node(...spots[i], s.kind, [...block(...spots[i], .36, 44), ...lamps(...spots[i], [14, 22, 30])], s.name, s.note, s.id && (() => showServer(s.id)), `看${s.name}`))
  if (base) node(join + 1.25, 0, base.kind, [0, 17, 34].flatMap(z => [...block(join + 1.25, 0, .36, 12, z), ...lamps(join + 1.25, 0, [z + 6])]), '数据库', base.note)
  const all = [[0, 0], [from, 0], ...spots, ...(base ? [[join + 1.25, 0], [join, spots[0]?.[1] ?? 0]] : [])].map(p => Q(...p)), xs = all.map(p => p[0]), ys = all.map(p => p[1]), left = Math.min(...xs) - 80, top = Math.min(...ys) - 94, floor = []
  for (let i = -24; i <= 30; i += 1.5) floor.push(line([Q(i, -26), Q(i, 26)]), line([Q(-24, i - 3), Q(30, i - 3)]))
  const glow = (id, color) => svg('radialGradient', { id: 'glow-' + id }, svg('stop', { offset: 0, 'stop-color': color, 'stop-opacity': .42 }), svg('stop', { offset: 1, 'stop-color': color, 'stop-opacity': 0 }))
  return svg('svg', { viewBox: `${left} ${top} ${Math.max(...xs) + 80 - left} ${Math.max(...ys) + 76 - top}`, role: 'group', 'aria-label': '玩家、代理、服务器和数据库的连接情况' }, svg('defs', {}, glow('up', '#35b06a'), glow('wait', '#ffc93c'), glow('bad', '#ff4b35'), glow('proxy', '#9b5cff'), glow('gate', '#9b5cff'), glow('db', '#4b8bff')), svg('path', { class: 'floor', d: floor.join('') }),
    ...wires, ...nodes.sort((a, b) => a[0] - b[0]).map(n => n[1]), ...nodes.map(n => n[2]))
}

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

async function enter() {
  const r = await call('/api/me')
  csrf = r.csrf
  me = r.name
  shell()
}

function signedOut(message, good) {
  csrf = ''
  now = null
  clearInterval(pulse)
  watchers.clear()
  stop()
  if ($('dialog').open) $('dialog').close()
  document.title = BRAND.name + BRAND.product + (BRAND.note ? `（${BRAND.note}）` : '')
  const box = h('div', { class: 'form' }, partner(),
    BRAND.wordmark ? h('img', { class: 'word', src: wordmark(), alt: BRAND.name, 'data-word': '' }) : h('img', { src: 'logo.png', alt: '' }),
    BRAND.wordmark ? h('h1', { class: 'word' }, h('span', {}, BRAND.product), BRAND.note && h('small', {}, BRAND.note)) : h('h1', {}, BRAND.name, h('br'), BRAND.product),
    BRAND.site && h('p', { class: 'soft' }, BRAND.site.note),
    message && h('p', { class: good ? 'notice' : 'notice bad', role: 'alert' }, message),
    BRAND.site && h('button', { class: 'main', onclick: () => location.assign('/login') }, BRAND.site.button))
  if (!BRAND.site) call('/api/login').then(r => {
    if (r.setup) box.append(h('p', { class: 'soft' }, '第一次使用，先设置管理员的账号和密码。'))
    box.append(passwordForm(r.setup))
  }, e => box.append(h('p', { class: 'notice bad', role: 'alert' }, e.message), h('button', { class: 'main', onclick: () => location.reload() }, '重试')))
  app.replaceChildren(h('main', { class: 'login' }, box,
    h('div', { class: 'art' }, skyline()), themeButton()))
  paint()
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

let curve = 'tps' // 总览的曲线看 TPS 还是每刻耗时

async function statusPage(main, page) {
  const title = h('h1'), note = h('p'), sand = h('section', { class: 'sand' }), todo = h('section', { class: 'card todos' }), entry = h('section', { class: 'card entry' }), homes = h('div', { class: 'homes' })
  const names = l => l.map(x => x.name).join('、')
  let drawn = '', told = '', shown = ''

  /** 需要处理的事，用平常话写：是什么、怎么办，能点一下解决的给按钮。 */
  const problems = s => {
    if (s.step) return []
    const p = s.pending, tell = (bad, name, text, button, go) => ({ bad, name, text, button, go }), ask = '请到装服务器的那台电脑上打开部署器处理'
    return [
      ...(s.database && !s.database.up ? [tell(true, '数据库没有运行', '玩家现在可能登录不了。' + ask)] : []), ...(s.proxy && !s.proxy.up && s.proxy.state !== 'starting' ? [tell(true, '代理没有运行', '玩家现在进不来。' + ask)] : []),
      ...s.servers.filter(x => x.problem).map(x => tell(true, `玩家进不了${x.name}`, '在部署器里点一次“一键部署”就能接好')), ...s.servers.filter(x => !x.up && !resting(x) && !x.problem && x.state !== 'starting').map(x => tell(true, x.name + (x.state === 'crashed' ? '意外停止了' : '没有开'), '点启动就能打开', '启动', () => power('start', x.id))),
      ...(s.proxy?.up === false ? [] : shut().map(d => d.state === 'blocked' ? tell(true, d.name + '玩家连不上', '服务器开着，是网络不通，请检查域名和端口映射') : tell(true, d.name + '玩家连不上', '重启一次代理通常就好，在线玩家会断开', '重启代理', () => power('restart-proxy')))),
      ...s.servers.filter(x => p.servers[x.id].length && x.up).map(x => tell(false, x.name + '改过设置', '重启以后才生效', '重启', () => power('restart', x.id))), ...(p.proxy.length ? [tell(false, '代理改过设置', '点一下就生效，不影响在线玩家', '生效', reloadProxy)] : []),
      ...s.servers.filter(x => x.up && (x.tps < 19 || x.mspt > 45)).map(x => tell(false, x.name + '有点卡', '人多或机器忙的时候会这样', '看数据', () => { location.hash = 'data' })),
      ...(!s.launcher && Object.values(s.schedule).some(x => x.on) ? [tell(false, '定时不会执行', '部署器没有打开，请到那台电脑上打开它')] : []), ...(s.disk.used / s.disk.total > .9 ? [tell(false, '磁盘快满了', `只剩 ${gb(s.disk.total - s.disk.used)} GB，存满后存档会丢`)] : [])]
  }

  /** 一个服务器一张卡片：开没开、谁在玩、定时，再加几个大按钮。 */
  const home = (x, s) => {
    const busy = !!s.step && s.target === x.id, opening = !x.up && x.state === 'starting', crashed = !x.up && x.state === 'crashed', lock = !!s.step || opening, p = s.schedule[x.id], at = phase(x.id)
    const word = busy ? s.step : x.up ? '开着' : opening ? '正在启动' : crashed ? '意外停止' : x.problem ? '需要处理' : at === 'before' ? '还没到时间' : at === 'after' ? '今天的已经结束' : '没有开'
    const time = { before: () => `${moment(p.from)} 自动开`, open: () => `${moment(p.to)} 自动关`, after: () => '定时已结束' }[at]?.() ?? '没有定时'
    return h('section', { class: 'card home' + (x.up ? '' : ' shut'), id: 'server-' + x.id }, h('div', { class: 'row' }, h('h2', {}, x.name), h('span', { class: 'state ' + (busy || opening ? 'wait' : x.up ? '' : crashed || x.problem ? 'off' : 'rest') }, word)),
      h('div', { class: 'count' }, h('b', { class: 'num' }, x.up ? String(x.players.length) : '–'), h('span', { class: 'soft' }, x.up && x.maxPlayers ? `/ ${x.maxPlayers} 人在玩` : '人在玩')),
      h('div', { class: 'names' }, x.players.slice(0, 6).map(m => h('span', { class: 'tag' }, m.name)), x.players.length > 6 && h('a', { href: '#players', class: 'small' }, `还有 ${x.players.length - 6} 人`), !x.players.length && h('span', { class: 'small soft' }, x.up ? '现在没有人' : '打开以后才能进')),
      x.id !== hub().id && h('div', { class: 'row small when-open' }, h('span', { class: 'soft' }, icon('clock'), time), at === 'open' && x.up ? h('button', { class: 'text', onclick: async () => { if (await change('/api/schedule/extend', { server: x.id, minutes: 30 }, x.name + '延长了 30 分钟')) refreshStatus().catch(() => {}) } }, '延长 30 分钟') : h('a', { href: '#schedule' }, '设置')),
      h('div', { class: 'actions' }, x.up ? [h('button', { disabled: lock, onclick: () => power('restart', x.id) }, icon('restart'), '重启'), h('button', { class: 'danger', disabled: lock, onclick: () => power('stop', x.id) }, icon('power'), '关闭')] : h('button', { class: 'main', disabled: lock, onclick: () => power('start', x.id) }, icon('play'), '启动')))
  }

  const draw = s => {
    const busy = !!s.step, live = s.servers.filter(x => x.up), all = everyone(), list = problems(s), bad = list.find(p => p.bad)
    title.textContent = busy ? s.step : bad ? bad.name : live.length ? '服务器都正常' : '服务器还没有开'
    note.textContent = busy ? '完成后这里会自动更新，不用刷新。' : `${all.length} 人在线，${live.length} / ${s.servers.length} 个服务器开着。`
    // 颜色和部署器的沙盘一样：运行绿，停着灰，启动和重启黄，出问题红。代理运行时是紫色
    const doing = /重启|重新/.test(s.step) ? '正在重启' : /启动/.test(s.step) ? '正在启动' : '正在关闭', kind = x => busy && s.target === x.id || !x.up && x.state === 'starting' ? 'wait' : x.problem || !x.up && x.state === 'crashed' ? 'bad' : x.up ? 'up' : 'off'
    const front = s.proxy && kind({ ...s.proxy, id: 'proxy', problem: s.proxy.up && ['blocked', 'down'].includes(s.entrance?.java?.state) })
    const things = [s.servers.map(x => ({ id: x.id, name: x.name, kind: kind(x), note: busy && s.target === x.id ? doing : !x.up && x.state === 'starting' ? '正在启动' : x.problem ? '需要处理' : !x.up && x.state === 'crashed' ? '意外停止' : x.up ? `${x.players.length} 人` : phase(x.id) === 'before' ? moment(s.schedule[x.id].from) + ' 开' : '没有开' })),
      s.proxy && { kind: { up: 'proxy', wait: 'gate' }[front] ?? front, note: front === 'wait' ? (busy && s.target === 'proxy' ? '正在重启' : '正在启动') : front === 'bad' ? (s.proxy.up ? '玩家连不上' : '意外停止') : s.proxy.up ? '运行中' : '没有运行' }, s.database && { kind: s.database.up ? 'db' : 'off', note: s.database.up ? '正常' : '没有运行' }, all.length]
    // 没有变化就不重画：连线的流动不会跳，键盘焦点也不会丢
    if (drawn !== JSON.stringify(things)) { drawn = JSON.stringify(things); sand.replaceChildren(sandbox(...things)) }
    if (told !== JSON.stringify(list)) { told = JSON.stringify(list); todo.replaceChildren(h('h2', {}, '需要处理'), ...list.map(p => h('div', { class: 'todo' + (p.bad ? ' bad' : '') }, h('div', { class: 'grow' }, h('b', {}, p.name), h('p', { class: 'small soft' }, p.text)), p.button && h('button', { onclick: p.go }, p.button)))) }
    todo.hidden = !list.length
    const key = JSON.stringify([s.step, s.target, s.schedule, s.servers.map(x => [x.id, x.up, x.state, x.problem, phase(x.id), x.players.map(p => p.name)]), doors()])
    if (shown === key) return
    shown = key
    homes.replaceChildren(...s.servers.map(x => home(x, s)))
    const ways = doors()
    entry.hidden = !ways.length
    entry.replaceChildren(h('h2', {}, '进服地址'), ...ways.map(d => { const [kind, text] = DOORS[d.state] ?? DOORS.checking; return h('div', { class: 'way' }, h('div', { class: 'row' }, h('span', { class: 'soft' }, d.name), h('span', { class: 'state small ' + kind }, text)), d.address ? h('code', {}, d.address) : h('span', { class: 'small soft' }, '还没有填地址'), d.port && h('div', { class: 'small soft' }, '端口 ', h('code', {}, String(d.port)))) }))
  }
  await refreshStatus()
  if (!page.live()) return
  main.replaceChildren(h('header', { class: 'head' }, h('div', {}, title, note)), h('div', { class: 'scene' }, sand, h('div', { class: 'beside' }, todo, entry)), homes)
  watch(page, draw)
}
/** 点沙盘里的服务器：滚到它的卡片并闪一下。 */
function showServer(id) {
  const card = $('server-' + id)
  if (!card) return
  card.scrollIntoView({ block: 'center', behavior: calm.matches ? 'auto' : 'smooth' })
  card.classList.remove('flash')
  void card.offsetWidth
  card.classList.add('flash')
  card.querySelector('button')?.focus({ preventScroll: true })
}

// ---------- 运行数据 ----------

async function dataPage(main, page) {
  let hovering = false, wasOpen = false
  const body = h('div')
  body.addEventListener('pointerover', e => { hovering = !!e.target.closest('.plot') })
  body.addEventListener('pointerleave', () => { hovering = false })
  const metric = (name, value, unit, plot) => h('section', { class: 'card metric' }, h('div', { class: 'row' }, h('h2', {}, name), h('b', { class: 'num' }, value, unit && h('small', {}, unit))), plot)
  const meter = (name, used, total) => {
    const bar = h('i'), at = total ? used / total : 0
    bar.style.setProperty('--at', pct(at))
    return h('div', { class: 'meter' + (at > .9 ? ' hot' : '') }, h('span', {}, name), h('span', { class: 'num soft' }, `${gb(used)} / ${gb(total)} GB`), bar)
  }
  const plan = x => ({ before: () => `，${moment(now.schedule[x.id].from)} 开放`, open: () => `，${moment(now.schedule[x.id].to)} 关服`, after: () => '，开放已结束' })[phase(x.id)]?.() ?? ''

  /** 所有子服和代理一行一个，直接操作。 */
  const services = s => h('section', { class: 'card fleet' }, h('ul', { class: 'list' }, s.servers.map(x => h('li', {},
    h('div', { class: 'grow' }, h('span', { class: 'state' + (s.step && s.target === x.id ? ' wait' : x.up ? '' : resting(x) ? ' rest' : ' off') }, h('b', {}, x.name)),
      h('div', { class: 'small ' + (x.problem ? 'managed' : 'soft') }, x.problem || (x.up ? (x.started ? `已运行 ${span(s.time - x.started)}` : '运行中') : '没有运行') + plan(x))),
    facts([x.up && `${x.players.length}${x.maxPlayers ? ' / ' + x.maxPlayers : ''}`, '在线'], [x.tps?.toFixed(1), 'TPS'], [x.memory && gb(x.memory) + ' GB', '内存'], [x.up && x.cpu !== undefined && pct(x.cpu), 'CPU']),
    h('div', { class: 'actions' }, h('button', { onclick: () => openConsole(x.id) }, '控制台'), x.up ? [h('button', { disabled: !!s.step, onclick: () => power('restart', x.id) }, '重启'), h('button', { class: 'danger', disabled: !!s.step, onclick: () => power('stop', x.id) }, '关闭')] : h('button', { class: 'main', disabled: !!s.step, onclick: () => power('start', x.id) }, '启动')))),
  s.proxy && h('li', {}, h('div', { class: 'grow' }, h('span', { class: 'state' + (s.step && s.target === 'proxy' ? ' wait' : s.proxy.up ? '' : ' off') }, h('b', {}, '代理')), h('div', { class: 'small soft' }, s.proxy.up ? (s.proxy.started ? `已运行 ${span(s.time - s.proxy.started)}` : '运行中') : '没有运行，请在部署器里启动')),
    facts([s.proxy.up && String(everyone().length), '在线'], ['', ''], [s.proxy.memory && gb(s.proxy.memory) + ' GB', '内存'], [s.proxy.up && s.proxy.cpu !== undefined && pct(s.proxy.cpu), 'CPU']),
    h('div', { class: 'actions' }, h('button', { onclick: () => openConsole('proxy') }, '控制台'), h('button', { disabled: !!s.step || !s.proxy.up, onclick: () => power('restart-proxy') }, '重启')))),
  s.missing.length > 0 && h('p', { class: 'small soft' }, `代理里还写了 ${s.missing.join('、')}，但这台机器上找不到对应的文件夹，可能在别的机器上，这里管不到。`))
  const facts = (...list) => list.map(([v, t]) => h('div', { class: 'fact num' }, v ? [h('div', {}, v), h('div', { class: 'small soft' }, t)] : ''))

  const draw = s => {
    const live = s.servers.filter(x => x.up), all = everyone()
    if (hovering && body.childElementCount) return
    wasOpen = body.querySelector('details')?.open ?? wasOpen
    const rows = s.history.filter((p, i, a) => i === a.length - 1 || (a.length - 1 - i) % 12 === 0).reverse()
    const lines = live.map(x => { const own = s.history.map(p => ({ time: p.time, ...p.servers[x.id] })); return curve === 'tps' ? metric(x.name + ' TPS', x.tps === undefined ? '—' : x.tps.toFixed(1), '', chart(own, 'tps', (v, tick) => tick ? String(v) : v.toFixed(1), 20))
      : metric(x.name + '每刻耗时', x.mspt === undefined ? '—' : x.mspt.toFixed(1), '毫秒', chart(own, 'mspt', (v, tick) => tick ? String(+v.toFixed(1)) : v.toFixed(1) + ' 毫秒')) })
    body.replaceChildren(services(s),
      ...(live.length ? [h('div', { class: 'row lead' }, h('p', { class: 'soft' }, curve === 'tps' ? '最近 15 分钟的 TPS，满值 20' : '最近 15 分钟的每刻耗时，50 毫秒以内不掉 TPS'), seg('曲线', [['tps', 'TPS'], ['mspt', '每刻耗时']], curve, v => { curve = v; draw(now) })), h('div', { class: 'grid' }, lines)] : []),
      h('div', { class: 'grid wide' },
        metric('整机 CPU', pct(s.cpu), '', chart(s.history, 'cpu', v => pct(v), 1)),
        h('section', { class: 'card' }, h('h2', {}, '整机资源'), h('div', { class: 'host' }, meter('内存', s.memory.used, s.memory.total), meter('磁盘', s.disk.used, s.disk.total)))),
      h('div', { class: 'grid' },
        h('section', { class: 'card' }, h('div', { class: 'row' }, h('h2', {}, `在线玩家 ${all.length}`), h('a', { href: '#players' }, '管理')),
          all.length ? h('div', { class: 'crowd' }, live.filter(x => x.players.length).map(x => h('div', {}, many() && h('div', { class: 'small soft' }, `${x.name} ${x.players.length}`), h('div', { class: 'tags' }, x.players.map(p => h('span', { class: 'tag' }, p.name)))))) : h('p', { class: 'empty' }, '现在没有人在线')),
        recent),
      h('details', { class: 'card', open: wasOpen }, h('summary', {}, '用表格查看最近 15 分钟'),
        h('div', { class: 'table' }, h('table', {}, h('thead', {}, h('tr', {}, ['时间', '整机 CPU', '整机内存', '在线', ...s.servers.map(x => x.name + ' TPS / 耗时')].map(t => h('th', {}, t)))),
          h('tbody', {}, rows.map(p => h('tr', {}, [clock(p.time), pct(p.cpu), gb(p.memory) + ' GB', p.players, ...s.servers.map(x => { const v = p.servers[x.id]; return v?.tps === undefined ? '—' : `${v.tps.toFixed(1)} / ${v.mspt?.toFixed(1) ?? '—'}` })].map(v => h('td', {}, String(v))))))))))
  }
  const recent = h('section', { class: 'card' })
  const records = async () => {
    const list = (await call('/api/audit')).records.filter(r => r.action !== '登录' && r.action !== '退出').slice(0, 4)
    recent.replaceChildren(h('div', { class: 'row' }, h('h2', {}, '最近操作'), h('a', { href: '#audit' }, '全部')),
      list.length ? h('ul', { class: 'list' }, list.map(r => h('li', {}, h('div', { class: 'grow' }, h('div', {}, r.action, !r.ok && h('span', { class: 'soft' }, '，没有成功')), h('div', { class: 'small soft' }, r.detail.slice(0, 60))), h('div', { class: 'small soft' }, `${r.user}　${new Date(r.time).toDateString() === new Date().toDateString() ? clock(r.time).slice(0, 5) : when(r.time).slice(0, -3)}`)))) : h('p', { class: 'empty' }, '还没有操作'))
  }
  await Promise.all([refreshStatus(), records()])
  if (!page.live()) return
  main.replaceChildren(heading('运行数据', '占用了多少机器、卡不卡。TPS 满值 20，低于 19 玩家会感觉到卡，可以在控制台用 spark 查原因。'), body)
  watch(page, draw)
  page.every(20000, records)
}

// ---------- 定时开放 ----------

async function schedulePage(main, page) {
  await refreshStatus()
  if (!page.live()) return
  const warn = h('p', { class: 'notice' }, '部署器窗口没有打开，到点不会自动启动和关闭。请在服务器上打开部署器，停在状态画面。'), games = fleet().slice(1), rows = []
  const text = v => v.replace('T', ' ').slice(0, 16)
  for (const s of games) {
    const key = p => p ? `${p.on}|${p.from}|${p.to}` : '', day = beijing(now.time).slice(0, 10)
    const sw = h('input', { type: 'checkbox', class: 'switch', role: 'switch', id: 'plan-' + s.id }), from = h('input', { type: 'datetime-local', max: '2099-12-31T23:59', 'aria-label': s.name + '开始时间' }), to = h('input', { type: 'datetime-local', max: '2099-12-31T23:59', 'aria-label': s.name + '结束时间' })
    const state = h('span', { class: 'small soft' }), hint = h('p', { class: 'small', 'aria-live': 'polite' }), save = h('button', { class: 'main' }, '保存'), more = h('button', { type: 'button', onclick: async () => { if (await change('/api/schedule/extend', { server: s.id, minutes: 30 }, s.name + '延长了 30 分钟')) refreshStatus().catch(() => {}) } }, '延长 30 分钟')
    let seen = null
    const value = () => ({ on: sw.checked, from: text(from.value), to: text(to.value) })
    const changed = () => { const p = now.schedule[s.id]; return p ? key(value()) !== key(p) : sw.checked }
    const fill = p => { sw.checked = !!p?.on; from.value = (p?.from ?? day + ' 19:00').replace(' ', 'T'); to.value = (p?.to ?? day + ' 23:00').replace(' ', 'T') }
    const draw = () => {
      const live = fleet().find(x => x.id === s.id) ?? s, p = now.schedule[s.id], v = value(), t = beijing(now.time)
      if (seen !== key(p)) { seen = key(p); fill(p); return draw() } // 保存、延长或别人改过，跟着变
      state.textContent = { before: () => `${live.up ? '手动开着，' : ''}${moment(p.from)} 开放`, open: () => `${live.up ? '开放中' : '在开放时间里，但没有运行'}，${moment(p.to)} 关服`, after: () => `${live.up ? '手动开着，' : ''}开放已结束` }[phase(s.id)]?.() ?? `没有定时，${live.up ? '一直开着' : '没有运行'}`
      const wrong = !v.from || !v.to ? '日期或时间没有填完整' : v.to <= v.from ? '结束时间要晚于开始时间' : v.on && v.to <= t ? '结束时间已经过了' : '', diff = changed()
      hint.className = 'small ' + (wrong ? 'managed' : 'soft')
      hint.textContent = wrong || (!diff ? '' : !v.on ? '保存后不再自动开关，现在的状态不变，谁都能进。' : v.from <= t ? (live.up ? '' : '保存后会马上启动，') + `${moment(v.to)} 自动关服。` : `${moment(v.from)} 自动启动，到时关服。` + (live.up ? '现在开着的不会被关，但普通玩家要等到开放时间才能进。' : ''))
      save.disabled = !diff || !!wrong
      more.hidden = phase(s.id) !== 'open' || diff
    }
    for (const e of [sw, from, to]) e.addEventListener('input', draw)
    rows.push({ draw, changed, box: h('form', { class: 'card plan', onsubmit: async e => {
      e.preventDefault()
      const v = value()
      if (await change('/api/schedule', { server: s.id, on: String(v.on), from: v.from, to: v.to }, s.name + '的定时已保存')) refreshStatus().catch(() => {})
    } }, h('div', { class: 'row' }, h('div', {}, h('label', { htmlFor: sw.id }, h('b', {}, s.name)), ' ', state), sw),
    h('div', { class: 'times' }, h('label', {}, '开始', from), h('label', {}, '结束', to), h('div', { class: 'actions' }, more, save)), hint) })
  }
  dirty = () => rows.some(r => r.changed())
  main.replaceChildren(heading('定时开放', `按北京时间。到点自动启动，并在${hub().name}公告；关服前 10、5、1 分钟提醒，到点把人送回${hub().name}再关。没到时间时只有管理员能进。`), warn,
    ...(games.length ? rows.map(r => r.box) : [h('section', { class: 'card empty' }, `除了${hub().name}还没有别的子服。${hub().name}不能定时关，玩家要先进它。`)]))
  watch(page, s => { warn.hidden = s.launcher; for (const r of rows) r.draw() })
}

// ---------- 控制台 ----------

const sentCommands = []
let consoleAt = localStorage.getItem('console') || '' // 控制台看的是哪个服务器
const sides = () => [...fleet(), ...(now?.proxy ? [PROXY] : [])].map(s => [s.id, s.name])
const openConsole = id => { consoleAt = id; localStorage.setItem('console', id); location.hash === '#console' ? route() : location.hash = 'console' }
const QUICK = { proxy: [['在线列表', 'glist all'], ['插件', 'velocity plugins'], ['版本', 'velocity version']], other: [['在线列表', 'minecraft:list'], ['TPS', 'tps'], ['每刻耗时', 'mspt'], ['保存世界', 'minecraft:save-all'], ['插件', 'plugins']] }

async function consolePage(main, page) {
  const log = h('div', { class: 'log', role: 'log', tabIndex: 0, 'aria-label': '服务器日志' }), filter = h('input', { type: 'search', placeholder: '筛选日志', 'aria-label': '筛选日志' })
  const input = h('input', { type: 'text', 'aria-label': '命令', maxLength: 900, autocomplete: 'off', spellcheck: false })
  const send = h('button', { class: 'main' }, '发送'), quick = h('div', { class: 'quick' })
  let consoleTarget = sides().some(([id]) => id === consoleAt) ? consoleAt : hub().id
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
    input.placeholder = `向${sides().find(([id]) => id === consoleTarget)?.[1]}发送命令，上下键翻历史`
    quick.replaceChildren(...(QUICK[consoleTarget] || QUICK.other).map(([t, c]) => h('button', { type: 'button', title: c, onclick: () => run(c) }, t)))
  }
  const target = seg('选择服务器', sides(), consoleTarget, async to => {
    if (to === consoleTarget) return
    consoleAt = consoleTarget = to
    localStorage.setItem('console', to)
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
    if (await across(to.pick(), '/api/bans/add', { name: box.value.trim(), reason: r }, `已封禁 ${box.value.trim()}`)) load()
  }
  const draw = () => {
    const q = search.value.trim().toLowerCase(), pick = l => l.filter(p => p.name.toLowerCase().includes(q))
    const rows = tab === 'online' ? pick(everyone()).map(p => h('li', {}, face(p.name), h('div', { class: 'grow', title: p.uuid }, p.name, ' ', many() && h('span', { class: 'tag' }, p.server.name)),
      h('div', { class: 'actions' }, h('button', { onclick: () => { groupSearch = p.name; location.hash = 'groups' } }, '权限组'), h('button', { onclick: () => kick(p) }, '踢出'), h('button', { class: 'danger', onclick: () => ban(p.name) }, '封禁'))))
      : pick(bans).map(p => h('li', {}, face(p.name), h('div', { class: 'grow' }, h('div', {}, p.name, ' ', places(p.servers)), h('div', { class: 'small soft' }, [p.reason && p.reason !== 'Banned by an operator.' ? p.reason : '没有写理由', p.created?.slice(0, 16)].filter(Boolean).join('　'))),
        h('button', { onclick: async () => { const to = scope('在哪里解除', p.servers); if (!await ask('解除封禁', h('div', { class: 'stack' }, h('p', {}, `解除后 ${p.name} 可以重新进服。`), to), '解除')) return; if (await across(to.pick(), '/api/bans/remove', { name: p.name }, `已解除 ${p.name} 的封禁`)) load() } }, '解除封禁')))
    list.replaceChildren(...(rows.length ? rows : [h('li', { class: 'empty' }, q ? '没有找到这个名字。' : tab === 'online' ? '现在没有人在线。' : '没有被封禁的玩家。')]))
  }
  const tabs = h('div')
  const drawTabs = () => tabs.replaceChildren(seg('名单', [['online', `在线 ${everyone().length}`], ['bans', `封禁 ${bans.length}`]], tab, v => { tab = v; draw() }))
  const failed = h('div')
  const load = async () => { const r = await gather('/api/bans'); bans = combine(r, 'bans'); if (page.live()) { failed.replaceChildren(unread(r)); drawTabs(); draw() } }
  search.addEventListener('input', draw)
  await Promise.all([refreshStatus(), load()])
  if (!page.live()) return
  main.replaceChildren(heading('玩家与封禁', '踢出和封禁都会立即生效。', h('button', { class: 'danger', onclick: () => ban('') }, '封禁玩家')), failed, h('div', { class: 'bar' }, tabs, search), h('section', { class: 'card' }, list))
  let last = ''
  watch(page, s => { const key = everyone().map(p => p.name + p.server.id).join(); if (key !== last) { last = key; drawTabs(); draw() } })
}

// ---------- 登录防护 ----------

const WHY = { FAILS: '输错密码太多', FAIL_NAMES: '试了多个账号', CODE_NAMES: '换名字刷验证码' }
const EVENTS = { CODE_ISSUED: '要求验证', CODE_VERIFIED: 'QQ 验证通过', WRONG_CODE: '群里发错验证码', BOUND: '绑定 QQ', BIND_CONFLICT: '绑定冲突', LOGIN_OK: '登录成功', LOGIN_FAIL: '密码错误', REGISTER: '注册', IP_LIMIT: '限制 IP', ALERT: '账号被多处试密码', WOULD_VERIFY: '陌生环境（只记录）',
  DENY_FROZEN: '拦下：已冻结', DENY_REG_LIMIT: '拦下：注册太多', DENY_BOT_DOWN: '拦下：机器人没连上', ADMIN_PASS: '管理员放行', ADMIN_PASS_USED: '使用了放行', FREEZE: '冻结', UNFREEZE: '解冻', EXEMPT: '免环境检查', UNEXEMPT: '恢复环境检查', UNBIND: '解绑', CLEAR_ENV: '清除常用环境', UNLIMIT: '解除 IP 限制' }
const RISKY = /^(DENY|LOGIN_FAIL|IP_LIMIT|ALERT|WRONG|BIND_CONFLICT)/
const VIA = { TRUSTED: '常用环境', EXEMPT: '免检查', PASS: 'QQ 验证', ADMIN: '管理员放行', GRACE: '绑定期内', OBSERVE: '只记录' }
/** 记录里的说明带着程序内部的词，换成中文。 */
const story = e => e.type === 'IP_LIMIT' ? WHY[e.detail] ?? '' : (e.detail ?? '').replace(/^(BIND|LOGIN) /, (_, k) => k === 'BIND' ? '绑定，' : '登录，').replace(/^([A-Z]+) /, (all, k) => VIA[k] ? VIA[k] + '，' : all)

async function guardPage(main, page) {
  let tab = 'home', data = await call('/api/guard')
  if (!page.live()) return
  const body = h('div', { class: 'stack' }), title = heading('登录防护', '新玩家和异地登录要先在 QQ 群验证。猜密码只限制来源 IP，不会锁账号。')
  if (!data.installed) return main.replaceChildren(title, h('section', { class: 'card empty' }, '代理的 plugins 里没有 SlattGuard-Velocity 插件。'))
  const edits = new Map()
  dirty = () => edits.size > 0
  let typing = null // 正在填的玩家名，定时刷新时不能冲掉
  const refresh = async quiet => { data = await call('/api/guard'); if (page.live() && tab === 'home' && !(quiet === true && typing?.isConnected && (typing.value || typing === document.activeElement))) home() }
  const act = async (op, name, then = refresh) => { const r = await change('/api/guard/act', { op, name }); if (r) { toast(r.reply || '已处理'); await then().catch(() => {}) } }

  const notice = () => data.offline && h('div', { class: 'notice' }, h('p', {}, data.offline), now?.proxy && h('button', { onclick: () => power('restart-proxy') }, icon('restart'), '重启代理'))
  function home() {
    const live = data.live, open = !!live?.enabled
    const toggle = h('input', { type: 'checkbox', class: 'switch', role: 'switch', id: 'guard-on', checked: data.on, disabled: !data.configured || !!data.offline, onchange: async () => {
      const yes = toggle.checked
      toggle.checked = data.on // 等服务端确认后再变
      if (await change('/api/guard/power', { on: String(yes) }, `登录防护已${yes ? '打开' : '关闭'}`)) refresh()
    } })
    const name = h('input', { type: 'text', placeholder: '玩家名', 'aria-label': '要放行的玩家名', maxLength: 20, autocomplete: 'off', spellcheck: false })
    typing = name
    const row = (label, value, note, bad) => h('div', { class: 'field inline' }, h('div', {}, h('b', { class: 'label' }, label), note && h('div', { class: 'small soft' }, note)), h('div', { class: 'control' }, h('span', { class: bad ? 'managed' : '' }, value)))
    const group = data.fields?.find(f => f.key === 'qq.group-openid')?.value
    body.replaceChildren(...[notice(),
      live?.broken && h('p', { class: 'notice' }, '登录防护启动失败，现在所有玩家都进不来。请到设置里检查，或先关闭它。'),
      h('section', { class: 'card' }, h('div', { class: 'field inline' }, h('div', {}, h('label', { htmlFor: 'guard-on' }, h('b', {}, '登录防护')), ' ', applies('now'), h('div', { class: 'small soft' }, data.on ? '开着。新玩家要先绑定 QQ' : '关着。玩家进服和以前一样')), h('div', { class: 'control' }, toggle)),
        live && row('QQ 机器人', live.bot, data.secret ? '' : '还没有填密钥，到“设置”里填写', !live.ready),
        open && row('已绑定 QQ', `${live.bound} 人`, `一共注册了 ${live.registered} 人`),
        open && live.wouldVerify > 0 && row('陌生环境登录', `${live.wouldVerify} 人`, '最近 24 小时，只记录没有拦')),
      live?.connected && (!group || live.groups.length > 0 && !live.groups.some(g => g.group === group)) && h('section', { class: 'card' }, h('h2', {}, '选择验证群'), h('p', { class: 'small soft' }, '在要用来验证的 QQ 群里发“验证”，几秒后会出现在这里。看清发消息的人，不要选错群。'),
        h('ul', { class: 'list' }, live.groups.length ? live.groups.map(g => h('li', {}, h('div', { class: 'grow' }, h('div', {}, `「${g.nickname}」在这个群发了消息`), h('div', { class: 'small soft' }, clock(g.at), ' · ', g.group)),
          h('button', { onclick: async () => { if (await change('/api/guard/settings', { rev: data.rev, changes: { 'qq.group-openid': g.group } }, '已选为验证群')) refresh() } }, '用这个群'))) : h('li', { class: 'empty' }, '还没有收到消息。'))),
      open && h('section', { class: 'card' }, h('h2', {}, '等待验证的玩家'), h('ul', { class: 'list' }, live.blocked.length ? live.blocked.map(b => h('li', {}, face(b.name), h('div', { class: 'grow' }, h('div', {}, b.name), h('div', { class: 'small soft' }, [WAITS[b.why], b.place, clock(b.at)].filter(Boolean).join(' · '))), h('button', { onclick: () => act('pass', b.name) }, '放行'))) : h('li', { class: 'empty' }, '没有。')),
        h('form', { class: 'bar after', onsubmit: e => { e.preventDefault(); const who = name.value.trim(); if (who) act('pass', who) } }, name, h('button', {}, '按名字放行'))),
      open && live.limits.length > 0 && h('section', { class: 'card' }, h('h2', {}, '暂时限制的 IP'), h('ul', { class: 'list' }, live.limits.map(l => h('li', {}, h('div', { class: 'grow' }, h('div', { class: 'num' }, l.ip), h('div', { class: 'small soft' }, `${WHY[l.reason] ?? l.reason}，到 ${due(l.until)}`)), h('button', { onclick: () => act('unlimit', l.ip) }, '解除')))))].filter(Boolean))
  }

  async function players() {
    const search = h('input', { type: 'search', placeholder: '搜索玩家名', 'aria-label': '搜索玩家名' }), list = h('ul', { class: 'list' })
    let turn = 0
    const load = async () => {
      const mine = ++turn, r = await call('/api/guard/players?q=' + encodeURIComponent(search.value.trim()))
      if (!page.live() || mine !== turn) return
      list.replaceChildren(...r.players.map(p => h('li', {}, face(p.name), h('div', { class: 'grow' }, h('div', {}, p.name, ' ', p.frozen && h('span', { class: 'tag managed' }, '已冻结'), p.alert && h('span', { class: 'tag managed' }, '近期有人试密码'), p.exempt && h('span', { class: 'tag' }, '免环境检查'), !p.registered && h('span', { class: 'tag' }, '没有注册')),
        h('div', { class: 'small soft' }, [p.qq ? `QQ：${p.qq}` : p.voucher ? `没有绑定，${p.voucher} 担保` : '没有绑定 QQ', p.env && `常用环境：${p.env}`].filter(Boolean).join(' · '))),
      h('button', { onclick: () => manage(p, load) }, '管理'))))
      if (!r.players.length) list.append(h('li', { class: 'empty' }, '没有找到。'))
      if (r.players.length === 200) list.append(h('li', { class: 'empty' }, '只显示前 200 个，请搜索名字。'))
    }
    let wait
    search.addEventListener('input', () => { clearTimeout(wait); wait = setTimeout(() => load().catch(e => toast(e.message, true)), 250) })
    body.replaceChildren(h('div', { class: 'bar' }, search), h('section', { class: 'card' }, list))
    await load()
  }
  async function manage(p, load) {
    let next = null
    const go = (text, op, cls = '') => h('button', { type: 'button', class: cls, onclick: () => { next = op; $('dialog').close() } }, text)
    await ask(p.name, h('div', { class: 'stack' }, h('p', { class: 'small soft' }, p.qq ? `已绑定 QQ：${p.qq}` : '没有绑定 QQ'), go('放行一次', 'pass'), p.exempt ? go('恢复检查登录环境', 'unexempt') : go('不再检查登录环境', 'exempt'), p.env && go('清除常用环境', 'clear'), p.qq && go('解绑 QQ', 'unbind'), p.frozen ? go('解冻', 'unfreeze') : go('冻结', 'freeze', 'danger')), '知道了')
    if (next) act(next, p.name, load)
  }

  async function events() {
    const { events } = await call('/api/guard/events')
    if (!page.live()) return
    let bad = ''
    const search = h('input', { type: 'search', placeholder: '搜索玩家、IP 或地区', 'aria-label': '搜索记录' }), list = h('ul', { class: 'list' })
    const draw = () => {
      const q = search.value.trim().toLowerCase(), hit = events.filter(e => (!bad || RISKY.test(e.type)) && `${e.name ?? ''} ${e.ip ?? ''} ${story(e)} ${EVENTS[e.type] ?? e.type}`.toLowerCase().includes(q))
      list.replaceChildren(...hit.map(e => h('li', {}, h('div', { class: 'small soft num' }, when(e.at)), h('div', { class: 'grow' }, h('div', { class: RISKY.test(e.type) ? 'managed' : '' }, EVENTS[e.type] ?? e.type, e.name && ` · ${e.name}`), h('div', { class: 'small soft' }, [e.ip, story(e)].filter(Boolean).join(' · '))))))
      if (!hit.length) list.append(h('li', { class: 'empty' }, '没有记录。'))
    }
    search.addEventListener('input', draw)
    draw()
    body.replaceChildren(h('div', { class: 'bar' }, seg('记录', [['', '全部'], ['bad', '异常']], '', v => { bad = v; draw() }), search), h('section', { class: 'card' }, list))
  }

  function config() {
    if (!data.fields) return body.replaceChildren(notice() || h('p', { class: 'notice' }, '插件还没有生成设置文件，重启一次代理后再来。'))
    edits.clear()
    const count = h('span'), bar = h('div', { class: 'save', hidden: true }, count, h('div', { class: 'actions' }, h('button', { onclick: config }, '放弃'), h('button', { class: 'main', onclick: save }, '保存')))
    async function save() {
      if (!await change('/api/guard/settings', { rev: data.rev, changes: Object.fromEntries(edits) }, data.offline ? '已保存，代理启动后生效' : '已保存并生效')) return
      edits.clear()
      data = await call('/api/guard')
      if (page.live() && tab === 'config') config()
    }
    const newSecret = async () => {
      const box = h('input', { type: 'password', autocomplete: 'off', spellcheck: false, maxLength: 128, required: true })
      if (!await ask('填写机器人密钥', h('div', { class: 'stack' }, h('label', {}, 'AppSecret', box), h('p', { class: 'small soft' }, '在 QQ 开放平台的机器人设置里复制。保存后任何人都看不到它，只能换新的。')), '保存', () => box.value.trim() !== '')) return
      if (!await change('/api/guard/secret', { secret: box.value.trim() }, '密钥已保存')) return
      const keep = new Map(edits)
      data = await call('/api/guard')
      if (page.live() && tab === 'config') { config(); if (keep.size) toast('其他没保存的改动要重新填', true) }
    }
    const field = f => {
      const id = 'guard-' + f.key.replace(/\W/g, '-'), input = f.type === 'choice' ? h('select', { id }, f.options.map(o => o.split('=')).map(([v, t]) => h('option', { value: v, selected: v === f.value }, t)))
        : h('input', { id, type: f.type, value: f.value, min: f.type === 'number' ? f.min : undefined, max: f.type === 'number' ? f.max : undefined, maxLength: f.type === 'text' ? f.max : undefined, spellcheck: false })
      const row = h('div', { class: 'field' }, h('div', {}, h('label', { htmlFor: id, class: 'label' }, f.label), f.help && h('div', { class: 'small soft' }, f.help)), h('div', { class: 'control' }, h('div', { class: 'cell' }, input)))
      input.addEventListener('input', () => {
        input.value === f.value ? edits.delete(f.key) : edits.set(f.key, input.value)
        row.classList.toggle('changed', edits.has(f.key))
        bar.hidden = !edits.size
        count.textContent = `${edits.size} 项未保存`
      })
      return row
    }
    body.replaceChildren(...[notice(), ...[...new Set(data.fields.map(f => f.group))].map((g, i) => h('section', { class: 'card' }, h('h2', {}, g, ' ', applies('now')),
      !i && h('div', { class: 'field' }, h('div', {}, h('b', { class: 'label' }, '机器人密钥'), h('div', { class: 'small soft' }, 'QQ 开放平台里的 AppSecret，不会显示出来')), h('div', { class: 'control' }, h('span', { class: data.secret ? '' : 'managed' }, data.secret ? '已填写 ' : '还没有填 '), h('button', { onclick: newSecret }, data.secret ? '更换' : '填写'))),
      data.fields.filter(f => f.group === g).map(field))), bar].filter(Boolean))
  }

  const views = { home, players, config, events }
  const show = async id => {
    if (tab === 'config' && id !== tab && edits.size && !await ask('还有未保存的改动', '离开后改动会丢失。', '离开')) return tabs.replaceWith(tabs = pick())
    if (id !== 'config') edits.clear()
    tab = id
    body.replaceChildren(h('p', { class: 'empty loading' }, '正在读取…'))
    try { await views[id]() } catch (e) { if (page.live() && tab === id) body.replaceChildren(h('section', { class: 'card empty' }, h('p', {}, e.message), h('button', { onclick: () => show(id) }, '重试'))) }
  }
  const pick = () => seg('登录防护', [['home', '概况'], ['players', '玩家'], ['config', '设置'], ['events', '记录']], tab, show)
  let tabs = pick()
  main.replaceChildren(title, h('div', { class: 'bar' }, tabs), body)
  home()
  page.every(5000, () => tab === 'home' ? refresh(true) : null)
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
  let data = [], players = [], shown = []
  /** 每个子服一个开关。 */
  const line = r => {
    const id = 'whitelist-' + r.server.id, toggle = h('input', { type: 'checkbox', class: 'switch', role: 'switch', id, checked: r.on, onchange: async () => {
      const yes = toggle.checked
      toggle.checked = r.on // 等服务端确认后再变
      if (await change('/api/whitelist/power', { on: String(yes), server: r.server.id }, `${r.server.name}的白名单已${yes ? '打开' : '关闭'}`)) load()
    } })
    return h('div', { class: 'field inline' }, h('div', {}, h('label', { htmlFor: id }, h('b', {}, many() ? r.server.name : '白名单')),
      h('div', { class: 'small soft' }, r.error || (r.on ? `已打开，只有名单里的 ${r.players.length} 人和 OP 能进` : `已关闭，任何人都能进，名单里的 ${r.players.length} 人会保留`)), r.easy && h('div', { class: 'small managed' }, 'EasyWhitelist 插件的白名单也打开了，玩家要同时在它的名单里才能进，这里不包含它')), h('div', { class: 'control' }, !r.error && toggle))
  }
  const switches = h('section', { class: 'card' })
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
    shown = players.filter(p => p.name.toLowerCase().includes(q))
    count.textContent = q ? `找到 ${shown.length} 位，共 ${players.length} 位` : `共 ${players.length} 位`
    list.replaceChildren(...shown.map(p => h('li', {},
      h('label', { class: 'who' }, h('input', { type: 'checkbox', value: p.name, onchange: e => { e.target.checked ? chosen.add(p.name) : chosen.delete(p.name); mark() } }), h('span', {}, p.name)),
      h('div', { class: 'tags grow' }, places(p.servers)), h('button', { onclick: () => remove([p.name]) }, '移除'))))
    if (!shown.length) list.append(h('li', { class: 'empty' }, q ? '名单里没有这个名字。' : '名单是空的。'))
    mark()
  }
  const load = async () => {
    const r = await gather('/api/whitelist')
    if (!page.live()) return
    data = r
    players = combine(r, 'players').sort((a, b) => a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1)
    switches.replaceChildren(h('h2', {}, '开关 ', applies('now')), ...r.map(line))
    for (const n of chosen) if (!players.some(p => p.name === n)) chosen.delete(n)
    draw()
  }
  const report = list => { const text = list.map(([s, r]) => (many() ? s.name + '：' : '') + r).join('\n'); text.includes('；') ? ask('白名单', text.replaceAll('；', '\n'), '知道了') : toast(list.map(([s, r]) => (many() ? s.name : '') + r.split('：')[0]).join('，')) }
  const remove = async names => {
    const its = players.filter(p => names.includes(p.name)), to = scope('从哪里移出', fleet().filter(s => its.some(p => p.servers.includes(s))))
    const kick = data.some(r => r.on && r.kick)
    if (!await ask('移出白名单', h('div', { class: 'stack' }, h('p', {}, `把 ${names.slice(0, 8).join('、')}${names.length > 8 ? ` 等 ${names.length} 位` : ''} 移出白名单？` + (kick ? '在线的会立即被踢出。' : '已经在线的不会被踢出。')), to), '移除')) return
    const r = await across(to.pick(), '/api/whitelist/remove', s => ({ names: its.filter(p => p.servers.includes(s)).map(p => p.name) }))
    if (r) { report(r); load() }
  }
  const add = async () => {
    const box = h('textarea', { rows: 8, placeholder: '每行一个，也可以用空格或逗号隔开', spellcheck: false }), to = scope('加到哪里', fleet(), hub().id)
    if (!await ask('添加到白名单', h('div', { class: 'stack' }, h('label', {}, '玩家名', box), h('p', { class: 'small soft' }, '可以一次粘贴很多人，最多 500 个。没进过服的玩家也能加，但名字的大小写要和他进服时完全一样。'), to), '添加', () => box.value.trim() !== '')) return
    const r = await across(to.pick(), '/api/whitelist/add', { names: box.value.split(/[\s,，;；、]+/).filter(Boolean) })
    if (r) { report(r); load() }
  }
  search.addEventListener('input', draw)
  await load()
  if (!page.live()) return
  main.replaceChildren(heading('白名单', '控制谁能进服，改动立即生效，不用重启。OP 不受白名单限制。' + (many() ? `玩家都先进${hub().name}，一般只管${hub().name}的就够了。` : ''), h('button', { class: 'main', onclick: add }, '添加玩家')), switches,
    h('div', { class: 'bar after' }, search),
    h('section', { class: 'card' }, h('div', { class: 'people-head' }, h('label', { class: 'who' }, every, h('span', { class: 'soft' }, '全选')), count), list), bar)
}

// ---------- OP ----------

async function opsPage(main, page) {
  const to = scope('加到哪里'), list = h('ul', { class: 'list' }), failed = h('div'), name = h('input', { type: 'text', placeholder: '玩家名', 'aria-label': '玩家名', maxLength: 17, autocomplete: 'off', spellcheck: false })
  const remove = async o => {
    const at = scope('从哪里移除', o.servers)
    if (o.servers.length > 1 && !await ask('移除 OP', h('div', { class: 'stack' }, h('p', {}, `移除 ${o.name} 的 OP。`), at), '继续')) return
    if (await across(at.pick(), '/api/ops/remove', { name: o.name }, `已移除 ${o.name} 的 OP`)) load()
  }
  const load = async () => {
    const r = await gather('/api/ops'), ops = combine(r, 'ops')
    if (!page.live()) return
    failed.replaceChildren(unread(r))
    list.replaceChildren(...ops.map(o => h('li', {}, face(o.name), h('div', { class: 'grow' }, h('div', {}, o.name, ' ', places(o.servers)), h('div', { class: 'small soft', title: o.uuid }, `等级 ${o.level}`)), h('button', { class: 'danger', onclick: () => remove(o) }, '移除'))))
    if (!ops.length) list.append(h('li', { class: 'empty' }, '现在没有 OP。'))
  }
  await load()
  if (!page.live()) return
  main.replaceChildren(heading('OP', 'OP 不受权限组限制，拥有全部命令权限。日常管理建议用权限组，只给少数人 OP。改动立即生效。'), failed,
    h('form', { class: 'bar', onsubmit: async e => {
      e.preventDefault()
      const n = name.value.trim()
      if (n && await across(to.pick(), '/api/ops/add', { name: n }, `已给 ${n} OP`)) { name.value = ''; load() }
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
  const all = await gather('/api/worlds')
  if (!page.live()) return
  // 所有子服的世界放在一个列表里
  const spots = all.flatMap(r => (r.worlds ?? []).map(w => ({ server: r.server, world: w }))), named = w => WORLDS[w] ? `${WORLDS[w]}（${w.slice(10)}）` : w
  const world = h('select', { 'aria-label': '世界' }, all.filter(r => r.worlds).map(r => { const list = r.worlds.map(w => h('option', { value: String(spots.findIndex(x => x.server === r.server && x.world === w)) }, (many() ? r.server.name + '：' : '') + named(w))); return many() ? h('optgroup', { label: r.server.name }, list) : list }))
  const search = h('input', { type: 'search', placeholder: '搜索规则', 'aria-label': '搜索规则' }), body = h('div')

  const show = async () => {
    const at = world.value, spot = spots[at]
    if (!spot) return body.replaceChildren(h('section', { class: 'card empty' }, '没有正在运行的子服，读不到规则。'))
    const { rules } = await call(on('/api/gamerules?world=' + encodeURIComponent(spot.world), spot.server.id))
    if (!page.live() || at !== world.value) return
    const left = new Set(Object.keys(rules)), cards = []
    const groups = Object.entries(RULES).map(([g, names]) => [g, Object.keys(names).filter(n => left.delete(n)), names])
    groups.push(['其他', [...left], {}])
    for (const [g, names, text] of groups) if (names.length) cards.push(h('section', { class: 'card' }, h('h2', {}, g), names.map(n => field(spot, n, text[n] || n, rules[n]))))
    body.replaceChildren(...cards)
    filter()
  }
  const field = (at, name, text, value) => {
    const id = 'rule-' + name, info = h('div', {}, h('label', { htmlFor: id }, text), h('div', {}, h('code', {}, name)))
    const save = v => change('/api/gamerules', { world: at.world, rule: name, value: v, server: at.server.id }, `${text}：${v === 'true' ? '开' : v === 'false' ? '关' : v}`)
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
  main.replaceChildren(heading('游戏规则', '只影响选中的世界。', applies('now')), unread(all), h('div', { class: 'bar' }, world, search), body)
}

// ---------- 服务器配置 ----------

async function settingsPage(main, page) {
  const list = await gather('/api/settings')
  if (!page.live()) return
  const good = list.filter(r => r.fields), first = good[0]
  if (!first) throw new Error(list[0]?.error ?? '没有找到子服')
  // 同一项配置把各个子服的值放在一起；键是“子服/配置项”，代理的只有一份
  const edits = new Map(), cards = h('div'), count = h('span'), search = h('input', { type: 'search', placeholder: '搜索配置项', 'aria-label': '搜索配置项' })
  const saveBar = h('div', { class: 'save', hidden: true }, count, h('div', { class: 'actions' }, h('button', { onclick: route }, '放弃'), h('button', { class: 'main', onclick: save }, '保存')))
  let group = ''
  dirty = () => edits.size > 0

  async function save() {
    const changed = [...edits.values()], who = e => e.f.applies === 'proxy' ? '代理' : e.r.server.name
    if (!await ask('保存配置', h('div', {}, h('ul', { class: 'diff' }, changed.map(e => h('li', {}, (many() ? who(e) + '：' : '') + e.f.label, ' ', applies(e.f.applies), h('br'), h('s', {}, show(e.f, e.f.value)), '　', h('b', {}, show(e.f, e.v))))), h('p', { class: 'small soft' }, '保存前会自动备份原文件。')), '保存')) return
    // 代理的改动跟着第一个子服一起存，放在最后：它一变，其他子服读到的版本就旧了
    const jobs = good.filter(r => changed.some(e => e.r === r)).sort((a, b) => (a === first) - (b === first)), bad = []
    for (const r of jobs) try { await call('/api/settings', { rev: r.rev, changes: Object.fromEntries(changed.filter(e => e.r === r).map(e => [e.f.key, e.v])), server: r.server.id }) } catch (e) { bad.push(`${r.server.name}：${e.message}`) }
    if (bad.length) { await ask('有些改动没有保存', bad.join('\n'), '知道了'); if (bad.length === jobs.length) return }
    else toast('已保存')
    edits.clear()
    saveBar.hidden = true
    await refreshStatus().catch(() => {})
    if (now && waiting() > 0) await showPending()
    route()
  }
  const show = (f, v) => f.type === 'toggle' ? (v === 'true' ? '开' : '关') : f.type === 'choice' ? options(f).find(o => o[0] === v)?.[1] || v : v || '（空）'
  const options = f => f.options.map(o => o.split('='))
  const groups = [...new Set(first.fields.map(f => f.group))]

  /** 一个子服（或代理）的一个输入框。 */
  const cell = (r, f, row, named) => {
    const key = f.applies === 'proxy' ? f.key : r.server.id + '/' + f.key, id = 'set-' + key.replace(/[^\w-]/g, '-')
    const input = f.type === 'toggle' ? h('input', { type: 'checkbox', class: 'switch', role: 'switch', id, checked: f.value === 'true' })
      : f.type === 'choice' ? h('select', { id }, options(f).map(([v, t]) => h('option', { value: v, selected: v === f.value }, t)))
        : h('input', { type: f.type === 'number' ? 'number' : 'text', id, value: f.value, min: f.type === 'number' ? f.min : undefined, max: f.type === 'number' ? f.max : undefined, maxLength: f.type === 'text' ? f.max : undefined })
    input.disabled = !!f.managed
    input.setAttribute('aria-label', (named ? r.server.name + '，' : '') + f.label)
    const box = h('div', { class: 'cell' }, named && h('label', { htmlFor: id, class: 'small' }, r.server.name, f.pending && h('span', { class: 'managed', title: '已保存，等待重启' + r.server.name }, ' 待重启')), input)
    input.addEventListener('input', () => {
      const v = f.type === 'toggle' ? String(input.checked) : input.value
      if (v === f.value) edits.delete(key)
      else edits.set(key, { r, f, v })
      box.classList.toggle('changed', edits.has(key))
      row.classList.toggle('changed', !!row.querySelector('.cell.changed'))
      saveBar.hidden = !edits.size
      count.textContent = `${edits.size} 项未保存`
    })
    return box
  }

  for (const name of groups) {
    const card = h('section', { class: 'card' }, h('h2', {}, name), first.fields.filter(f => f.group === name).map(f => {
      // 被 MiniMOTD 接管的各服都一样，只显示一份
      const spread = many() && f.applies !== 'proxy' && !f.managed, own = r => r.fields.find(x => x.key === f.key), row = h('div', { class: 'field' + (spread ? ' spread' + (f.type === 'text' ? ' long' : '') : f.type === 'toggle' ? ' inline' : '') })
      row.append(h('div', {}, h('b', { class: 'label' }, f.label), ' ', !f.managed && applies(f.applies, !spread && f.pending),
        f.managed ? h('div', { class: 'managed small' }, '已由 MiniMOTD 插件接管，这里只显示它的实际内容') : f.help && h('div', { class: 'small soft' }, f.help), h('code', {}, f.key.replace('velocity:', ''))),
      h('div', { class: 'control' }, (spread ? good : [first]).map(r => cell(r, own(r), row, spread))))
      return row
    }))
    card.dataset.group = name
    cards.append(card)
  }
  const filter = () => {
    const q = search.value.trim().toLowerCase()
    for (const c of cards.children) {
      for (const f of c.querySelectorAll('.field')) f.hidden = !f.firstElementChild.textContent.toLowerCase().includes(q)
      c.hidden = !!group && c.dataset.group !== group || !c.querySelector('.field:not([hidden])')
    }
    const top = [...cards.children].find(c => !c.hidden)
    for (const c of cards.children) c.style.marginTop = c === top ? '0' : ''
  }
  search.addEventListener('input', filter)
  main.replaceChildren(heading('服务器配置', (many() ? '每一项都列出所有子服的值，可以一起改完再保存。' : '') + '端口、数据库、RCON 和转发密钥由部署器管理，这里不显示也不能改。', h('a', { href: '#backups' }, '查看备份')), unread(list),
    h('div', { class: 'legend' }, h('span', {}, applies('server'), many() && now.proxy ? `重启${hub().name}会断开玩家；重启别的子服时玩家先去${hub().name}，好了再送回来` : '重启时在线玩家会断开'), now?.proxy && h('span', {}, applies('proxy'), '保存后点一下重载，玩家不受影响')),
    h('div', { class: 'bar' }, seg('分类', [['', '全部'], ...groups.map(g => [g, g])], '', v => { group = v; filter() }), search), cards, saveBar)
  filter()
}

// ---------- 插件 ----------

async function pluginsPage(main, page) {
  let only = ''
  const list = h('ul', { class: 'list' }), search = h('input', { type: 'search', placeholder: '搜索插件', 'aria-label': '搜索插件' }), count = h('p', { class: 'soft small' })
  const all = await gather('/api/plugins')
  if (now.proxy) all.push({ server: PROXY, ...await call(on('/api/plugins', PROXY.id)) })
  if (!page.live()) return
  // 同一个插件只列一行，后面写明哪些服务器装了、各是什么版本
  const rows = new Map()
  for (const r of all) for (const p of r.plugins ?? []) {
    const key = (p.name || p.file).toLowerCase()
    if (!rows.has(key)) rows.set(key, [])
    rows.get(key).push({ ...p, server: r.server })
  }
  const sorted = [...rows].sort(([a], [b]) => a < b ? -1 : 1).map(([, v]) => v), size = n => n < 2 ** 20 ? Math.ceil(n / 1024) + ' KB' : (n / 2 ** 20).toFixed(1) + ' MB'
  const draw = () => {
    const q = search.value.trim().toLowerCase(), mine = sorted.map(l => l.filter(p => !only || p.server.id === only)).filter(l => l.length), hit = mine.filter(l => l.some(p => `${p.name} ${p.file} ${p.description}`.toLowerCase().includes(q))), wait = mine.flat().filter(p => p.pending).length
    count.textContent = `共 ${mine.length} 个插件` + (wait ? `，其中 ${wait} 处是启动之后放进来的，重启后才会加载` : '')
    list.replaceChildren(...hit.map(l => {
      const p = l[0], same = new Set(l.map(x => x.version)).size === 1
      return h('li', {}, h('div', { class: 'grow' }, h('div', {}, h('b', {}, p.name || p.file), ' ', same && h('span', { class: 'soft num' }, p.version)),
        p.broken ? h('div', { class: 'small managed' }, '认不出这个文件，它可能不是插件，或放错了位置') : h('div', { class: 'small soft' }, [p.description, size(p.size)].filter(Boolean).join('　'))),
      h('div', { class: 'tags' }, l.map(x => h('span', { class: 'tag', title: x.file }, x.server.name, !same && h('span', { class: 'soft num' }, x.version), x.pending && h('span', { class: 'managed small' }, '等待重启')))))
    }))
    if (!hit.length) list.append(h('li', { class: 'empty' }, '没有找到插件。'))
  }
  search.addEventListener('input', draw)
  draw()
  main.replaceChildren(heading('插件', '这里只能查看。增删或更新插件要在服务器上换文件，然后重启。'), unread(all),
    h('div', { class: 'bar' }, seg('只看哪个服务器的', [['', '全部'], ...sides()], '', v => { only = v; draw() }), search), h('section', { class: 'card' }, count, list))
}

// ---------- 配置备份 ----------

async function backupsPage(main, page) {
  const all = await gather('/api/backups')
  if (!page.live()) return
  // 代理的备份每个子服都会带上，只取一份
  const backups = [...all.flatMap(r => (r.backups ?? []).filter(b => !b.proxy).map(b => ({ ...b, server: r.server }))), ...(all.find(r => r.backups)?.backups ?? []).filter(b => b.proxy).map(b => ({ ...b, server: PROXY }))].sort((a, b) => b.time - a.time)
  let only = ''
  const list = h('ul', { class: 'list' })
  const open = async b => {
    let r
    try { r = await call('/api/backups?name=' + encodeURIComponent(b.name)) } catch (e) { return toast(e.message, true) }
    if (!r.changes.length) return ask('没有差别', '这份备份和现在的配置相同，不用还原。', '知道了')
    const kind = b.proxy ? 'proxy' : 'server'
    if (!await ask('还原到 ' + when(b.time), h('div', {}, h('p', {}, applies(kind, false, b.proxy ? '' : b.server.name)), h('ul', { class: 'diff' }, r.changes.map(c => h('li', {}, c.label, h('br'), h('s', {}, c.now || '（空）'), '　', h('b', {}, c.was || '（空）')))), h('p', { class: 'small soft' }, '只还原上面这些项。现在的配置会先备份一份，端口和密码不受影响。')), '还原')) return
    if (!await change('/api/settings', { rev: r.rev, changes: Object.fromEntries(r.changes.map(c => [c.key, c.was])), server: b.proxy ? hub().id : b.server.id }, '已还原')) return
    await refreshStatus().catch(() => {})
    if (now && waiting() > 0) await showPending()
    route()
  }
  const draw = () => {
    const hit = backups.filter(b => !only || b.server.id === only)
    list.replaceChildren(...hit.map(b => h('li', {}, h('div', { class: 'grow' }, h('div', { class: 'num' }, when(b.time)), h('div', { class: 'small soft' }, b.server.name + (b.proxy ? ' velocity.toml' : ' server.properties'))), applies(b.proxy ? 'proxy' : 'server', false, b.proxy ? '' : b.server.name), h('button', { onclick: () => open(b) }, '对比并还原'))))
    if (!hit.length) list.append(h('li', { class: 'empty' }, '还没有备份。在“服务器配置”保存改动时会自动生成。'))
  }
  draw()
  main.replaceChildren(heading('配置备份', '每次保存配置前自动备份，每个文件保留最近 40 份。还原前会先列出差别。', seg('只看哪个服务器的', [['', '全部'], ...sides()], '', v => { only = v; draw() })), unread(all), h('section', { class: 'card' }, list))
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
  if (e.key === 'Escape') fold()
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
  const error = new URLSearchParams(location.search).get('error'), errors = BRAND.site?.errors
  if (error) history.replaceState(null, '', '/')
  try {
    await enter()
  } catch (e) {
    signedOut(error && errors ? errors[error] || errors.login_failed : e.status === 401 ? '' : e.message)
  }
})()
