const byId = id => document.getElementById(id)
const embedded = id => byId(id).textContent

function plan(wasm, request) {
  const {seed,count,depth,budget} = request
  if (![seed,count,depth,budget].every(token => typeof token === 'string' && token.length <= 32)) throw Error('Invalid arguments')
  const token = new TextEncoder().encode(seed)
  if (token.length > 32) throw Error('Invalid seed')
  new Uint8Array(wasm.memory.buffer,wasm.address(),token.length).set(token)
  const parsed = Number(wasm.parseSeed(token.length))
  if (parsed < 0) throw Error('Choose a seed from 0 to 4294967295.')
  if (![count,depth,budget].every(n=>/^\d+$/.test(n))) throw Error('Use whole numbers for the limits.')
  const settings = [parsed,Number(count),Number(depth),Number(budget)]
  return {settings,rows:generate(wasm,...settings)}
}

async function copyCommand(text) {
  try {
    await navigator.clipboard.writeText(text)
    return true
  } catch {
    if (byId('cmd').textContent === text) {
      const range = document.createRange()
      range.selectNodeContents(byId('cmd'))
      getSelection().removeAllRanges()
      getSelection().addRange(range)
    }
    return false
  }
}

async function start() {
  const app = Elm.Main.init({node:byId('application'),flags})
  const send = app.ports.event.send
  const archive = archiveDevice(send, embedded)
  let wasm, prompt
  async function dispatch(request) {
    const {id,tag} = request
    try {
      if (!Number.isSafeInteger(id)) throw Error('Missing request ID')
      switch (tag) {
        case 'plan':
          archive.release()
          send({tag:'planned',id,...plan(wasm,request)})
          return
        case 'display':
          prompt?.display(request)
          return
        case 'copy':
          send({tag:'copied',id,ok:await copyCommand(request.text)})
          return
        case 'archive':
          archive.start(id,request.values)
          return
        case 'release':
          archive.release()
          return
        case 'download':
          archive.download(id,request.name)
          return
        default:
          throw Error('Unknown effect')
      }
    } catch (error) {
      send({tag:'failed',id,error:error instanceof RangeError ? `Browser demo limits are 1–${wasm.maxFiles()} files, 1–5 levels and 1–1024 KiB. Use the CLI for larger trees.` : error.message})
    }
  }
  app.ports.effect.subscribe(dispatch)
  window.addEventListener('pagehide', event => {
    if (event.persisted) return
    app.ports.effect.unsubscribe(dispatch)
    prompt?.dispose()
    archive.release()
  })
  try {
    const bytes = Uint8Array.from(atob(embedded('planner')), c => c.charCodeAt(0))
    wasm = (await WebAssembly.instantiate(bytes,{})).instance.exports
  } catch {
    send({tag:'offline'})
    return
  }
  try {
    prompt = await mountPrompt(byId('tty'), send)
  } catch {
    send({tag:'noTerminal'})
  }
  send({tag:'started',worker:typeof Worker === 'function'})
}

// Keep the initial example intact if the Elm bundle itself was blocked.
window.runtime = typeof Elm === 'undefined' ? Promise.resolve() : start()
