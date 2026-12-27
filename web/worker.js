// Bundled after the MoonBit engine inside a dedicated, offline worker.
function decode(raw) {
  const data = JSON.parse(raw)
  if (data.error) throw Error(data.error)
  return data
}

async function load(file, index, progress) {
  try {
    if (/\.xlsx$/i.test(file.name)) {
      if (!file.size || file.size > 16777216) throw Error('工作簿为空或超过 16 MiB')
      return decode(self.engine.load(index, new Uint8Array(await file.arrayBuffer()), '', file.name, progress))
    }
    if (!/\.csv$/i.test(file.name)) throw Error('仅支持 .xlsx 和 .csv')
    const bytes = await file.arrayBuffer()
    let text
    try { text = new TextDecoder('utf-8', {fatal:true}).decode(bytes) }
    catch { throw Error('不是有效的 UTF-8 文件。') }
    return decode(self.engine.load(index, new Uint8Array(), text, index ? '当前表' : '历史表', progress))
  } catch (error) {
    throw Error(file.name + '：' + error.message)
  }
}

const stages = [
  '读取历史标价','读取当前标价','按主键匹配商品','核对金额及出现次数',
  '检查价格归属与排序','核对其他字段','匹配错位金额','汇总复核结果'
]
let reviewSummary
async function handle({id, op, meta, format, files, sheets, key, price, selected, all, kind, start, count, query='', rule=''}) {
  function progress(label,value) {
    self.postMessage({id,progress:{label,value}})
  }
  // Each file accounts for half of this step. Rows/fields report their
  // actual position in the decoded source, regardless of sparse row numbers.
  function part(i,label) {
    const update = percent => progress(label,50*i + Math.floor(percent/2))
    update(0)
    return update
  }
  if (['load','choose','analyze'].includes(op)) reviewSummary = null
  switch (op) {
    case 'load': return [
      await load(files[0],0,part(0,'读取历史表')),
      await load(files[1],1,part(1,'读取当前表'))
    ]
    case 'choose': return sheets.map((name,i) => decode(self.engine.choose(i,name,
      part(i,i ? '解析当前表' : '解析历史表'))))
    case 'analyze': {
      const result = decode(self.engine.analyze(key,price,
        step => progress(stages[step],Math.floor(100*step/stages.length))))
      result.fields = decode(self.engine.filterRows('fields','',''))
      reviewSummary = result
      return result
    }
    case 'filter': return decode(self.engine.filterRows(kind,query,rule))
    case 'range': return decode(self.engine.range(kind,start,count))
    case 'report': return reportBlob(reviewSummary,meta,format,progress)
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
