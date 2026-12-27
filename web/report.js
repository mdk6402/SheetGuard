// Runs inside the offline worker. Read the original review in bounded chunks,
// independently of the UI's active filter and virtual scroll window.
const groups = [
  ['prices','changes','change_count','价格变化'],
  ['others','other','other_count','其他字段变化'],
  ['links','price_links','link_count','唯一价格去向'],
  ['ambiguous','ambiguous_prices','ambiguous_count','重复价格']
]
const printLimit = 50
function reportBlob(review, meta, format, progress) {
  if (!review) throw Error('请重新复核后再导出报告。')
  const {changes,other,price_links,ambiguous_prices,fields,...summary} = review
  const info = {schema:'SheetGuard/1',exported_at:new Date().toISOString(),...meta}
  if (format === 'html') {
    const sample = groups.map(([kind]) => decode(self.engine.range(kind,0,printLimit)))
    return new Blob([printReport(summary,info,sample)],{type:'text/html;charset=utf-8'})
  }
  if (format !== 'json') throw Error('请选择报告格式。')
  const parts = [JSON.stringify({meta:info,...summary}).slice(0,-1)]
  const total = groups.reduce((n,[,,key]) => n+summary[key],0)
  let done = 0, last = -1
  for (const [kind,property,key] of groups) {
    parts.push(',"'+property+'":[')
    const size = summary[key]
    for (let i=0;i<size;i+=256) {
      const raw = self.engine.range(kind,i,256)
      if (!raw.startsWith('[')) throw Error(JSON.parse(raw).error)
      if (i) parts.push(',')
      parts.push(raw.slice(1,-1))
      done += Math.min(256,size-i)
      const percent = Math.min(99,Math.floor(done*100/total))
      if (percent > last) {
        last = percent
        progress('整理完整明细',percent)
      }
    }
    parts.push(']')
  }
  parts.push('}')
  return new Blob(parts,{type:'application/json;charset=utf-8'})
}

// All file names, headers and cell values are text, never markup or attributes.
function escapeText(value) {
  return String(value).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
}
function printReport(r,m,rows) {
  const esc = escapeText
  const source = (name,sheet) => esc(name)+(sheet ? ' · '+esc(sheet) : '')
  const owner = (sku,name,record) => sku+(name ? ' · '+name : '')+'（记录 '+record+'）'
  const specs = [
    [[m.key,'历史记录','当前记录','历史标价','当前标价'],x => [x.sku,x.old_record,x.new_record,x.old_value,x.new_value]],
    [[m.key,'字段','历史值','当前值'],x => [x.sku,x.field,x.old_value,x.new_value]],
    [['标价','历史归属','当前归属'],x => [x.amount,owner(x.from_sku,x.from_name,x.from_record),owner(x.to_sku,x.to_name,x.to_record)]],
    [['标价','出现次数'],x => [x.amount,x.occurrences]]
  ]
  const tables = groups.map(([,,key,title],i) => {
    const [head,values] = specs[i]
    if (!r[key]) return ''
    const count = r[key]>printLimit ? '前 '+printLimit+' / 共 '+r[key] : '共 '+r[key]
    const body = rows[i].map(x=>'<tr>'+values(x).map(v=>'<td>'+esc(v === '' ? '（空）' : v)+'</td>').join('')+'</tr>').join('')
    return '<h2>'+title+' <small>'+count+' 项</small></h2><table><thead><tr>'+
      head.map(v=>'<th>'+esc(v)+'</th>').join('')+'</tr></thead><tbody>'+body+'</tbody></table>'
  }).join('')
  const truncated = groups.some(([,,key]) => r[key]>printLimit)
  return `<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>价格表复核报告 · SheetGuard</title>
<style>
*{box-sizing:border-box}body{margin:auto;max-width:950px;padding:4%;font:14px/1.6 "Segoe UI","Microsoft YaHei",sans-serif;color:#173532;overflow-wrap:anywhere}
header,article{display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap}
header{border-bottom:2px solid #116650;color:#116650;padding-bottom:10px;font-size:18px;font-weight:700}
small,footer{font-size:13px;color:#526968;font-weight:400}
h1{font-size:26px;margin:23px 0 12px}h2{margin:24px 0 8px;font-size:17px;break-after:avoid}
section{border-left:4px solid #116650;background:#edf8f3;padding:14px 18px}
strong{display:block;font-size:17px}article{margin:16px 0;border-block:1px solid #dce6e4;padding:10px 0}
article b{font-size:22px;margin-left:8px}p{margin:4px 0}
table{border-collapse:collapse;width:100%;font:inherit;font-variant-numeric:tabular-nums}
th,td{padding:8px;text-align:left;border-bottom:1px solid #dce6e4;white-space:pre-wrap;overflow-wrap:anywhere}
th{background:#edf3f2}tr{break-inside:avoid}footer{border-top:1px solid #abc4bf;margin-top:22px;padding-top:12px}
@page{size:A4;margin:15mm}@media print{body{padding:0;font-size:10pt}thead{display:table-header-group}}
@media(max-width:520px){table{font-size:12px;table-layout:fixed}th,td{padding:5px}}
</style>
<header>SheetGuard<small>${esc(m.source)} · ${esc(new Date(m.exported_at).toLocaleString('zh-CN'))}</small></header>
<h1>价格表复核报告</h1>
<section><strong>${esc(m.verdict)}</strong>${esc(m.reason)}</section>
<article><span>商品总数 <b>${r.total}</b></span><span>价格变化 <b>${r.change_count}</b></span><span>其他字段变化 <b>${r.other_count}</b></span></article>
<p>历史表　${source(m.before,m.before_sheet)}</p><p>当前表　${source(m.after,m.after_sheet)}</p>
<p>主键列　${esc(m.key)}　　价格列　${esc(m.price)}</p>
${r.skipped_count ? '<p>未比较　'+esc(r.skipped.join('、'))+'</p>' : ''}
${truncated ? '<p><b>每类仅列前 '+printLimit+' 项。请导出 JSON 获取全部明细。</b></p>' : ''}
${tables}
<footer>按两份原表的完整复核结果生成，未应用页面筛选。记录号从表头 1 开始。<br>
同价商品无法逐一配对。价格归属变化可能来自有意调整，请结合调价记录确认。报告包含业务数据，请妥善保管。</footer></html>`
}
