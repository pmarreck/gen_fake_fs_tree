// Save the displayed plan, even if the fields contain unsubmitted edits.
// A replacement plan or Reset releases the old archive and cancels its worker.
function archiveControl(button, progress) {
  let active, link, settings
  const label = button.textContent
  function stop() {
    active?.terminate()
    active = null
    button.textContent = label
  }
  function fail() {
    stop()
    progress.textContent = 'Could not build the archive. Save paths or try a smaller tree.'
  }
  button.onclick = () => {
    if (active) {
      stop()
      progress.textContent = 'Compression canceled.'
      return
    }
    if (link) {
      link.click()
      return
    }
    progress.textContent = 'Generating files and compressing with z7z…'
    button.textContent = 'Cancel'
    const source = new Blob([byId('worker').textContent],{type:'text/javascript'})
    const url = URL.createObjectURL(source)
    try {
      const worker = active = new Worker(url)
      worker.onerror = worker.onmessageerror = () => {
        if (active === worker) fail()
      }
      worker.onmessage = ({data}) => {
        if (active !== worker) return
        if (!data.bytes?.length) return fail()
        stop()
        const file = new Blob([data.bytes],{type:'application/x-7z-compressed'})
        link = document.createElement('a')
        link.href = URL.createObjectURL(file)
        link.download = 'fixture-'+settings[0]+'.7z'
        link.textContent = link.download
        progress.replaceChildren(link,' · '+file.size.toLocaleString('en-US')+' B compressed')
        link.click()
      }
      worker.postMessage({values:settings, planner:byId('planner').textContent,
        z7z:byId('z7z').textContent, jxl:byId('jxl').textContent})
    } catch {
      fail()
    } finally {
      URL.revokeObjectURL(url)
    }
  }
  return values => {
    stop()
    if (link) URL.revokeObjectURL(link.href)
    link = null
    progress.textContent = ''
    settings = values
    button.hidden = !window.Worker
  }
}
