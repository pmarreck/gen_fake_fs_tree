// @big_o {"function":"fixture.generate","id":"parse","n":"output bytes","work":"decoded bytes","model":"O(n)"}
export function generate(wasm, seed, count, depth, kib) {
  const limits = [4294967295, wasm.maxFiles(), 5, 1024]
  if (![seed, count, depth, kib].every((v,i) =>
    Number.isInteger(v) && v >= (i ? 1 : 0) && v <= limits[i])) throw RangeError('Invalid limits')
  const length = wasm.plan(seed, count, depth, kib)
  if (!length) throw Error('Could not plan this tree')
  const bytes = new Uint8Array(wasm.memory.buffer, wasm.address(), length)
  const seen = new Set()
  const rows = []
  for (const line of new TextDecoder().decode(bytes).trimEnd().split('\n')) {
    const [size, original, type] = line.split('\t')
    let path = original
    if (seen.has(path)) {
      if (size === '0') continue
      // Match the CLI suffix for duplicate basenames.
      const dot = path.lastIndexOf('.')
      for (let i = 1; seen.has(path); i++) {
        path = original.slice(0,dot) + '_' + i + original.slice(dot)
      }
    }
    seen.add(path)
    rows.push({path, size:Number(size), type})
  }
  return rows
}

// @big_o {"function":"fixture.paths","id":"export","n":"path bytes","work":"bytes copied","model":"O(n)"}
export function paths(rows) {
  return rows.map(r=>r.path+'\n').join('')
}

// @big_o {"function":"fixture.tree","id":"render","n":"path bytes","work":"bytes and entries visited","model":"O(n)"}
// Parent directories precede children. Only names from the shipped dictionary
// and planner are accepted, including spaces and fixed separators.
export function tree(rows) {
  const children = new Map([['', []]])
  for (const {path, size} of rows) {
    const name = path.replace(/\/$/, '')
    const start = name.lastIndexOf('/') + 1
    const label = name.slice(start)
    if (!/^[a-zA-Z0-9][a-zA-Z0-9 ._-]*$/.test(label)) throw Error('Unexpected name')
    children.get(name.slice(0,start)).push({label, size, path})
    if (!size) children.set(path, [])
  }
  function branch(dir) {
    return '<ul>' + children.get(dir).map(({label, size, path}) =>
      size ? '<li><span class="file">'+label+' <small>'+size.toLocaleString('en-US')+' B</small></span></li>'
           : '<li><span class="folder">'+label+'/</span>'+branch(path)+'</li>'
    ).join('') + '</ul>'
  }
  return branch('')
}
