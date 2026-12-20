// The build places fixture.mjs and the single-threaded JPEG XL module in
// this worker. Input consists of the active settings and embedded kernels.
const utf8 = new TextEncoder()
const decode = text => Uint8Array.from(atob(text), c=>c.charCodeAt(0))

// @big_o {"function":"worker.pngChunk","id":"crc","n":"chunk bytes","work":"crc steps","model":"O(n)"}
function pngChunk(name, data) {
  const bytes = new Uint8Array(12 + data.length)
  const view = new DataView(bytes.buffer)
  view.setUint32(0, data.length)
  bytes.set(utf8.encode(name), 4)
  bytes.set(data, 8)
  let crc = -1
  for (const b of bytes.subarray(4,-4)) {
    crc ^= b
    for (let i=0; i<8; i++) crc = crc>>>1 ^ (crc & 1 ? 0xedb88320 : 0)
  }
  view.setUint32(8 + data.length, ~crc)
  return bytes
}

// @big_o {"function":"worker.png","id":"rgb","n":"pixels","work":"scanline bytes","model":"O(n)"}
async function png(rgb, width, height) {
  const header = new Uint8Array(13)
  const view = new DataView(header.buffer)
  view.setUint32(0,width)
  view.setUint32(4,height)
  header.set([8,2],8)
  // Filter zero preserves the RGB samples without color conversion.
  const stride = width*3
  const lines = new Uint8Array((stride+1)*height)
  for (let y=0; y<height; y++) lines.set(rgb.subarray(y*stride,(y+1)*stride), y*(stride+1)+1)
  const compressed = new Blob([lines]).stream().pipeThrough(new CompressionStream('deflate'))
  const data = new Uint8Array(await new Response(compressed).arrayBuffer())
  const file = new Blob([new Uint8Array([137,80,78,71,13,10,26,10]),
    pngChunk('IHDR', header), pngChunk('IDAT', data), pngChunk('IEND', new Uint8Array())])
  return new Uint8Array(await file.arrayBuffer())
}

// @big_o {"function":"worker.jpegXL","id":"lossless","n":"pixels","work":"RGBA samples submitted","model":"O(n)"}
function jpegXL(codec, rgb, width, height) {
  const rgba = new Uint8ClampedArray(width*height*4)
  for (let i=0,j=0; i<rgb.length; i+=3,j+=4) {
    rgba[j]=rgb[i]
    rgba[j+1]=rgb[i+1]
    rgba[j+2]=rgb[i+2]
    rgba[j+3]=255
  }
  const encoded = codec.encode(rgba, width, height, {
    effort:3, lossless:true, quality:100, progressive:false, epf:-1,
    lossyPalette:false, decodingSpeedTier:0, photonNoiseIso:0, lossyModular:false
  })
  if (!encoded?.length) throw Error('JPEG XL encoding failed')
  return encoded
}

// @big_o {"function":"worker.add","id":"transfer","n":"name and file bytes","work":"bytes copied","model":"O(n)"}
function add(z, path, data = new Uint8Array()) {
  const name = utf8.encode(path)
  const offset = z.reserve(name.length + data.length)
  if (!offset) throw Error('Archive input exceeded its limit')
  const memory = new Uint8Array(z.memory.buffer)
  memory.set(name,offset)
  memory.set(data,offset + name.length)
  return BigInt.asUintN(64,z.add(name.length,data.length)).toString(16).padStart(16,'0')
}

// @big_o {"function":"worker.pack","id":"tree","n":"planned bytes","work":"payload bytes processed","model":"O(n)"}
export async function pack({values,planner,z7z,jxl}) {
  const p = (await WebAssembly.instantiate(decode(planner))).instance.exports
  const rows = generate(p, ...values)
  const z = (await WebAssembly.instantiate(decode(z7z))).instance.exports
  let codec
  const files = []
  let total_bytes = 0
  add(z,'fixture')
  for (const {path,size,type} of rows) {
    if (!size) {
      add(z,'fixture/'+path.slice(0,-1))
      continue
    }
    const length = p.nextFile()
    if (!length) throw Error('File generation failed')
    let data = new Uint8Array(p.memory.buffer,p.dataAddress(),length)
    if (type === 'image') {
      const width = p.imageWidth(), height = p.imageHeight()
      if (path.endsWith('.png')) data = await png(data,width,height)
      else {
        codec ??= await (await import(encoderURL)).default({wasmBinary:decode(jxl), locateFile:path=>path})
        data = jpegXL(codec,data,width,height)
      }
    }
    const xxh64 = add(z,'fixture/'+path,data)
    total_bytes += data.length
    files.push({path,type,size:data.length,xxh64})
  }
  const manifest = {seed:String(values[0]),file_count:files.length,total_bytes,files}
  add(z,'fixture/.gen-fake-tree-manifest.json',utf8.encode(JSON.stringify(manifest,null,'\t')+'\n'))
  const size = z.compress()
  if (!size) throw Error('Compression failed')
  return new Uint8Array(z.memory.buffer,z.address(),size).slice()
}

if (typeof self !== 'undefined') self.onmessage = async ({data}) => {
  try {
    const bytes = await pack(data)
    self.postMessage({bytes},[bytes.buffer])
  } catch (error) {
    self.postMessage({error:error.message})
  }
}
