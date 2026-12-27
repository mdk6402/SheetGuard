function downloadBlob(blob,filename) {
  const address = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = address
  link.download = filename
  link.click()
  setTimeout(() => URL.revokeObjectURL(address),30000)
}

function setupReports() {
  const dialog = $('reportDialog')
  const confirm = $('downloadReport')
  let writing = false
  $('exportReport').onclick = () => {
    $('reportStatus').textContent = ''
    $('formatHtml').checked = true
    dialog.showModal()
  }
  $('closeReport').onclick = () => dialog.close()
  dialog.oncancel = event => { if (writing) event.preventDefault() }
  confirm.onclick = async () => {
    const version = revision
    if (writing || !result) return
    const meta = {
      source:$('demo').value ? '合成样例' : '本地文件',
      before:$('oldName').textContent, after:$('currentName').textContent,
      before_sheet:$('oldSheet').value, after_sheet:$('currentSheet').value,
      key:$('key').value,price:$('price').value,
      verdict:$('verdict').textContent, reason:$('reason').textContent
    }
    const format = $('formatHtml').checked ? 'html' : 'json'
    writing = true
    for (const control of dialog.querySelectorAll('input,button')) control.disabled = true
    $('reportStatus').textContent = '正在生成报告…'
    try {
      const blob = await ask('report',{format,meta},({label,value}) => {
        if (version === revision) $('reportStatus').textContent = label+' · '+value+'%'
      })
      if (version !== revision || !dialog.open) return
      downloadBlob(blob,'SheetGuard-report-'+Date.now()+'.'+format)
      dialog.close()
    } catch (error) {
      if (version === revision) $('reportStatus').textContent = error.message
    } finally {
      writing = false
      for (const control of dialog.querySelectorAll('input,button')) control.disabled = false
    }
  }
}
