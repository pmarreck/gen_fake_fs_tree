import fs from 'node:fs'
import {execFileSync} from 'node:child_process'
import {generate, tree, paths} from './fixture.mjs'

const [, , binary, out] = process.argv
const read = path => fs.readFileSync(path, 'utf8')
const escape = s => s.replaceAll('&','&amp;').replaceAll('<','&lt;')
const markdown = input => execFileSync('pandoc', ['-f','gfm','-t','html5','--wrap=none'], {input,encoding:'utf8'})
const [intro, guide] = read('README.md').split('<!-- guide -->')
const [, lead, example, summary] = intro.split('\n\n')
const command = example.split('\n').slice(1,-1).join('\n')
const defaults = ['seed','max-files','max-depth','max-size'].map(key =>
  Number(command.match(new RegExp('--'+key+' ([0-9]+)'))[1]))
const wasm = fs.readFileSync(binary)
const kernel = new WebAssembly.Instance(new WebAssembly.Module(wasm)).exports
const rows = generate(kernel,...defaults)
if (!guide.includes(paths(rows))) throw Error('README fixture and planner disagree')
const {revision, count} = process.env
const build = revision === 'unversioned' || !Number(count) ? 'Local build' : 'r'+count+'-'+revision.slice(0,6)
const json = obj => JSON.stringify(obj).replaceAll('<','\\u003c')
const base = 'https://pmarreck.github.io/gen_fake_fs_tree/'
const parts = {
  BASE:base, BUILD:build, FLAGS:json({settings:defaults,rows,summary:summary.split('\n').slice(1,-1).join('\n')}),
  META:json({schema:1,kind:'guide',title:'gen-fake-tree',revision,build,language:'en',sources:['README.md']}),
  LEAD:markdown(lead), COMMAND:escape(command), SUMMARY:markdown(summary), GUIDE:markdown(guide),
  TREE:tree(rows), WASM:wasm.toString('base64'), FILES:String(kernel.maxFiles()),
  ARCHIVE:fs.readFileSync('archive/z7z.wasm').toString('base64'),
  JXL:fs.readFileSync('jxl/codec/enc/jxl_enc.wasm').toString('base64'),
  // Classic workers also work on file: URLs. Keep the JXL module self-contained
  // and import it only for trees with JPEG XL entries.
  WORKER:"const encoderURL = 'data:text/javascript;base64,"+
    fs.readFileSync('jxl/codec/enc/jxl_enc.js').toString('base64')+"'\n"+
    ['web/fixture.mjs','web/worker.mjs'].map(read).join('\n').replace(/^export /gm,''),
  GHOSTTY:read('package/dist/ghostty-web.umd.cjs'),
  LICENSE:escape(Object.entries({
    'ghostty-web':'package/LICENSE', Ghostty:'web/Ghostty-LICENSE', Zig:'web/Zig-LICENSE',
    'Elm packages':'elm-licenses', 'Terminal adapter':'renderer-license',
    z7z:'archive/z7z-LICENSE', bzip2z:'archive/bzip2z-LICENSE',
    '@jsquash/jxl':'jxl/LICENSE', libjxl:'libjxl-LICENSE'
  }).map(([name,path])=>name+'\n'+read(path)).join('\n')),
  ELM:read('elm.js'),
  ADAPTER:read('ghostty.mjs').replace(/^export /gm,''),
  SCRIPT:[generate.toString(), ...['terminal','download','demo'].map(name=>read('web/'+name+'.mjs'))].join('\n'),
  CSS:read('web/style.css')
}
for (const key of ['WORKER','ELM','SCRIPT','GHOSTTY','ADAPTER']) {
  if (/<\/script/i.test(parts[key])) throw Error('Unsafe inline script in '+key)
}
const page = read('web/page.html').replace(/@@([A-Z]+)@@/g, (_,key) => {
  if (!Object.hasOwn(parts,key)) throw Error('Unknown field '+key)
  return parts[key]
})
for (const file of ['README.html','index.html']) fs.writeFileSync(out+'/'+file,page)
