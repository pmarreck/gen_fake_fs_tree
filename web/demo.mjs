const byId = id => document.getElementById(id)
const form = document.querySelector('form')
const command = byId('cmd')
const original = command.textContent
const statusLine = byId('status')
const inputs = [...form.querySelectorAll('input')]
let promptTree = () => {}

async function start() {
  const bytes = Uint8Array.from(atob(byId('planner').textContent), c=>c.charCodeAt(0))
  const {instance} = await WebAssembly.instantiate(bytes, {})
  const setArchive = archiveControl(byId('archive'), byId('progress'))
  // @big_o {"function":"demo.show","id":"preview","n":"planned path bytes","work":"bytes rendered","model":"O(n)"}
  function show(values) {
    let rows
    try {
      rows = generate(instance.exports, ...values)
    } catch {
      promptTree('Check limits above')
      statusLine.textContent = 'Use seed 0–4294967295, files 1–32, depth 1–5 and KiB 1–1024.'
      return
    }
    setArchive(values)
    const files = rows.filter(r=>r.size)
    const total = files.reduce((sum,r)=>sum+r.size,0)
    const [seed,count,depth,budget] = values
    inputs.forEach((field,i)=>field.value=values[i])
    byId('tree').innerHTML = tree(rows)
    document.querySelector('output').textContent = files.length+' file'+(files.length===1?'':'s')+' · '+(rows.length-files.length)+' dirs'
    byId('total').textContent = total.toLocaleString('en-US')+' B planned'
    byId('download').href = 'data:text/plain;charset=utf-8,'+encodeURIComponent(paths(rows))
    byId('download').hidden = false
    command.textContent = original.replace(/(--[a-z-]+ )\d+/g, (_,option)=>
      option+({'--seed ':seed,'--max-files ':count,'--max-depth ':depth,'--max-size ':budget})[option])
    byId('summary').hidden = !values.every((v,i)=>v===defaults[i])
    byId('copy').textContent = 'Copy command'
    statusLine.textContent = window.Worker
      ? 'Save .7z generates the files and compresses them in this tab.'
      : 'Archive download requires web workers. You can still save paths.'
    promptTree('Seed '+seed+' · '+files.length+' files')
  }
  show(defaults)
  form.hidden = false
  form.onsubmit = event => {
    event.preventDefault()
    show(inputs.map(input=>input.valueAsNumber))
  }
  byId('reset').hidden = false
  byId('reset').onclick = () => show(defaults)
  byId('copy').hidden = false
  byId('copy').onclick = async () => {
    try {
      await navigator.clipboard.writeText(command.textContent)
      byId('copy').textContent = 'Copied'
    } catch {
      const range = document.createRange()
      range.selectNodeContents(command)
      getSelection().removeAllRanges()
      getSelection().addRange(range)
      byId('copy').textContent = 'Selected for copying'
    }
  }
  byId('state').textContent = 'Local WASM'
  try {
    promptTree = await mountPrompt(byId('tty'), show)
    promptTree('Try 27 4 2 64')
  } catch {
    byId('console').hidden = true
    statusLine.textContent = 'Terminal unavailable. Use the fields to plan a tree in memory.'
  }
}
window.runtime = start().catch(() => {
  statusLine.textContent = 'WebAssembly unavailable. Use the example command below.'
})
