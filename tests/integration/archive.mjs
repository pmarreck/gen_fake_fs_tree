import {Script} from 'node:vm'
import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import {mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'

const html = readFileSync(process.argv[2]+'/README.html','utf8')
assert.match(html.match(/<button[^>]*id="archive"[^>]*>[^<]+/)?.[0] ?? '', /Save .7z/, 'Preview must offer Save .7z')
function embedded(id) {
  const value = html.match(new RegExp('<script [^>]*id="'+id+'"[^>]*>([\\s\\S]*?)</script>'))?.[1]
  assert.ok(value, 'Missing '+id)
  return value
}
const planner = embedded('planner')
const z7z = embedded('z7z')
const jxl = embedded('jxl')
assert.deepEqual(WebAssembly.Module.imports(new WebAssembly.Module(Buffer.from(z7z,'base64'))), [])
// file: pages need a classic worker. Reject accidental module syntax.
new Script(embedded('worker'))
const {pack} = await import('data:text/javascript;base64,'+
  Buffer.from(embedded('worker')+'\nexport {pack}').toString('base64'))
const archive = values => pack({values, planner, z7z, jxl})
const dir = mkdtempSync(tmpdir()+'/archive-check-')
const run = (cmd, args, input) => execFileSync(cmd, args, {cwd:dir, input, stdio:'pipe', maxBuffer:4*1024*1024})
const command = process.cwd()+'/gen-fake-tree'
try {
  const cases = [
    [2159,4,2,64], [27,4,2,64], [714,4,2,64], [42,4,2,64], [7,4,2,64],
    [0,1,1,1], [920,1,2,1024], [4294967295,32,5,1024], [22,100,5,1024]
  ]
  for (const values of cases) {
    const [seed, count, depth, kib] = values
    const bytes = await archive(values)
    assert.ok(bytes.length>32)
    if (seed === 2159) {
      assert.deepEqual(bytes, await archive(values))
      assert.ok(bytes.length<12351)
    }
    const file = seed+'.7z'
    writeFileSync(dir+'/'+file,bytes)
    assert.match(run('7zz',['l','-slt',file]).toString(), /Method = LZMA2/)
    run('7zz',['t',file])
    run('7zz',['x','-o'+seed,file])
    const base = dir+'/'+seed+'/fixture/'
    const manifestName = '.gen-fake-tree-manifest.json'
    const manifest = JSON.parse(readFileSync(base+manifestName))
    assert.equal(manifest.seed, String(seed))
    assert.equal(manifest.file_count,manifest.files.length)
    assert.equal(manifest.total_bytes,manifest.files.reduce((sum,f)=>sum+f.size,0))
    for (const entry of manifest.files) {
      const data = readFileSync(base+entry.path)
      assert.equal(data.length,entry.size)
      assert.ok(data.length)
      assert.equal(run('xxhsum',['-H64'],data).toString().split(' ')[0],entry.xxh64)
    }
    if (seed === 920) assert.equal(manifest.total_bytes, 1024*1024)
    if (seed === 4294967295) assert.equal(manifest.file_count, 32)
    if (seed === 22) {
      assert.equal(manifest.file_count,100)
      assert.equal(readdirSync(base,{recursive:true,withFileTypes:true}).filter(entry=>entry.isDirectory()).length,15)
    }
    const ref = dir+'/native-'+seed+'/'
    run(command,['--path',ref,'--seed',seed,'--max-files',count,'--max-depth',depth,'--max-size',kib+'K'])
    const list = path=>readdirSync(path,{recursive:true}).sort()
    assert.deepEqual(list(base),list(ref))
    const native = JSON.parse(readFileSync(ref+manifestName))
    assert.deepEqual(manifest.files.map(f=>[f.path,f.type]),native.files.map(f=>[f.path,f.type]))
    for (const entry of manifest.files) {
      function content(path) {
        const name = path+entry.path
        if (entry.type!=='image') return readFileSync(name)
        if (name.endsWith('.jxl')) {
          const ppm = name+'.ppm'
          run('djxl',[name,ppm,'--quiet'])
          return readFileSync(ppm)
        }
        return run('ffmpeg',['-v','error','-i',name,'-f','rawvideo','-pix_fmt','rgb24','-'])
      }
      assert.ok(content(base).equals(content(ref)), 'CLI content mismatch '+entry.path)
    }
    if (!manifest.files.some(f=>f.type==='image')) {
      assert.deepEqual(manifest,native)
    }
  }
  await assert.rejects(archive([1,101,1,1]), /Invalid limits/)
  const larger=dir+'/cli-101/'
  run(command,['--path',larger,'--seed',22,'--max-files',101,'--max-depth',5,'--max-size','1024K'])
  assert.equal(JSON.parse(readFileSync(larger+'.gen-fake-tree-manifest.json')).file_count,101)
} finally {
  rmSync(dir,{recursive:true})
}
console.log('Independent 7z extraction, LZMA2, CLI contents, pixels, checksums and bounds passed')
