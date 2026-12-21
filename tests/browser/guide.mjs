// node tests/browser/guide.mjs <Nix Pages directory or public README URL> [revision]
import {browser} from './driver.mjs'
import {pathToFileURL} from 'node:url'
import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import {readFileSync} from 'node:fs'

const source = process.argv[2]
const {verifyRenderer} = await import(pathToFileURL(process.env.TREE_RENDERER_CHECK))
assert.ok(source,'Pass the Nix Pages output or the published README URL')
const url = source.startsWith('https:') ? source : pathToFileURL(source+'/README.html').href
const inject = `
  Object.defineProperty(navigator,'clipboard',{value:{async writeText(text){window.copied=text}}})
  window.q=selector=>document.querySelector(selector)
  window.now=0
  Object.defineProperty(performance,'now',{value:()=>window.now})
  window.clocks=new Map()
  const interval=window.setInterval, clear=window.clearInterval
  window.setInterval=(fn,n,...args)=>{
    if(n!==530)return interval(fn,n,...args)
    const id=-1-clocks.size
    clocks.set(id,fn)
    return id
  }
  window.clearInterval=id=>clocks.delete(id)||clear(id)
  window.frame=()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(()=>r(true))))
  window.cell=async (x,y)=>{
    await frame()
    const canvas=q('#tty canvas'),ctx=canvas.getContext('2d')
    const w=canvas.width/Math.max(20,Math.floor(q('#tty').clientWidth/10))
    return Array.from(ctx.getImageData(x*w+1,y*canvas.height/5+1,1,1).data).slice(0,3)
  }
`
await browser(async ({call,tab,load,reload,resize,js,wait,snap,key,profile,download})=>{
  let nav=0
  async function open(w,h,fragment='',extra='') {
    await load(url+'?check='+(++nav)+'&r='+process.argv[3]+fragment,w,h,inject+extra)
    await wait("q('#state').textContent==='Local WASM' && q('#tty canvas')")
    await js('frame()')
    if (process.argv[3]) assert.equal(await js("JSON.parse(q('#frontmatter').textContent).revision"),process.argv[3])
    assert.equal(await js('document.documentElement.scrollWidth<=innerWidth'),true)
    assert.equal(await js("q('#tty').contains(document.activeElement)"),w>900&&!fragment)
    assert.equal(await js("q('#total').textContent"),'12,351 B planned')
    assert.ok(await js(`(()=>{
      const count=q('input[name=count]'),hint=q('#demo-limits')
      return count.max==='100' && count.getAttribute('aria-describedby')===hint.id &&
        hint.checkVisibility() && hint.innerText.includes('browser demo stops at 100 files') &&
        hint.innerText.includes('CLI') && hint.getBoundingClientRect().right<=innerWidth
    })()`))
    assert.ok(await js(`(()=>{
      const credit=q('footer a[href="https://usgraphics.com/products/berkeley-mono"]')
      return credit?.innerText==='Berkeley Mono' && credit.checkVisibility() &&
        credit.getBoundingClientRect().right<=innerWidth && getComputedStyle(credit).cursor==='pointer'
    })()`))
    assert.equal(await js("getComputedStyle(q('summary')).cursor"),'pointer')
    assert.equal(await js("getComputedStyle(q('summary'),'::marker').cursor"),'pointer')
    assert.deepEqual(await js("['#tty','#tty textarea'].map(s=>getComputedStyle(q(s)).caretColor)"),Array(2).fill('rgba(0, 0, 0, 0)'))
    assert.notEqual(await js("getComputedStyle(q('input')).caretColor"),'rgba(0, 0, 0, 0)')
  }
  for(const [w,h] of [[320,800],[390,844],[1360,860],[3440,1440]]){
    await open(w,h)
    await snap(w)
    if(w===3440) assert.ok(await js("q('article').getBoundingClientRect().left>=q('#demo').getBoundingClientRect().right && q('main').clientWidth>2100"))
    await js("q('summary').focus()")
    await key('Enter')
    assert.equal(await js("q('details').open"),true)
  }
  await open(1360,860)
  await verifyRenderer(js)
  await open(1360,860,'#share-a-fixture')
  assert.ok(await js('scrollY>0'))
  await reload(inject)
  await wait("q('#state').textContent==='Local WASM' && scrollY>0")
  assert.equal(await js("q('#tty').contains(document.activeElement)"),false)
  await tab('Emulation.setTouchEmulationEnabled',{enabled:true})
  await open(390,844)
  const point=await js(`(()=>{
    const summary=q('summary')
    summary.scrollIntoView({block:'center'})
    const rect=summary.getBoundingClientRect()
    const x=rect.x+rect.width-10, y=rect.y+rect.height/2
    if(getComputedStyle(document.elementFromPoint(x,y)).cursor!=='pointer') throw Error('Disclosure hit area')
    return {x,y}
  })()`)
  await tab('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[point]})
  await tab('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]})
  await wait("q('details').open")
  await tab('Emulation.setPageScaleFactor',{pageScaleFactor:2})
  assert.ok(await js('visualViewport.scale>1'))
  await tab('Emulation.setPageScaleFactor',{pageScaleFactor:1})
  await tab('Emulation.setTouchEmulationEnabled',{enabled:false})
  await open(1360,860)
  const gold=[255,198,0],bare=[25,53,73]
  assert.deepEqual(await js('cell(7,1)'),gold)
  assert.equal(await js('clocks.size'),0)
  for(const time of [0,250,500,750,1000]){
    const color=await js(`window.now=${time};cell(7,1)`)
    const expected=time===500?bare:time%500===0?gold:[140,126,37]
    assert.ok(color.every((v,i)=>Math.abs(v-expected[i])<=1),JSON.stringify({time,color,expected}))
  }
  await js('window.now+=500')
  assert.deepEqual(await js('cell(7,1)'),bare)
  await js("q('input').focus()")
  assert.deepEqual(await js('cell(7,1)'),gold)
  assert.equal(await js('clocks.size'),0)
  await js("q('#tty textarea').focus()")
  assert.equal(await js('clocks.size'),0)
  assert.deepEqual(await js('cell(7,1)'),gold)
  assert.deepEqual(await js('window.now+=500;cell(7,1)'),bare)
  const other=await call('Target.createTarget',{url:'about:blank',background:false})
  assert.deepEqual(await js('[document.hasFocus(),clocks.size]'),[false,0])
  await tab('Page.bringToFront')
  await call('Target.closeTarget',other)
  assert.deepEqual(await js('[document.hasFocus(),clocks.size]'),[true,0])
  assert.deepEqual(await js('cell(7,1)'),gold)
  await tab('Emulation.setEmulatedMedia',{features:[{name:'prefers-reduced-motion',value:'reduce'}]})
  await js('frame()')
  assert.deepEqual(await js('window.now+=500;cell(7,1)'),gold)
  await tab('Emulation.setEmulatedMedia',{features:[]})
  const {x,y,scroll}=await js(`(()=>{
    q('#tty').scrollIntoView({block:'start'})
    const {x,y}=q('#tty canvas').getBoundingClientRect()
    return {x,y,scroll:scrollY}
  })()`)
  const mouse=(type,dx,buttons)=>tab('Input.dispatchMouseEvent',{type,x:x+dx,y:y+7,buttons,button:'left',clickCount:1})
  assert.ok(scroll>0)
  await mouse('mousePressed',3,1)
  assert.equal(await js('scrollY'),scroll)
  await mouse('mouseMoved',58,1)
  await mouse('mouseReleased',58,0)
  assert.deepEqual(await js('[scrollY,window.copied]'),[scroll,'Try 27'])
  await open(1360,860)
  const type=async keys=>{for(const input of keys)await key(input)}
  const run=async (keys,seed)=>{
    await type([...keys,'Enter'])
    await wait(`q('#cmd').textContent.includes('--seed ${seed} ') && q('#status').textContent.includes('Exit 0')`)
  }
  await type([...'32 4 2 64','Home','ArrowLeft','Delete','ArrowRight','8','Backspace','7'])
  assert.deepEqual(await js('cell(9,1)'),gold)
  await run([],27)
  const edited=await js("q('#tree').innerText")
  await run('27 4 2 64',27)
  assert.equal(await js("q('#tree').innerText"),edited)
  await type(['ArrowUp','Home','ArrowRight','Delete','8','End','ArrowRight','Home'])
  await run([],28)
  await type([...'4 0 4 0','Enter'])
  await wait("q('#status').textContent.includes('Exit 1')")
  assert.ok(await js("q('#cmd').textContent.includes('--seed 28 ')"))
  await type([...'gen-fake-tree --seed bad!','Enter'])
  await wait("q('#status').textContent.includes('Choose a seed')")
  await resize(320,820)
  await js('frame()')
  const pasted='gen-fake-tree --seed 0x269 --max-files 9 --max-depth 3 --max-size 12K'
  await js(`(()=>{
    const clipboardData = new DataTransfer()
    clipboardData.setData('text/plain',${JSON.stringify(pasted+'\r\n')})
    q('#tty textarea').dispatchEvent(new ClipboardEvent('paste',{clipboardData,bubbles:true,cancelable:true}))
  })()`)
  await js('frame()')
  assert.ok(await js("q('#status').textContent.includes('Choose a seed') && q('#cmd').textContent.includes('--seed 28 ')"))
  async function lastCells() {
    const cols=await js("Math.max(20,Math.floor(q('#tty').clientWidth/10))")
    const end='tree > '.length+pasted.length
    const offset=end-1
    const rows=5
    assert.ok(2+Math.floor(end/cols)<=rows)
    await js('frame()')
    return js(`(()=>{
      const canvas=q('#tty canvas'),ctx=canvas.getContext('2d')
      const w=canvas.width/${cols},h=canvas.height/${rows}
      function inspect(index) {
        const data=ctx.getImageData(index%${cols}*w,(1+Math.floor(index/${cols}))*h,w,h).data
        const colors=[]
        for(let i=0;i<data.length;i+=4) colors.push((data[i]<<16)|(data[i+1]<<8)|data[i+2])
        return colors
      }
      return {letter:inspect(${offset}),space:inspect(${end})}
    })()`)
  }
  // Compare the K's actual ink mask. A thin antialiased glyph can have
  // zero opaque foreground pixels, and can reach the corner of the cell.
  const before=await lastCells()
  assert.ok(before.space.every(pixel=>pixel===0xffc600))
  const ink=before.letter.map(pixel=>pixel!==0x193549)
  assert.ok(ink.includes(true) && ink.includes(false))
  await key('ArrowLeft')
  const wrapped=await lastCells()
  assert.deepEqual(wrapped.letter.map(pixel=>pixel!==0xffc600),ink)
  assert.ok(wrapped.space.every(pixel=>pixel===0x193549))
  await resize(1360,860)
  await js('frame()')
  assert.deepEqual(await lastCells(),wrapped)
  await run('3',617)
  assert.ok(await js("q('#cmd').textContent.includes('--max-size 123K')"))
  await js("q('input').focus();q('input').select()")
  await type('19')
  await key('Enter')
  await wait("q('#cmd').textContent.includes('--seed 19 ')")
  await js("q('#reset').click()")
  await wait("q('#cmd').textContent.includes('--seed 2159 ')")
  await js("q('#copy').click()")
  await wait("q('#copy').textContent==='Copied'")
  assert.ok(await js("window.copied===q('#cmd').textContent"))
  await tab('Network.enable')
  await tab('Network.emulateNetworkConditions',{offline:true,latency:0,downloadThroughput:-1,uploadThroughput:-1})
  await download('#archive')
  await wait("q('#progress a')")
  await download('#download')
  await tab('Network.emulateNetworkConditions',{offline:false,latency:0,downloadThroughput:-1,uploadThroughput:-1})
  assert.equal(readFileSync(profile+'/fixture.paths','utf8'),await js("decodeURIComponent(q('#download').href.split(',')[1])"))
  const listing=execFileSync('7zz',['l','-slt',profile+'/fixture-2159.7z'],{encoding:'utf8'})
  assert.match(listing,/fixture\/.gen-fake-tree-manifest.json/)
  await js("q('#tty textarea').focus()")
  await type([...'22 101 5 1024','Enter'])
  await wait("q('#status').textContent.includes('Browser demo limits') && q('#status').textContent.includes('CLI')")
  assert.ok(await js("q('#cmd').textContent.includes('--seed 2159 ')"))
  await run('22 100 5 1024',22)
  assert.equal(await js("q('output').innerText"),'100 files · 15 dirs')
  assert.equal(await js("document.querySelectorAll('#tree .file').length"),100)
  await download('#archive')
  const packed=execFileSync('7zz',['x','-so',profile+'/fixture-22.7z','fixture/.gen-fake-tree-manifest.json'])
  assert.equal(JSON.parse(packed).file_count,100)
  await open(390,844,'',`window.Worker=class {postMessage(){window.late=()=>this.onmessage({data:{bytes:new Uint8Array([1])}})} terminate(){window.stopped=true}}`)
  await js("q('#archive').click()")
  await wait("q('#archive').textContent==='Cancel'")
  await js("q('#archive').click()")
  await wait("window.stopped && q('#progress').textContent.includes('canceled')")
  await js("window.late();frame()")
  assert.ok(await js("!q('#progress a') && q('#progress').textContent.includes('canceled')"))
  await open(390,844,'',`window.Worker=class {constructor(){throw Error('blocked')}}`)
  await js("q('#archive').click()")
  await wait("q('#progress').textContent.includes('Could not build')")
  assert.ok(await js("q('#download').href.startsWith('data:')"))
  await load(url+'?fallback',390,844,inject+'window.WebAssembly=undefined')
  await wait("q('#status').textContent.includes('WebAssembly unavailable')")
  assert.ok(await js("q('#tree').innerText.includes('allegoric.md')"))
  await load(url+'?terminal',390,844,inject+'Object.defineProperty(window,"GhosttyWeb",{get(){return undefined},set(){}})')
  await wait("q('#console').hidden && !q('form').hidden")
  await tab('Emulation.setScriptExecutionDisabled',{value:true})
  await load(url+'?static',320,820)
  assert.ok(await js("document.querySelector('#tree').innerText.includes('allegoric.md') && document.querySelector('form').hidden"))
  console.log('Guide, editing, responsive layouts, offline downloads and fallbacks passed')
})
