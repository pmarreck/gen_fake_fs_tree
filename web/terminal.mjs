// @big_o {"function":"terminal.mountPrompt","id":"input","n":"keystrokes","work":"accepted characters","model":"O(n)"}
async function mountPrompt(host, submit) {
  await GhosttyWeb.init()
  const term = new GhosttyWeb.Terminal({
    rows: 3, cols: 28, fontSize: 15, fontFamily: '"Berkeley Mono", monospace',
    cursorStyle: 'block',
    theme: {background:'#193549', foreground:'#fff', yellow:'#ffc600', cursor:'#ffc600'}
  })
  host.parentElement.hidden = false
  // Ghostty's open() calls focus() and schedules a second focus. Suppress
  // that call during mounting so only an explicit desktop policy can opt in.
  const focus = term.focus.bind(term)
  term.focus = () => {}
  try { term.open(host) } finally { term.focus = focus }
  // Ghostty moves focus between the editable host and its keyboard textarea.
  function syncCursor() {
    term.options.cursorBlink = document.hasFocus() && host.contains(document.activeElement)
  }
  host.addEventListener('focusin', syncCursor)
  host.addEventListener('focusout', syncCursor)
  window.addEventListener('focus', syncCursor)
  window.addEventListener('blur', syncCursor)
  syncCursor()
  const fit = () => term.resize(Math.max(23, Math.floor(host.clientWidth / 10)), 3)
  fit()
  new ResizeObserver(fit).observe(host)
  let line = ''
  function prompt(message) {
    line = ''
    term.write('\x1b[2J\x1b[H' + message + '\r\n\x1b[33mtree > \x1b[0m')
  }
  term.onData(data => {
    if (data.startsWith('\x1b')) return
    for (const key of data.slice(0,64)) {
      if (key === '\r' || key === '\n') {
        const input = line.trim()
        if (/^\d+( +\d+){3}$/.test(input)) submit(input.split(/ +/).map(Number))
        else prompt('Try 27 4 2 64')
        break
      }
      if (key === '\x7f' || key === '\b') {
        if (line) { line = line.slice(0,-1); term.write('\b \b') }
      } else if (/^[ -~]$/.test(key) && line.length < 24) {
        line += key
        term.write(key)
      }
    }
  })
  host.querySelector('textarea')?.setAttribute('aria-label','Tree prompt. Seed, files, depth and KiB')
  if (innerWidth > 820 && !matchMedia('(pointer: coarse)').matches &&
      document.activeElement === document.body && !location.hash) term.focus()
  return prompt
}
