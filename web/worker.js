// Bundled after the MoonBit engine inside a dedicated, offline worker.
function decode(raw) {
  const data = JSON.parse(raw)
  if (data.error) throw Error(data.error)
  return data
}

async function load(file, index) {
  try {
    if (/\.xlsx$/i.test(file.name)) {
      if (!file.size || file.size > 16777216) throw Error('工作簿为空或超过 16 MiB')
      return decode(self.engine.load(index, new Uint8Array(await file.arrayBuffer()), '', file.name))
    }
    if (!/\.csv$/i.test(file.name)) throw Error('仅支持 .xlsx 和 .csv')
    const bytes = await file.arrayBuffer()
    let text
    try { text = new TextDecoder('utf-8', {fatal:true}).decode(bytes) }
    catch { throw Error('不是有效的 UTF-8 文件。') }
    return decode(self.engine.load(index, new Uint8Array(), text, index ? '当前表' : '历史表'))
  } catch (error) {
    throw Error(file.name + '：' + error.message)
  }
}

async function handle({op, files, sheets, key, price, selected, all, kind, start, count}) {
  switch (op) {
    case 'load': return [await load(files[0],0), await load(files[1],1)]
    case 'choose': return sheets.map((name,i) => decode(self.engine.choose(i,name)))
    case 'analyze': return decode(self.engine.analyze(key,price))
    case 'range': return decode(self.engine.range(kind,start,count))
    case 'save': {
      const copy = decode(self.engine.save(selected,!!all))
      if (copy.xlsx) {
        const data = Uint8Array.from(atob(copy.xlsx), c => c.charCodeAt(0))
        return new Blob([data],{type:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'})
      }
      return new Blob(['\uFEFF',copy.csv],{type:'text/csv;charset=utf-8'})
    }
    default: throw Error('未知的复核操作')
  }
}

self.onmessage = async ({data}) => {
  try { self.postMessage({id:data.id, value:await handle(data)}) }
  catch (error) { self.postMessage({id:data.id,error:error.message}) }
}
