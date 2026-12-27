'use strict'
const $ = id => document.getElementById(id)
let result, showOther = false, visible = 50, revision = 0, excel = false
const verdicts = {
  unchanged: '商品与价格仍然对应',
  values_changed: '价格有变化，单靠排序无法解释',
  permutation: '价格归属发生变化，请复核',
  sorted_permutation: '疑似单列排序，请复核价格归属'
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
async function run() {
  const version = ++revision
  busy(true)
  reset('正在后台复核价格与其他字段…')
  try {
    const data = await ask('analyze',{key:$('key').value,price:$('price').value})
    if (version !== revision) return
    result = data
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
  } catch (e) {
    if (version === revision) reset(e.message,true)
  } finally {
    if (version === revision) busy(false)
  }
}
function busy(value) {
  for (const id of ['key','price','oldSheet','currentSheet']) $(id).disabled = value
  $('run').disabled = value || !$('key').options.length
}
function clearFields() {
  $('key').replaceChildren()
  $('price').replaceChildren()
  $('run').disabled = true
}
function prepare([old, headers]) {
  const current = new Set(headers)
  const names = old.filter(x => current.has(x))
  if (names.length < 2) throw Error('两表至少需要两个同名字段作为主键与价格列。')
  for (const id of ['key','price']) {
    for (const name of names) $(id).add(new Option(name,name))
  }
  $('key').value = names.includes('SKU') ? 'SKU' : names[0]
  $('price').value = names.find(n => n !== $('key').value && /价格|单价|标价|price/i.test(n)) || names.find(n => n !== $('key').value)
  reset('请确认主键与价格列后开始复核。')
}
const fileIds = ['old','current']
async function chooseSheets(auto = false) {
  const version = ++revision
  clearFields()
  busy(true)
  reset('正在后台解析工作表…')
  try {
    const headers = await ask('choose',{sheets:fileIds.map(id => $(id+'Sheet').value)})
    if (version !== revision) return
    prepare(headers)
    if (auto) await run()
  } catch (e) {
    if (version === revision) reset(e.message,true)
  } finally {
    if (version === revision) busy(false)
  }
}
$('oldSheet').onchange = $('currentSheet').onchange = () => chooseSheets()
async function loadFiles(files, auto) {
  const version = ++revision
  stopWorker()
  clearFields()
  for (const [i,id] of fileIds.entries()) {
    $(id+'Name').textContent = files[i]?.name || '选择 XLSX 或 CSV'
    $(id+'SheetBox').hidden = true
    $(id+'Sheet').replaceChildren()
  }
  busy(true)
  if (!files.every(Boolean)) return reset('请选择两份文件，或加载样例。')
  reset('正在后台读取文件…')
  try {
    startWorker()
    const names = await ask('load',{files})
    if (version !== revision) return
    excel = !!names[1].length
    names.forEach((list,i) => {
      const id = fileIds[i]
      $(id+'SheetBox').hidden = !list.length
      for (const name of list) $(id+'Sheet').add(new Option(name,name))
    })
    await chooseSheets(auto)
  } catch (e) {
    if (version === revision) {
      stopWorker()
      reset(e.message,true)
    }
  }
}
function loadLocal() {
  $('demo').value = ''
  return loadFiles(fileIds.map(id => $(id).files[0]),false)
}
function demo() {
  $('old').value = $('current').value = ''
  const id = $('demo').value
  if (!id) return loadLocal()
  const baseline = id === 'duplicate-price-after' ? 'duplicate-price-before' : 'baseline'
  const files = id === 'xlsx' ? samples.xlsx.map((encoded,i) =>
    new File([Uint8Array.from(atob(encoded), c => c.charCodeAt(0))],i ? 'suspect.xlsx' : 'baseline.xlsx')
  ) : [baseline,id].map(name => new File([samples[name]],name+'.csv'))
  return loadFiles(files,true)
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
  $('save').textContent = excel ? '确认并下载 XLSX 副本' : '确认并下载 CSV 副本'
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
let saving = false
$('review').oncancel = e => { if (saving) e.preventDefault() }
$('save').onclick = async () => {
  const version = revision
  saving = true
  $('warning').textContent = '正在后台生成并校验副本…'
  for (const el of $('review').querySelectorAll('button,input')) el.disabled = true
  try {
    const blob = await ask('save',{selected:[...selected]})
    if (version !== revision || !$('review').open) return
    const address = URL.createObjectURL(blob)
    const link = document.createElement('a')
    link.href = address
    link.download = 'SheetGuard-reviewed-' + Date.now() + (excel ? '.xlsx' : '.csv')
    link.click()
    setTimeout(() => URL.revokeObjectURL(address),30000)
    $('review').close()
  } catch (e) {
    if (version === revision) $('warning').textContent = e.message
  } finally {
    saving = false
    for (const el of $('review').querySelectorAll('button,input')) el.disabled = false
  }
}
