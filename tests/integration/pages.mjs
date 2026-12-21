import assert from 'node:assert/strict'
import {readFileSync, existsSync, mkdtempSync, readdirSync, rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {execFileSync} from 'node:child_process'

const page = process.argv[2] + '/README.html'
assert.ok(existsSync(page), 'Pages build must supply README.html')
const html = readFileSync(page, 'utf8')
assert.equal(html, readFileSync(process.argv[2] + '/index.html', 'utf8'))
assert.match(html, /Done: 4 files, 12\.1K total/)
assert.match(html, /pah\/mashed\/hoaxing_saddens gondola\.log/)
assert.match(html, /Copyright \(c\) 2025 Coder/)
assert.ok(html.includes('LineEditor v1 (xattr_stream e847b1792e4ebeab56bbdd3c4432c43632c28b23)\nMIT License\n\nCopyright (c) 2025 Peter Marreck'))
assert.ok(html.includes('Ghostty renderer v1 (xattr_stream 9bc6368c499c60d5c1f307ad6afacb800ba555a2)\nMIT License\n\nCopyright (c) 2025 Peter Marreck'))
assert.doesNotMatch(html, /@@[A-Z]+@@|\/nix\/store\/|\/home\/|localStorage|sessionStorage/)
const bytes = Buffer.from(html.match(/id="planner"[^>]*>([A-Za-z0-9+/=]+)</)[1], 'base64')
const mod = new WebAssembly.Module(bytes)
assert.deepEqual(WebAssembly.Module.imports(mod), [])
const wasm = new WebAssembly.Instance(mod).exports
const {generate, paths, tree} = await import('../../web/fixture.mjs')
const memory = wasm.memory.buffer
assert.equal(wasm.maxFiles(),100)
assert.equal(generate(wasm,22,33,5,1024).filter(row=>row.size).length,33)
for (const args of [[1,0,2,64],[1,101,2,64],[1,1,0,1],[1,1,6,64],[1,1,2,0],[1,1,2,1025]]) {
  assert.equal(wasm.plan(...args), 0)
}
for (const [token,expected] of [['bad!',-1],['0x269',617],['4294967295',4294967295],['4294967296',-1]]) {
  new Uint8Array(memory,wasm.address(),token.length).set(Buffer.from(token))
  assert.equal(wasm.parseSeed(token.length),BigInt(expected))
}
for (const args of [[2159,4,2,64],[27,4,2,64],[714,2,2,1],[0,1,1,1],[4294967295,1,5,1024],[617,9,3,123]]) {
  const [seed, count, depth, kib] = args
  const rows = generate(wasm, ...args)
  const fixture = paths(rows)
  const dir = mkdtempSync(tmpdir() + '/tree-guide-')
  try {
    if (seed === 617) {
      assert.throws(()=>execFileSync('./gen-fake-tree',['--path',dir,'--seed','bad!'],{stdio:'pipe'}),
        error=>error.status===1 && /invalid seed/.test(error.stderr.toString()))
      assert.deepEqual(readdirSync(dir),[])
    }
    const output = execFileSync('./gen-fake-tree', ['--path', dir, '--seed', seed===617?'0x269':seed,
      '--max-files', count, '--max-depth', depth, '--max-size', kib+'K'], {stdio:'pipe'})
    assert.equal(output.length, 0)
    const manifest = JSON.parse(readFileSync(dir+'/.gen-fake-tree-manifest.json'))
    const actual = readdirSync(dir, {recursive:true, withFileTypes:true})
      .filter(e => e.name !== '.gen-fake-tree-manifest.json')
      .map(e => (e.parentPath.slice(dir.length)+'/'+e.name).slice(1)+(e.isDirectory()?'/':''))
    assert.deepEqual(fixture.trimEnd().split('\n').sort(), actual.sort())
    assert.deepEqual(rows.filter(r=>r.size).map(r=>r.path), manifest.files.map(f=>f.path))
    if (seed === 2159) {
      assert.equal(manifest.total_bytes, 12351)
      assert.deepEqual(rows.filter(r=>r.size).map(r=>r.size), manifest.files.map(f=>f.size))
      assert.ok(html.includes(tree(rows)))
      assert.ok(html.includes(fixture.trimEnd()))
    }
  } finally {
    rmSync(dir, {recursive:true})
  }
  assert.deepEqual(generate(wasm, ...args), rows)
  assert.equal(wasm.memory.buffer, memory)
}
console.log('Bundled planner matches native fixtures, bounds and reset')
