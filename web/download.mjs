// The worker and object URL belong to a single Elm request. Decisions about
// cancellation, retry and downloading the finished archive stay in Elm.
function archiveDevice(send, embedded) {
  let active, file, owner
  function release() {
    active?.terminate()
    active = null
    if (file) URL.revokeObjectURL(file)
    file = null
    owner = null
  }
  function start(id, values) {
    release()
    if (!Array.isArray(values) || values.length !== 4 || !values.every(Number.isInteger)) throw Error('Invalid archive request')
    owner = id
    const source = new Blob([embedded('worker')], {type:'text/javascript'})
    const url = URL.createObjectURL(source)
    try {
      const worker = active = new Worker(url)
      function fail(event) {
        event?.preventDefault()
        if (active !== worker) return
        release()
        send({tag:'failed',id,error:'Archive generation failed'})
      }
      worker.onerror = worker.onmessageerror = fail
      worker.onmessage = ({data}) => {
        if (active !== worker) return
        if (!(data?.bytes instanceof Uint8Array) || !data.bytes.length) return fail()
        try {
          const blob = new Blob([data.bytes],{type:'application/x-7z-compressed'})
          file = URL.createObjectURL(blob)
          worker.terminate()
          active = null
          send({tag:'archived',id,url:file,bytes:blob.size})
        } catch {
          fail()
        }
      }
      worker.postMessage({values,planner:embedded('planner'),z7z:embedded('z7z'),jxl:embedded('jxl')})
    } catch (error) {
      release()
      throw error
    } finally {
      URL.revokeObjectURL(url)
    }
  }
  function download(id, name) {
    if (owner !== id || !file || !/^fixture-[0-9]+\.7z$/.test(name)) return
    const link = document.createElement('a')
    link.href = file
    link.download = name
    link.click()
  }
  return {release,start,download}
}
