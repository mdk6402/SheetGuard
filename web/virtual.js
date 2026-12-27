// Fixed row height and two spacer rows keep native keyboard / scrollbar
// navigation. Cache one worker block, not the entire report, on the UI thread.
const rowHeight = 44
function virtualTable(containerId, bodyId, footerId) {
  const box = $(containerId), body = $(bodyId)
  box.style.setProperty('--row-height',rowHeight+'px')
  let current, frame
  function schedule() {
    if (!frame) frame = requestAnimationFrame(() => { frame = 0; paint() })
  }
  box.addEventListener('scroll',schedule,{passive:true})
  new ResizeObserver(schedule).observe(box)
  function clear() {
    current = null
    body.replaceChildren()
    box.scrollTop = box.scrollLeft = 0
    box.removeAttribute('aria-busy')
    $(footerId).textContent = ''
  }
  function open(kind,total,render,note='') {
    clear()
    body.parentNode.setAttribute('aria-rowcount',total+1)
    if (!total) {
      $(footerId).textContent = '没有这类变化' + note
      return
    }
    current = {kind,total,render,note,block:[],base:0,ticket:0}
    paint()
  }
  function spacer(px) {
    const row = document.createElement('tr')
    row.className = 'spacer'
    row.setAttribute('aria-hidden','true')
    const cell = row.insertCell()
    cell.colSpan = 4
    cell.style.height = px + 'px'
    return row
  }
  function paint() {
    const state = current
    if (!state || !box.getClientRects().length) return
    const {kind,total,render,note} = state
    const head = body.parentNode.tHead.offsetHeight
    // Clamp only the scroll track for very long lists (browser layout limits).
    const height = Math.min(total*rowHeight,12000000)
    const viewport = Math.max(rowHeight,box.clientHeight-head)
    const top = Math.max(0, Math.min(box.scrollTop,height-viewport))
    const logical = height === total*rowHeight ? top :
      top * (total*rowHeight-viewport)/(height-viewport)
    const first = Math.floor(logical/rowHeight)
    const last = Math.min(total,Math.ceil((logical+viewport)/rowHeight))
    const start = Math.max(0,first-6), end = Math.min(total,last+6)
    const offset = Math.max(0, Math.round(top - (logical-start*rowHeight)))
    const bottom = height-offset-(end-start)*rowHeight
    $(footerId).textContent = '第 ' + (first+1) + '–' + last + ' 项 / 共 ' + total + ' 项' + note
    if (start < state.base || end > state.base+state.block.length) {
      if (state.loading && start >= state.loading.base && end <= state.loading.base+128) return
      const base = Math.max(0,start-40)
      const ticket = ++state.ticket
      state.loading = {base}
      box.setAttribute('aria-busy','true')
      if (!body.children.length) body.append(spacer(height))
      ask('range',{kind,start:base,count:128}).then(items => {
        if (current !== state || ticket !== state.ticket) return
        state.base = base
        state.block = items
        state.loading = null
        box.removeAttribute('aria-busy')
        paint()
      }).catch(error => {
        if (current !== state || ticket !== state.ticket) return
        clear()
        $(footerId).textContent = error.message
      })
      return
    }
    if (state.loading) {
      state.ticket++
      state.loading = null
      box.removeAttribute('aria-busy')
    }
    if (state.start === start && state.end === end && state.offset === offset) return
    Object.assign(state,{start,end,offset})
    // Preserve existing checkboxes and focus while scrolling within a window.
    const keep = new Map([...body.querySelectorAll('tr[data-index]')].map(r => [+r.dataset.index,r]))
    const rows = [spacer(offset)]
    for (let i=start; i<end; i++) {
      let row = keep.get(i)
      if (!row) {
        row = document.createElement('tr')
        row.dataset.index = i
        row.setAttribute('aria-rowindex',i+2)
        render(row,state.block[i-state.base])
      }
      rows.push(row)
    }
    rows.push(spacer(Math.max(0,bottom)))
    const focused = body.contains(document.activeElement) ? document.activeElement : null
    body.replaceChildren(...rows)
    if (focused?.isConnected) focused.focus({preventScroll:true})
  }
  return {open,clear}
}

function textCell(row,text) {
  const cell = row.insertCell()
  cell.textContent = text === '' ? '（空）' : text
  cell.title = cell.textContent
}
