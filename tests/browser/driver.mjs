// Node's built-ins and a Chromium debugging pipe. No listening socket or
// dependency on a running profile. Run from the project root.
import {spawn} from 'node:child_process'
import {mkdtempSync, mkdirSync, writeFileSync} from 'node:fs'
import {resolve} from 'node:path'
import assert from 'node:assert/strict'

export async function browser(run) {
  const root = resolve('web/elm/elm-stuff/browser')
  mkdirSync(root, {recursive:true})
  const profile = mkdtempSync(root+'/run-')
  const chrome = spawn(process.env.CHROMIUM || 'chromium', [
    '--headless','--disable-gpu','--disable-background-networking','--no-first-run',
    '--remote-debugging-pipe','--user-data-dir='+profile,'about:blank'
  ], {stdio:['ignore','ignore','ignore','pipe','pipe']})
  const pending = new Map()
  const errors = []
  let seq=0, buffer='', loaded, finished
  chrome.stdio[4].setEncoding('utf8').on('data',chunk=>{
    buffer+=chunk
    while (buffer.includes('\0')) {
      const pos = buffer.indexOf('\0')
      const msg = JSON.parse(buffer.slice(0,pos))
      buffer = buffer.slice(pos+1)
      if (msg.id) {
        pending.get(msg.id)?.(msg)
        pending.delete(msg.id)
      } else if (msg.method==='Page.loadEventFired') {
        loaded?.()
      } else if (msg.method==='Browser.downloadProgress' && msg.params.state!=='inProgress') {
        finished?.(msg.params.state)
      } else if (msg.method==='Runtime.exceptionThrown') {
        errors.push(msg.params.exceptionDetails.exception?.description || msg.params.exceptionDetails.text)
      } else if (msg.method==='Runtime.consoleAPICalled' && msg.params.type==='error') {
        errors.push(msg.params.args.map(arg=>arg.value))
      }
    }
  })
  function call(method,params={},sessionId) {
    return new Promise((ok,fail)=>{
      const id=++seq
      pending.set(id,msg=>msg.error ? fail(Error(msg.error.message)) : ok(msg.result))
      chrome.stdio[3].write(JSON.stringify({id,method,params,sessionId})+'\0')
    })
  }
  try {
    console.log('Browser evidence',profile)
    const {targetId} = await call('Target.createTarget',{url:'about:blank'})
    const {sessionId} = await call('Target.attachToTarget',{targetId,flatten:true})
    const tab = (method,params)=>call(method,params,sessionId)
    await tab('Page.enable')
    await tab('Runtime.enable')
    await tab('Page.bringToFront')
    const js = async expression=>{
      const r = await tab('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true})
      if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text)
      return r.result.value
    }
    const wait = condition => js(`new Promise((ok,fail)=>{
      const guard=setTimeout(()=>fail(Error(document.body.innerText.slice(0,1200))),30000)
      function check(){
        if (${condition}) {clearTimeout(guard);ok(true)}
        else requestAnimationFrame(check)
      }
      check()
    })`)
    const resize = (width,height)=>tab('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:width<600})
    async function navigate(method,params,inject) {
      const hook = await tab('Page.addScriptToEvaluateOnNewDocument',{source:inject})
      const done = new Promise(resolve=>{loaded=resolve})
      await tab(method,params)
      await done
      await tab('Page.removeScriptToEvaluateOnNewDocument',hook)
      await js('window.runtime')
      assert.deepEqual(errors,[])
    }
    async function load(url,width,height,inject='') {
      await resize(width,height)
      await navigate('Page.navigate',{url},inject)
    }
    const reload=inject=>navigate('Page.reload',{},inject)
    async function snap(name) {
      const {data}=await tab('Page.captureScreenshot')
      writeFileSync(profile+'/'+name+'.png',Buffer.from(data,'base64'))
    }
    async function key(key) {
      const text = key==='Enter'?'\r':key.length===1?key:''
      const code = key===' '?'Space':/^[0-9]$/.test(key)?'Digit'+key:key
      await tab('Input.dispatchKeyEvent',{type:'keyDown',key,code,text})
      await tab('Input.dispatchKeyEvent',{type:'keyUp',key,code})
    }
    await call('Browser.setDownloadBehavior',{behavior:'allow',downloadPath:profile,eventsEnabled:true})
    async function download(selector) {
      const complete = new Promise(resolve=>{finished=resolve})
      await js(`document.querySelector('${selector}').click()`)
      assert.equal(await complete,'completed')
    }
    await run({call,tab,load,reload,resize,js,wait,snap,key,profile,download})
    assert.deepEqual(errors,[])
  } finally {
    await call('Browser.close')
  }
}
