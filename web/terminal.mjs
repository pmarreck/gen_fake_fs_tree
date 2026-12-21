// Ghostty owns only its canvas and keyboard. Elm owns the editable line,
// history, submission, errors and the insertion point.
async function mountPrompt(host, send) {
  await GhosttyWeb.init()
  const term = new GhosttyWeb.Terminal({
    rows: 3, cols: 28, fontSize: 15, fontFamily: getComputedStyle(host).getPropertyValue('--mono').trim(),
    cursorStyle: 'block', cursorBlink: false,
    theme: {background:'#193549', foreground:'#fff', yellow:'#ffc600', cursor:'#ffc600'}
  })
  const focus = term.focus.bind(term)
  term.focus = () => {}
  try { term.open(host) } finally { term.focus = focus }
  // Ghostty Web 0.4 already draws the visible cursor once per frame. Tint
  // that cell in its own pass, keeping the character under the block legible.
  const renderer = term.renderer
  const draw = renderer.renderCursor
  const motion = matchMedia('(prefers-reduced-motion: reduce)')
  let origin, active, lastX, lastY
  function syncCursor() {
    active = !motion.matches && !document.hidden && document.hasFocus() && host.contains(document.activeElement)
    origin = performance.now()
  }
  renderer.renderCursor = function (x,y) {
    const now = performance.now()
    if (x!==lastX || y!==lastY) origin = now
    lastX=x
    lastY=y
    const u = active ? Math.abs(1 - ((now-origin)%1000)/500) : 1
    const strength = u*u*(3-2*u)
    const cell = this.currentBuffer.getLine(y)?.[x]
    const ctx = this.ctx
    const {width,height} = this.getMetrics()
    ctx.fillStyle = this.theme.background
    ctx.fillRect(x*width,y*height,width,height)
    if (cell) this.renderCellBackground(cell,x,y)
    ctx.globalAlpha = strength
    draw.call(this,x,y)
    ctx.globalAlpha = 1
    if (cell?.codepoint) {
      // The editable part of this prompt uses unstyled ASCII on #193549.
      const mix = (a,b) => Math.round(a+(b-a)*strength)
      this.renderCellText({...cell,fg_r:mix(cell.fg_r,25),fg_g:mix(cell.fg_g,53),fg_b:mix(cell.fg_b,73)},x,y)
    }
  }
  host.addEventListener('focusin', syncCursor)
  host.addEventListener('focusout', syncCursor)
  window.addEventListener('focus', syncCursor)
  window.addEventListener('blur', syncCursor)
  document.addEventListener('visibilitychange',syncCursor)
  motion.addEventListener('change',syncCursor)
  syncCursor()

  function display(next) {
    const {message,prefix,line,cols,row,column} = next
    if (typeof prefix !== 'string' || !/^[ -~]{1,19}$/.test(prefix) ||
        typeof line !== 'string' || !/^[ -~]{0,192}$/.test(line) || ![cols,row,column].every(Number.isInteger) ||
        cols<20 || cols>256 || row<0 || column<0 || column>=cols || row*cols+column>line.length+prefix.length ||
        typeof message !== 'string' || /[\x00-\x1f]/.test(message)) throw Error('Invalid terminal frame')
    const rows = Math.max(3,2+Math.floor((prefix.length+line.length)/cols))
    if (cols !== term.cols || rows !== term.rows) term.resize(cols,rows)
    term.write('\x1b[2J\x1b[H'+message.slice(0,cols-1)+'\r\n\x1b[33m'+prefix+'\x1b[0m'+line+
      '\x1b['+(row+2)+';'+(column+1)+'H')
  }
  const resize = new ResizeObserver(()=>{
    const columns = Math.min(256,Math.max(20,Math.floor((host.clientWidth-12)/10)))
    if (columns !== term.cols) send({tag:'columns',columns})
  })
  resize.observe(host)
  const data = term.onData(chunk=>send({tag:'keys',chunk}))
  // Treat pasted newlines as data. Only an explicit Enter submits a command.
  function paste(event) {
    event.preventDefault()
    event.stopImmediatePropagation()
    send({tag:'paste',chunk:event.clipboardData?.getData('text/plain') || ''})
  }
  host.addEventListener('paste',paste,true)
  const label = 'Tree prompt. Enter seed, files, depth and KiB or type help.'
  host.setAttribute('aria-label',label)
  host.querySelector('textarea')?.setAttribute('aria-label',label)
  if (innerWidth>820 && !matchMedia('(pointer: coarse)').matches &&
      document.activeElement === document.body && !location.hash) host.focus({preventScroll:true})
  return {
    display,
    dispose() {
      resize.disconnect()
      data.dispose()
      host.removeEventListener('paste',paste,true)
      host.removeEventListener('focusin',syncCursor)
      host.removeEventListener('focusout',syncCursor)
      window.removeEventListener('focus',syncCursor)
      window.removeEventListener('blur',syncCursor)
      document.removeEventListener('visibilitychange',syncCursor)
      motion.removeEventListener('change',syncCursor)
      renderer.renderCursor = draw
      term.dispose()
    }
  }
}
