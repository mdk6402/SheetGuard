'use strict'
const $ = id => document.getElementById(id)
const details = virtualTable('detailTable','rows','foot')
const preview = virtualTable('pickTable','pick','pickFoot')
let result, showOther = false, revision = 0, excel = false
const verdicts = {
  unchanged: '商品与价格仍然对应',
  values_changed: '价格有变化，单靠排序无法解释',
  permutation: '价格归属发生变化，请复核',
  sorted_permutation: '疑似单列排序，请复核价格归属'
}
function showProgress(title,label,value) {
  $('processing').hidden = false
  $('empty').hidden = true
  $('processTitle').textContent = title
  if ($('stage').textContent !== label) $('stage').textContent = label
  $('progress').value = value
  $('percent').textContent = value + '%'
}
// A new file pair or analysis invalidates all queued progress events.
function track(version,title,from=0,to=100) {
  return ({label,value}) => {
    if (version === revision) showProgress(title,label,from+Math.floor((to-from)*value/100))
  }
}
function finishProgress() {
  $('progress').value = 100
  $('percent').textContent = '100%'
  $('processing').hidden = true
}
function toggleSetup(open) {
  $('toggleSetup').setAttribute('aria-expanded',open)
  $('toggleSetup').textContent = open ? '收起设置' : '展开设置'
  $('setup').classList.toggle('folded',!open)
}
$('toggleSetup').onclick = () => toggleSetup($('setup').classList.contains('folded'))
function reset(message, error = false) {
  $('processing').hidden = true
  for (const id of ['historical','tracks','present','flowHint','ambiguous']) $(id).replaceChildren()
  cancelFilter()
  $('query').value = $('direction').value = ''
  $('field').replaceChildren()
  $('matches').textContent = ''
  details.clear()
  $('cols').replaceChildren()
  preview.clear()
  $('review').close()
  $('foot').textContent = ''
  result = null
  $('report').hidden = true
  $('preview').hidden = true
  $('tag').textContent = '按商品编号比对两版价格，找出需要复核的变化。'
  toggleSetup(true)
  $('empty').hidden = false
  $('empty').textContent = message
  $('empty').className = error ? 'error' : ''
}
let filterTicket = 0, debounce
function cancelFilter() {
  clearTimeout(debounce)
  filterTicket++
}
function searchSoon() {
  cancelFilter()
  debounce = setTimeout(renderRows,160)
}
$('query').oninput = searchSoon
$('query').onkeydown = e => { if (e.key === 'Enter' && !e.isComposing) renderRows() }
$('direction').onchange = $('field').onchange = () => renderRows()
$('resetFilters').onclick = () => {
  $('query').value = $('direction').value = $('field').value = ''
  renderRows()
  $('query').focus()
}
async function renderRows() {
  cancelFilter()
  const ticket = filterTicket
  const kind = showOther ? 'others' : 'prices'
  const query = $('query').value.trim()
  const rule = $(showOther ? 'field' : 'direction').value
  const filtering = !!(query || rule)
  $('direction').hidden = showOther
  $('field').hidden = !showOther
  $('resetFilters').disabled = !filtering
  $('matches').textContent = ''
  details.clear()
  const header = document.createElement('tr')
  for (const title of [$('key').value, showOther ? '字段' : '记录号（旧 → 新）', '历史值', '当前值']) {
    const cell = document.createElement('th')
    cell.textContent = title
    header.append(cell)
  }
  $('cols').replaceChildren(header)
  const total = showOther ? result.other_count : result.change_count
  const note = result.skipped_count ? ' · 未比较：' + result.skipped.join('、') : ''
  let count = total
  if (filtering) {
    $('matches').textContent = '正在筛选…'
    try { count = await ask('filter',{kind,query,rule}) }
    catch (error) {
      if (ticket === filterTicket) $('matches').textContent = error.message
      return
    }
    if (ticket !== filterTicket) return
    $('matches').textContent = count ? '匹配 ' + count + ' / ' + total + ' 项' : '没有匹配项，请更换关键词或重置筛选。'
    if (!count) {
      $('foot').textContent = '匹配 0 / ' + total + ' 项' + note
      return
    }
  }
  details.open(filtering ? 'filtered-'+kind : kind,count,(row,item) => {
    const location = showOther ? item.field : item.old_record + ' → ' + item.new_record
    for (const value of [item.sku,location,item.old_value,item.new_value]) textCell(row,value)
  },note)
}
async function run() {
  const version = ++revision
  busy(true)
  reset('')
  const started = performance.now()
  showProgress('分析数据','准备复核',0)
  try {
    const data = await ask('analyze',{key:$('key').value,price:$('price').value},track(version,'分析数据'))
    if (version !== revision) return
    finishProgress()
    const seconds = (performance.now()-started)/1000
    result = data
    $('field').add(new Option('全部字段',''))
    for (const field of result.fields) $('field').add(new Option(field,field))
    if (matchMedia("(max-width:800px)").matches) toggleSetup(false)
    $('report').hidden = false
    $('empty').hidden = true
    $('tag').textContent = ($('demo').value ? '合成样例' : '本地文件') + '  /  复核完成 · 分析用时 ' +
      (seconds < 0.01 ? '不足 0.01' : seconds.toFixed(2)) + ' 秒'
    $('banner').dataset.status = result.status
    $('stateIcon').setAttribute('d',result.status === 'unchanged' ? 'M8 12l3 3 5-6' : 'M12 7v6m0 3v.1')
    $('priceBadge').textContent = result.change_count.toLocaleString('zh-CN')
    $('otherBadge').textContent = result.other_count.toLocaleString('zh-CN')
    $('verdict').textContent = verdicts[result.status]
    $('reason').textContent = '价格及出现次数' + (result.same_multiset ? '一致' : '不同') +
      '，当前价格列为' + result.order + '。' + (result.status === 'sorted_permutation' ? '请与调价记录核对，确认是否有意调整。' : '')
    if (result.interval) {
      const area = result.interval
      $('verdict').textContent = '疑似局部' + area.order + '，请复核价格归属'
      $('reason').textContent += ' 最小候选范围为记录 ' + area.first_record + '–' + area.last_record + '（表头为 1）。'
    }
    $('preview').hidden = !result.same_multiset || !result.change_count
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
async function chooseSheets(auto = false, from = 0) {
  const version = ++revision
  clearFields()
  busy(true)
  reset('')
  showProgress('准备数据','解析工作表',from)
  try {
    const headers = await ask('choose',{sheets:fileIds.map(id => $(id+'Sheet').value)},track(version,'准备数据',from))
    if (version !== revision) return
    prepare(headers)
    finishProgress()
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
    $(id+'Name').title = files[i]?.name || ''
    $(id).closest('label').classList.toggle('loaded',!!files[i])
    $(id+'SheetBox').hidden = true
    $(id+'Sheet').replaceChildren()
  }
  busy(true)
  if (!files.every(Boolean)) return reset('请选择两份文件，或加载样例。')
  reset('')
  showProgress('准备数据','打开本地文件',0)
  // CSV is parsed while loading. XLSX is parsed after choosing the sheet.
  const share = files.reduce((sum,file) => sum + (/\.xlsx$/i.test(file.name) ? 10 : 45),0)
  try {
    startWorker()
    const names = await ask('load',{files},track(version,'准备数据',0,share))
    if (version !== revision) return
    excel = !!names[1].length
    names.forEach((list,i) => {
      const id = fileIds[i]
      $(id+'SheetBox').hidden = !list.length
      for (const name of list) $(id+'Sheet').add(new Option(name,name))
    })
    await chooseSheets(auto,share)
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
$('stop').onclick = $('clear').onclick = () => { $('demo').value = ''; demo() }
$('run').onclick = run
$('demo').onchange = demo
$('flow').onclick = () => view('flow')
$('back').onclick = () => { flowPage--; drawFlow() }
$('next').onclick = () => { flowPage++; drawFlow() }
$('prices').onclick = () => view('prices')
$('others').onclick = () => view('others')
$('demo').value = 'suspect'
demo()

// In all mode store only exclusions, even for a six-digit selection.
const selected = new Set()
let selectAll = false
function updateSelection() {
  const count = selectAll ? result.change_count-selected.size : selected.size
  const complete = count === result.change_count
  $('save').disabled = !count
  $('all').checked = complete
  $('all').indeterminate = count > 0 && !complete
  $('warning').textContent = !count ? '尚未选择商品。' :
    '将恢复 ' + count + ' 项。' + (complete ? '请确认基准价格仍然有效。' : '部分恢复可能改变价格总和与出现次数，请逐项复核。')
}
$('preview').onclick = () => {
  selected.clear()
  selectAll = false
  $('save').textContent = excel ? '确认并下载 XLSX 副本' : '确认并下载 CSV 副本'
  updateSelection()
  $('review').showModal()
  preview.open('prices',result.change_count,(row,item) => {
    const input = document.createElement('input')
    input.type = 'checkbox'
    input.setAttribute('aria-label','恢复 ' + item.sku)
    input.checked = selectAll !== selected.has(item.sku)
    input.disabled = saving
    input.onchange = () => {
      if (input.checked !== selectAll) selected.add(item.sku)
      else selected.delete(item.sku)
      updateSelection()
    }
    row.insertCell().append(input)
    for (const text of [item.sku, item.new_value, item.old_value]) textCell(row,text)
  })
}
$('all').onchange = () => {
  selected.clear()
  selectAll = $('all').checked
  for (const box of $('pick').querySelectorAll('input')) box.checked = selectAll
  updateSelection()
}
$('review').onclose = () => {
  selected.clear()
  preview.clear()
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
    const blob = await ask('save',{all:selectAll,selected:[...selected]})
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
