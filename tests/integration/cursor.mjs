import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {runInNewContext} from 'node:vm'

const html = readFileSync(process.argv[2] + '/README.html', 'utf8')
const ghostty = html.match(/<script>([\s\S]*?)<\/script>/)[1]
const adapter = html.match(/<script id="ghostty-adapter">([\s\S]*?)<\/script>/)[1]
const terminal = readFileSync(new URL('../../web/terminal.mjs', import.meta.url), 'utf8')

// Run the shipped Ghostty renderer with a manual clock. Sample the middle
// of the cell after "tree > " so stale pixels, bars and underlines fail.
const cellWidth = 10, cellHeight = 17
const cursorX = ('tree > '.length + 0.5) * cellWidth, cursorY = 1.5 * cellHeight
let frame, painted, now = 0
const motion = Object.assign(new EventTarget(),{matches:false})
const intervals = new Set()
const canvas = {
  measureText: () => ({width:cellWidth, actualBoundingBoxAscent:12, actualBoundingBoxDescent:3}),
  scale() {}, fillText() {},
  resetTransform() { this.translation = [0,0] },
  clearRect() { this.block = null },
  save() { this.alpha = this.globalAlpha },
  restore() { this.globalAlpha = this.alpha },
  setTransform(a,b,c,d,x,y) { this.translation = [x,y] },
  drawImage(layer,sx,sy,sw,sh,x,y,w,h) {
    if (x <= cursorX && cursorX < x+w && y <= cursorY && cursorY < y+h) {
      assert.deepEqual(layer.context.block,[0,0,cellWidth,cellHeight,'#ffc600'])
      painted = this.globalAlpha
    }
  },
  fillRect(x,y,w,h) {
    if (this.translation) {
      this.block = [x+this.translation[0],y+this.translation[1],w,h,this.fillStyle]
      return
    }
    if (x <= cursorX && cursorX < x+w && y <= cursorY && cursorY < y+h) {
      painted = this.fillStyle === '#ffc600' ? this.globalAlpha : 0
    }
  }
}
class Element extends EventTarget {
  style = {}
  context = Object.create(canvas)
  clientWidth = 300
  hasAttribute() { return false }
  getAttribute() { return null }
  setAttribute() {}
  appendChild(child) { child.parentElement = this }
  getContext() { return this.context }
  querySelector() { return keyboard }
  querySelectorAll() { return [keyboard] }
  contains(el) { return el === this || el.parentElement === this }
  focus() {
    document.activeElement = this
    host.dispatchEvent(new Event('focusin'))
  }
}
const window = new EventTarget(), document = new EventTarget()
const host = new Element(), keyboard = new Element()
host.parentElement = new Element()
let active = true
document.activeElement = document.body = {}
document.hasFocus = () => active
document.createElement = tag => tag === 'textarea' ? keyboard : new Element()
window.setInterval = fn => { intervals.add(fn); return fn }
const location = new URL('https://example.org/README.html')
const mount = runInNewContext(ghostty + '\n' + adapter + '\n' + terminal + '\nmountPrompt', {
  window, document, location, self:{location}, URL, TextEncoder, TextDecoder, AbortController,
  fetch(url) {
    assert.equal(new URL(url).protocol, 'data:')
    return fetch(url)
  },
  performance:{now:()=>now},
  getComputedStyle:()=>({position:'relative'}),
  innerWidth:1024, matchMedia:()=>motion, ResizeObserver:class { observe() {} },
  requestAnimationFrame:fn => { frame = fn }, clearInterval:fn => intervals.delete(fn),
  setTimeout:fn => fn()
})
let input = ''
const prompt = await mount(host, ({tag,chunk,columns}) => {
  if (tag==='columns') assert.equal(columns,30)
  else input += chunk
})
prompt.display({message:'Try 27 4 2 64',prefix:'tree > ',line:'',cursor:0,cols:30,row:0,column:7})
function strength(elapsed) {
  now += elapsed
  frame()
  return painted
}
function block(tick = true) { return strength(tick ? 500 : 0) === 1 }
assert.equal(document.activeElement, host)
assert.equal(intervals.size, 0, 'no competing native blink')
assert.deepEqual([0,250,250,250,250].map(strength),[1,0.5,0,0.5,1])
assert.deepEqual([block(false), block(), block()], [true,false,true], 'focused block blinks')
assert.equal(block(), false)
active = false
window.dispatchEvent(new Event('blur'))
assert.equal(intervals.size, 0)
assert.deepEqual([block(false), block(), block()], [true,true,true], 'window blur restores a solid block')
active = true
window.dispatchEvent(new Event('focus'))
assert.equal(block(), false)
document.activeElement = document.body
host.dispatchEvent(new Event('focusout'))
assert.equal(intervals.size, 0)
assert.deepEqual([block(false), block(), block()], [true,true,true], 'field blur restores a solid block')
keyboard.focus()
assert.deepEqual([block(), block()], [false,true], 'keyboard focus resumes blinking')
for (const [object,key,target,event] of [[motion,'matches',motion,'change'],[document,'hidden',document,'visibilitychange']]) {
  assert.equal(strength(500),0)
  object[key]=true
  target.dispatchEvent(new Event(event))
  assert.deepEqual([0,500,500].map(strength),[1,1,1])
  object[key]=false
  target.dispatchEvent(new Event(event))
  assert.equal(strength(0),1)
}
const paste = new Event('paste')
paste.clipboardData = {getData: () => '27 4 2 64\r'}
keyboard.dispatchEvent(paste)
assert.equal(input, '27 4 2 64\r')
assert.ok(html.includes(terminal), 'Pages includes the tested prompt')
const css = html.match(/<style>([\s\S]*?)<\/style>/)[1]
const hostStyle = css.match(/#tty\s*\{([^{}]+)\}/)[1]
assert.match(hostStyle, /position:\s*relative/, 'anchor the keyboard input to the prompt')
assert.match(hostStyle, /overflow:\s*clip/, 'focus must not scroll the canvas during selection')
const hidden = [...css.matchAll(/([^{}]+)\{[^{}]*caret-color:\s*transparent\b[^{}]*\}/g)]
  .flatMap(match => match[1].split(',').map(selector => selector.trim()))
assert.deepEqual(hidden.sort(), ['#tty', '#tty [contenteditable]', '#tty textarea'])
console.log('Ghostty block blinks only with active keyboard focus and accepts input after refocus')
