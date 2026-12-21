// Elm owns the input, history and command. The shared adapter measures
// the terminal, follows the insertion point and paints its visible rows.
async function mountPrompt(host, send) {
  await GhosttyWeb.init()
  const rows = 5
  const term = new GhosttyWeb.Terminal({
    rows, cols:28, fontSize:15, fontFamily:ghosttyFont,
    theme:{background:'#193549', foreground:'#fff', yellow:'#ffc600', cursor:'#ffc600', cursorAccent:'#193549'}
  })
  const adapter = openGhostty(term,host,{
    rows, minCols:20, autoFocus:true,
    label:'Tree prompt. Enter seed, files, depth and KiB or type help.',
    onData:chunk=>send({tag:'keys',chunk}),
    onPaste:chunk=>send({tag:'paste',chunk}),
    onFit:columns=>send({tag:'columns',columns})
  })
  function display({message,prefix,line,cursor,cols,row,column}) {
    if (typeof prefix!=='string' || prefix.length>19 || typeof line!=='string' || line.length>192 ||
        ![cols,row,column].every(Number.isInteger) || cols<20 || cols>256 || row<0 || column<0 ||
        column>=cols || row*cols+column!==prefix.length+cursor || typeof message!=='string') {
      throw Error('Invalid terminal frame')
    }
    adapter.paint({prefix,text:line,cursor,output:[message.slice(0,cols-1)]})
  }
  return {display,dispose:adapter.dispose}
}
