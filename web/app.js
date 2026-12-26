'use strict'
const $ = id => document.getElementById(id)
let before = '', after = '', result, showOther = false, visible = 50, revision = 0
const verdicts = {
  unchanged: '商品与价格仍然对应',
  values_changed: '价格有变化，单靠排序无法解释',
  permutation: '价格归属发生变化，请复核',
  sorted_permutation: '疑似单列排序，请复核价格归属'
}
function decode(raw) {
  const data = JSON.parse(raw)
  if (data.error) throw Error(data.error)
  return data
}
function reset(message, error = false) {
  for (const id of ['historical','tracks','present','flowHint','ambiguous']) $(id).replaceChildren()
  $('rows').replaceChildren()
  $('cols').replaceChildren()
  $('pick').replaceChildren()
  $('review').close()
  $('foot').textContent = ''
  result = null
  $('report').hidden = true
  $('empty').hidden = false
  $('empty').textContent = message
  $('empty').className = error ? 'error' : ''
}
function renderRows() {
  const items = showOther ? result.other : result.changes
  const header = document.createElement('tr')
  for (const title of [$('key').value, showOther ? '字段' : '记录号（旧 → 新）', '历史值', '当前值']) {
    const cell = document.createElement('th')
    cell.textContent = title
    header.append(cell)
  }
  $('cols').replaceChildren(header)
  $('rows').replaceChildren()
  for (const item of items.slice(0, visible)) {
    const row = $('rows').insertRow()
    const location = showOther ? item.field : item.old_record + ' → ' + item.new_record
    for (const value of [item.sku,location,item.old_value,item.new_value]) {
      row.insertCell().textContent = value === '' ? '（空）' : value
    }
  }
  const total = showOther ? result.other_count : result.change_count
  const note = total ? '已显示 ' + Math.min(visible,items.length) + ' / ' + total + ' 项' : '没有这类变化'
  $('foot').textContent = note + (total > items.length ? ' · 最多展示 10000 项' : '') +
    (result.skipped_count ? ' · 未比较：' + result.skipped.join('、') : '')
  $('more').hidden = visible >= items.length
}
function run() {
  try {
    result = decode(SheetGuard.compare(before,after,$('key').value,$('price').value))
    $('report').hidden = false
    $('empty').hidden = true
    $('tag').textContent = ($('demo').value ? '合成样例' : '本地文件') + '  /  复核结果'
    $('banner').dataset.status = result.status
    $('verdict').textContent = verdicts[result.status]
    $('reason').textContent = '价格及出现次数' + (result.same_multiset ? '一致' : '不同') +
      '，当前价格列为' + result.order + '。' + (result.status === 'sorted_permutation' ? '请与调价记录核对，确认是否有意调整。' : '')
    if (result.interval) {
      const area = result.interval
      $('verdict').textContent = '疑似局部' + area.order + '，请复核价格归属'
      $('reason').textContent += ' 最小候选范围为记录 ' + area.first_record + '–' + area.last_record + '（表头为 1）。'
    }
    $('preview').hidden = !result.same_multiset || !result.change_count || result.change_count > result.changes.length
    $('total').textContent = result.total
    $('count').textContent = result.change_count
    $('edits').textContent = result.other_count
    flowPage = 0
    $('flow').hidden = !result.link_count && !result.ambiguous_count
    view(!$('flow').hidden ? 'flow' : !result.change_count && result.other_count ? 'others' : 'prices')
  } catch (e) { reset(e.message, true) }
}
function clearFields() {
  $('key').replaceChildren()
  $('price').replaceChildren()
  $('run').disabled = true
  before = after = ''
}
function prepare(a,b) {
  clearFields()
  const old = decode(SheetGuard.headers(a,'历史表'))
  const current = new Set(decode(SheetGuard.headers(b,'当前表')))
  const names = old.filter(x => current.has(x))
  if (names.length < 2) throw Error('两表至少需要两个同名字段作为主键与价格列。')
  for (const id of ['key','price']) {
    for (const name of names) $(id).add(new Option(name,name))
  }
  $('key').value = names.includes('SKU') ? 'SKU' : names[0]
  $('price').value = names.find(n => n !== $('key').value && /价格|单价|标价|price/i.test(n)) || names.find(n => n !== $('key').value)
  before = a
  after = b
  $('run').disabled = false
  reset('请确认主键与价格列后开始复核。')
}
const fileIds = ['old','current']
let sources = []
function unloadBooks() {
  sources = []
  for (const id of fileIds) {
    $(id+'SheetBox').hidden = true
    $(id+'Sheet').replaceChildren()
  }
}
async function read(file) {
  if (/\.xlsx$/i.test(file.name)) {
    if (file.size > 16777216) throw Error(file.name + ' 超过 16 MiB')
    const bytes = new Uint8Array(await file.arrayBuffer())
    try { return {bytes, names:decode(SheetGuard.workbook(bytes,''))} }
    catch (e) { throw Error(file.name + '：' + e.message) }
  }
  if (!/\.csv$/i.test(file.name)) throw Error('仅支持 .xlsx 和 .csv')
  const bytes = await file.arrayBuffer()
  try { return {text:new TextDecoder('utf-8',{fatal:true}).decode(bytes)} }
  catch { throw Error(file.name + ' 不是有效的 UTF-8 文件。') }
}
function sheetText(source, i) {
  if (!source.bytes) return source.text
  const name = $(fileIds[i]+'Sheet').value
  const {header,rows} = decode(SheetGuard.workbook(source.bytes,name))
  // Serialize values in memory for the existing browser bridge. No files are written.
  return [header,...rows].map(row => row.map(cell => '"' + cell.replaceAll('"','""') + '"').join(',')).join('\n')
}
function chooseSheets() {
  clearFields()
  try { prepare(...sources.map(sheetText)) }
  catch (e) { reset(e.message,true) }
}
$('oldSheet').onchange = $('currentSheet').onchange = chooseSheets
async function loadLocal() {
  const version = ++revision
  unloadBooks()
  $('demo').value = ''
  clearFields()
  const files = ['old','current'].map(id => {
    const file = $(id).files[0]
    $(id+'Name').textContent = file?.name || '选择 XLSX 或 CSV'
    return file
  })
  if (!files.every(Boolean)) return reset('请选择两份文件，或加载样例。')
  reset('正在读取文件…')
  try {
    const data = await Promise.all(files.map(read))
    if (version !== revision) return
    useSources(data)
  } catch (e) { if (version === revision) reset(e.message,true) }
}
function useSources(data) {
  sources = data
  sources.forEach((source,i) => {
    if (!source.names) return
    const id = fileIds[i]
    $(id+'SheetBox').hidden = false
    for (const name of source.names) $(id+'Sheet').add(new Option(name,name))
  })
  chooseSheets()
}
function demo() {
  revision++
  unloadBooks()
  $('old').value = $('current').value = ''
  const id = $('demo').value
  if (!id) return loadLocal()
  if (id === 'xlsx') {
    $('oldName').textContent = 'baseline.xlsx'
    $('currentName').textContent = 'suspect.xlsx'
    useSources(samples.xlsx.map(encoded => {
      const bytes = Uint8Array.from(atob(encoded), c => c.charCodeAt(0))
      return {bytes, names:decode(SheetGuard.workbook(bytes,''))}
    }))
    if (!$('run').disabled) run()
    return
  }
  const baseline = id === 'duplicate-price-after' ? 'duplicate-price-before' : 'baseline'
  $('oldName').textContent = baseline + '.csv'
  $('currentName').textContent = id + '.csv'
  prepare(samples[baseline],samples[id])
  run()
}
$('old').onchange = $('current').onchange = loadLocal
$('key').onchange = $('price').onchange = () => reset('列名已更新，请重新复核。')
$('clear').onclick = () => { $('demo').value = ''; demo() }
$('run').onclick = run
$('demo').onchange = demo
$('flow').onclick = () => view('flow')
$('back').onclick = () => { flowPage--; drawFlow() }
$('next').onclick = () => { flowPage++; drawFlow() }
$('prices').onclick = () => view('prices')
$('others').onclick = () => view('others')
$('more').onclick = () => { visible += 50; renderRows() }
$('demo').value = 'suspect'
demo()

