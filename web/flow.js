// Page by the historical side, then reorder the paired destinations within
// each page. Every displayed link retains both endpoints.
const pageSize = 8
let flowPage = 0
let flowRequest = 0
async function drawFlow() {
  const ticket = ++flowRequest
  const source = result
  const start = flowPage * pageSize
  let left = result.price_links
  if (start) {
    $('back').disabled = $('next').disabled = true
    try { left = await ask('range',{kind:'links',start,count:pageSize}) }
    catch (error) {
      if (source === result && ticket === flowRequest) reset(error.message,true)
      return
    }
    if (source !== result || ticket !== flowRequest) return
  }
  const right = [...left].sort((a,b) => a.to_record - b.to_record)
  for (const id of ['historical','tracks','present','flowHint']) $(id).replaceChildren()
  $('diagram').hidden = !left.length
  $('pager').hidden = result.link_count <= pageSize
  $('back').disabled = !start
  $('next').disabled = start + left.length >= result.link_count
  $('pageNo').textContent = (flowPage+1) + ' / ' + Math.ceil(result.link_count/pageSize)
  const repeated = result.ambiguous_prices
  $('ambiguous').hidden = !repeated.length
  $('ambiguous').textContent = repeated.length ?
    '来源不唯一 · ' + repeated.slice(0,4).map(x => x.amount + '（' + x.occurrences + ' 件同价）').join('、') +
    (result.ambiguous_count > 4 ? ' 等 ' + result.ambiguous_count + ' 组' : '') +
    '。同价商品无法逐一配对，请在价格变化中按编号复核。' : ''
  $('foot').textContent = '仅连接归属改变且两版均唯一的金额。' +
    (result.skipped_count ? ' 未比较：' + result.skipped.join('、') : '')
  if (!left.length) return
  const palette = ['#08775d','#bc581d','#4e5fab','#9b477c','#227699','#8c6517','#615591','#9a4037']
  const svg = $('tracks')
  svg.setAttribute('viewBox','0 0 240 ' + (left.length * 52))
  const marks = new Map()
  function describe(item,side) {
    const sku = item[side+'_sku'], name = item[side+'_name']
    return name ? name + '（' + sku + '）' : sku
  }
  function highlight(target) {
    for (const [item,group] of marks) {
      const active = item === target
      for (const mark of group) {
        mark.classList.toggle('chosen',active)
        if (mark.tagName === 'BUTTON') mark.setAttribute('aria-pressed',active)
      }
      if (active && svg.lastChild !== group[0]) svg.append(group[0])
    }
    $('flowHint').textContent = target.amount + ' 元　' + describe(target,'from') +
      ' → ' + describe(target,'to') + '　·　记录 ' + target.from_record + ' → ' + target.to_record
  }
  for (const [i,item] of left.entries()) {
    const y1 = i*52+26, y2 = right.indexOf(item)*52+26
    const path = document.createElementNS('http://www.w3.org/2000/svg','path')
    path.setAttribute('d','M0 '+y1+' C104 '+y1+' 136 '+y2+' 240 '+y2)
    path.setAttribute('stroke',palette[i])
    path.setAttribute('vector-effect','non-scaling-stroke')
    path.onpointerenter = path.onclick = () => highlight(item)
    svg.append(path)
    marks.set(item,[path])
  }
  function endpoint(item,side) {
    const button = document.createElement('button')
    const text = document.createElement('span')
    const code = item[side+'_sku'], name = item[side+'_name']
    text.textContent = name || code
    if (name) {
      const small = document.createElement('small')
      small.textContent = code
      text.append(small)
    }
    const amount = document.createElement('span')
    amount.className = 'amount'
    amount.textContent = item.amount
    button.style.setProperty('--ink',palette[left.indexOf(item)])
    button.title = (side==='from'?'历史表':'当前表') + ' · ' + describe(item,side) + ' · ' + item.amount
    button.setAttribute('aria-label',button.title)
    button.append(text,amount)
    button.onfocus = button.onpointerenter = button.onclick = () => highlight(item)
    marks.get(item).push(button)
    return button
  }
  for (const item of left) $('historical').append(endpoint(item,'from'))
  for (const item of right) $('present').append(endpoint(item,'to'))
  highlight(left[0])
}
function view(mode) {
  showOther = mode === 'others'
  const chart = mode === 'flow'
  for (const id of ['flow','prices','others']) $(id).setAttribute('aria-pressed',id===mode)
  $('chart').hidden = !chart
  $('detailTable').hidden = chart
  cancelFilter()
  $('filters').hidden = chart
  flowRequest++
  details.clear()
  if (chart) drawFlow()
  else renderRows()
}
