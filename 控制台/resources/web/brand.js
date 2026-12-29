'use strict'
// 这个版本的名字和登录方式。site 为空时用账号密码登录；要跳到别的网站登录就写 { note, button, errors }。
// wordmark 是字标图片，不写就显示 logo.png 加名字。定制版还可以写 partner: { dark: 深色用的合作标志, light: 浅色用的 } 和 note: '某某定制版'。
const BRAND = {
  name: 'JMSL', product: '远程控制面板', site: null,
  wordmark: "data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='358' height='100' viewBox='0 0 358 100'><path d='M5.5 62V79.5L20.5 94.5H45.5L60.5 79.5V0M95.5 100V0M168.5 100V0M268 5.5H218.5L203.5 20.5V35L218.5 50H247.5L262.5 65V79.5L247.5 94.5H198M297.5 0V100' fill='none' stroke='%23F5F1E6' stroke-width='11' stroke-miterlimit='8'/><path d='M98 0H104L132 47L160 0H166V9L132 63L98 9Z' fill='%23F5F1E6'/><path d='M307 94.5H358' stroke='%23FFC93C' stroke-width='11'/></svg>"
}