const selected = new Set()
function updateSelection() {
  const complete = selected.size === result.change_count
  $('save').disabled = !selected.size
  $('all').checked = complete
  $('all').indeterminate = selected.size > 0 && !complete
  $('warning').textContent = !selected.size ? '尚未选择商品。' :
    '将恢复 ' + selected.size + ' 项。' + (complete ? '请确认基准价格仍然有效。' : '部分恢复可能改变价格总和与出现次数，请逐项复核。')
}
$('preview').onclick = () => {
  selected.clear()
  $('save').textContent = sources[1]?.bytes ? '确认并下载 XLSX 副本' : '确认并下载 CSV 副本'
  $('pick').replaceChildren()
  for (const item of result.changes) {
    const row = $('pick').insertRow()
    const input = document.createElement('input')
    input.type = 'checkbox'
    input.setAttribute('aria-label','恢复 ' + item.sku)
    input.onchange = () => {
      if (input.checked) selected.add(item.sku)
      else selected.delete(item.sku)
      updateSelection()
    }
    row.insertCell().append(input)
    for (const text of [item.sku, item.new_value, item.old_value]) row.insertCell().textContent = text
  }
  updateSelection()
  $('review').showModal()
}
$('all').onchange = () => {
  selected.clear()
  const checked = $('all').checked
  if (checked) for (const item of result.changes) selected.add(item.sku)
  for (const box of $('pick').querySelectorAll('input')) box.checked = checked
  updateSelection()
}
$('review').onclose = () => {
  selected.clear()
  $('pick').replaceChildren()
  $('warning').textContent = ''
}
$('cancel').onclick = () => $('review').close()
$('save').onclick = () => {
  try {
    const args = [$('key').value,$('price').value,[...selected]]
    const excel = sources[1]?.bytes
    let blob
    if (excel) {
      const {xlsx} = decode(SheetGuard.saveBook(before,excel,$('currentSheet').value,...args))
      const data = Uint8Array.from(atob(xlsx), c => c.charCodeAt(0))
      blob = new Blob([data],{type:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'})
    } else {
      const {csv} = decode(SheetGuard.exportCopy(before,after,...args))
      blob = new Blob(['\uFEFF',csv],{type:'text/csv;charset=utf-8'})
    }
    const address = URL.createObjectURL(blob)
    const link = document.createElement('a')
    link.href = address
    link.download = 'SheetGuard-reviewed-' + Date.now() + (excel ? '.xlsx' : '.csv')
    link.click()
    setTimeout(() => URL.revokeObjectURL(address),30000)
    $('review').close()
  } catch (e) { $('warning').textContent = e.message }
}
