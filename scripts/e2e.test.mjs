import { Worker } from 'node:worker_threads'
import { once } from 'node:events'
import { runInNewContext } from 'node:vm'
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { readFileSync, writeFileSync, mkdtempSync, rmSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { test } from 'node:test'

const root = fileURLToPath(new URL('../', import.meta.url))
const cli = resolve(root, '_build/js/release/build/sheetguard.js')
const fixture = name => resolve(root, 'fixtures', name)
const expected = JSON.parse(readFileSync(fixture('expected.json'), 'utf8'))
const base = fixture('baseline.csv')

function run(before, after, args = [], code = 0) {
  const paths = [before, after]
  const originals = paths.map(p => readFileSync(p))
  const result = spawnSync(process.execPath,
    [cli, 'check', before, after, '--format', 'json', ...args],
    { encoding: 'utf8', cwd: resolve(root,'..') })
  assert.equal(result.status, code, result.stderr)
  paths.forEach((p, i) => assert.deepEqual(readFileSync(p), originals[i]))
  if (code) {
    assert.equal(result.stdout, '')
    return result.stderr
  }
  assert.equal(result.stderr, '')
  return JSON.parse(result.stdout)
}

test('suspected sort and independent modifications match the expected SKU lists', () => {
  const diff = run(base, fixture('suspect.csv'), ['--key', expected.key])
  const wanted = expected['suspect.csv']
  assert.equal(diff.interval,null)
  assert.equal(diff.status, 'sorted_permutation')
  assert.equal(diff.same_multiset, wanted.标价_元.same_multiset)
  assert.equal(diff.order, '升序')
  assert.deepEqual(diff.changes.map(c => c.sku), wanted.标价_元.changed_keys)
  for (const field of ['库存','商品','备注']) {
    assert.deepEqual(diff.other.filter(e => e.field === field).map(e => e.sku), wanted[field].changed_keys)
  }
  const summary = run(base, fixture('suspect.csv'), ['--limit', '0'])
  assert.equal(summary.change_count, 5)
  assert.equal(summary.other_count, 2)
  assert.deepEqual(summary.changes, [])
  assert.deepEqual(summary.other, [])
})

test('whole-row sort, manual edit and duplicate key have different outcomes', () => {
  assert.deepEqual(run(base,fixture('local-sort.csv')).interval,expected['local-sort.csv'])
  const sorted = run(base, fixture('whole-rows-sorted.csv'))
  assert.equal(sorted.status, 'unchanged')
  assert.equal(sorted.change_count + sorted.other_count, 0)
  const edit = run(base, fixture('real-edit.csv'))
  assert.equal(edit.status, 'values_changed')
  assert.deepEqual(edit.changes.map(c => [c.sku,c.old_value,c.new_value]), [['S02','35.00','39.00']])
  assert.match(run(base, fixture('duplicate-key.csv'), [], 2), /第4条.*S01.*重复.*第2条/)
})

test('external paths, header reordering, decimal prices, UTF-8 and invalid data', t => {
  const dir = mkdtempSync(join(root, "_build", 'SheetGuard 测试-'))
  t.after(() => rmSync(dir, {recursive:true, force:true}))
  const a = join(dir, '旧 价格.csv'), b = join(dir, '新 价格.csv')
  const args = ['--key','编号','--price','价格']
  writeFileSync(a, '\uFEFF编号,价格,备注\r\n001,1.0,"a,b"\r\n1,2,包')
  writeFileSync(b, '备注,编号,价格\n包,1,2.00\n"a,b",001,1.00')
  assert.equal(run(a,b,args).status,'unchanged')
  writeFileSync(b, '编号,价格\n001,1.009\n1,2')
  assert.match(run(a,b,args,2), /第2条.*价格.*两位小数/)
  writeFileSync(b, new Uint8Array([0xff,0xff]))
  assert.match(run(a,b,args,2), /UTF-8/)
})

test('browser bridge matches the CLI and does not need Node file access', () => {
  const ctx = {document:{},TextEncoder,TextDecoder}
  runInNewContext(readFileSync(cli, 'utf8'), ctx)
  const read = name => readFileSync(fixture(name),'utf8')
  const input = read('baseline.csv')
  assert.deepEqual(JSON.parse(ctx.SheetGuard.headers(input,'a')),['SKU','商品','标价_元','库存','备注'])
  for (const name of ['suspect.csv', 'local-sort.csv', 'whole-rows-sorted.csv', 'real-edit.csv']) {
    const output = ctx.SheetGuard.compare(input, read(name), 'SKU', '标价_元')
    assert.deepEqual(JSON.parse(output), run(base, fixture(name)))
  }
  assert.match(JSON.parse(ctx.SheetGuard.compare(input, read('duplicate-key.csv'), 'SKU', '标价_元')).error,/重复/)
})

test('confirmed browser export survives a full recheck and preserves independent edits', () => {
  const ctx = {document:{},TextEncoder,TextDecoder}
  runInNewContext(readFileSync(cli,'utf8'),ctx)
  const a = readFileSync(base,'utf8')
  const b = readFileSync(fixture('suspect.csv'),'utf8')
  const keys = expected['suspect.csv'].标价_元.changed_keys
  const {csv} = JSON.parse(ctx.SheetGuard.exportCopy(a,b,'SKU','标价_元',keys))
  const result = JSON.parse(ctx.SheetGuard.compare(a,csv,'SKU','标价_元'))
  assert.equal(result.status,'unchanged')
  assert.deepEqual(result.other.map(x => [x.sku,x.new_value]),[['S02','16'],['S06','换包装']])
  const risky = b.replace('换包装','=1+1')
  assert.match(JSON.parse(ctx.SheetGuard.exportCopy(a,risky,'SKU','标价_元',keys)).error,/公式/)
})

test('XLSX, mixed inputs, independent sheet selectors and invalid workbooks', t => {
  const x = fixture('baseline.xlsx'), y = fixture('suspect.xlsx')
  const expectedReport = run(base,fixture('suspect.csv'))
  for (const files of [[x,y],[base,y],[x,fixture('suspect.csv')]]) {
    assert.deepEqual(run(...files,['--sheet','价目表']),expectedReport)
  }
  assert.match(run(x,y,[],2),/请指定工作表/)
  assert.match(run(x,y,['--before-sheet','价目表','--after-sheet','调价记录'],2),/B1.*公式/)
  assert.equal(expectedReport.status,expected['suspect.xlsx']['价目表'])
  const decimal = run(x,y,['--sheet','编号 & 小数'])
  assert.deepEqual(decimal.changes.map(c=>c.sku),expected['suspect.xlsx']['编号 & 小数'])
  const dir = mkdtempSync(join(root,'_build','xlsx-'))
  t.after(() => rmSync(dir,{recursive:true,force:true}))
  const copy = join(dir,'复核副本.xlsx')
  writeFileSync(copy,'invalid')
  assert.match(run(base,copy,[],2),/XLSX/)
  const ctx = {document:{},TextEncoder,TextDecoder}
  runInNewContext(readFileSync(cli,'utf8'),ctx)
  const bytes = new Uint8Array(readFileSync(y))
  const api = ctx.SheetGuard
  assert.deepEqual(JSON.parse(api.workbook(bytes,'')),['价目表','调价记录','编号 & 小数'])
  assert.equal(JSON.parse(api.workbook(bytes,'编号 & 小数')).rows[0][1],'001')
  const repaired = JSON.parse(api.saveBook(readFileSync(base,'utf8'),bytes,'价目表','SKU','标价_元',expectedReport.changes.map(x=>x.sku)))
  assert.ok(repaired.xlsx,repaired.error)
  writeFileSync(copy,Buffer.from(repaired.xlsx,'base64'))
  const checked = run(base,copy,['--after-sheet','价目表'])
  assert.equal(checked.status,'unchanged')
  assert.deepEqual(checked.other,expectedReport.other)
})

test('price map connects only uniquely matched prices, even when detail is truncated', () => {
  const diff = run(base,fixture('suspect.csv'))
  assert.deepEqual(diff.price_links.map(f=>[f.amount,f.from_sku,f.to_sku]),expected.price_links)
  const a = fixture('duplicate-price-before.csv'), b = fixture('duplicate-price-after.csv')
  const {ambiguous_prices,link_count} = run(a,b)
  assert.deepEqual({ambiguous_prices,link_count},expected['duplicate-price-after.csv'])
  const summary = run(a,b,['--limit','0'])
  assert.equal(summary.ambiguous_count,1)
  assert.deepEqual(summary.price_links,[])
  assert.deepEqual(summary.ambiguous_prices,[])
  assert.equal(run(base,fixture('real-edit.csv')).link_count,0)
})

test('browser details and repair are independent of the default CLI limit', () => {
  const ctx = {document:{},TextEncoder,TextDecoder}
  runInNewContext(readFileSync(cli,'utf8'),ctx)
  const table = reversed => ['SKU,标价_元', ...Array.from({length: 10002},
    (_, i) => 'S'+i+','+(reversed ? 10002-i : i+1))].join('\n')
  const a = table(true), b = table(false)
  const api = ctx.SheetGuard
  const diff = JSON.parse(api.compare(a,b,'SKU','标价_元'))
  assert.equal(diff.change_count,10002)
  assert.equal(diff.link_count,10002)
  assert.equal(diff.changes.length,10000)
  assert.equal(diff.price_links.length,10000)
  const fixed = JSON.parse(api.exportCopy(a,b,'SKU','标价_元',['S10001']))
  assert.ok(fixed.csv.endsWith('"S10001","1"\r\n'), fixed.error)
})

// Exercise the actual bundle on CI without a browser dependency. The adapter
// only supplies worker messaging and turns fixture bytes into File instances.
test('offline worker keeps parsed workbooks and rejects stale exports', async t => {
  const html = readFileSync(resolve(root, '_build/SheetGuard.html'),'utf8')
  const source = JSON.parse(/const workerSource = (.+);\r?\n/.exec(html)[1])
  const worker = new Worker([
    "const {parentPort} = require('node:worker_threads')",
    "globalThis.WorkerGlobalScope = class { postMessage(data){parentPort.postMessage(data)} }",
    "globalThis.self = new WorkerGlobalScope()",
    source,
    "parentPort.on('message',data => {",
    "  if (data.files) data.files=data.files.map(f=>new File([f.bytes],f.name))",
    "  self.onmessage({data})",
    "})"
  ].join(';\n'),{eval:true})
  t.after(() => worker.terminate())
  let id = 0
  async function call(op,args={},error) {
    const steps = []
    let response
    const timeout = AbortSignal.timeout(10000)
    worker.postMessage({id:++id,op,...args})
    do {
      response = (await once(worker,'message',{signal:timeout}))[0]
      assert.equal(response.id,id)
      if (response.progress) {
        const {value,label} = response.progress
        assert(value >= (steps.at(-1)?.value ?? 0) && value < 100)
        assert(label)
        steps.push({value,label})
      }
    } while (response.progress)
    if (!error && ['load','choose','analyze'].includes(op)) {
      assert.equal(steps[0].value,0)
      assert(steps.at(-1).value >= 50)
      if (op === 'analyze') assert.equal(steps.at(-1).label,'汇总复核结果')
    }
    if (error) assert.match(response.error,error)
    else assert.equal(response.error,undefined)
    return response.value
  }
  const files = ['baseline.csv','suspect.xlsx'].map(name=>({name,bytes:readFileSync(fixture(name))}))
  const names = await call('load',{files})
  assert.deepEqual(names,[[],['价目表','调价记录','编号 & 小数']])
  const headers = await call('choose',{sheets:['','价目表']})
  assert.deepEqual(headers[0],headers[1])
  const diff = await call('analyze',{key:'SKU',price:'标价_元'})
  assert.equal(diff.change_count,5)
  assert.equal(diff.other_count,2)
  assert.deepEqual(diff.changes,[])
  assert.deepEqual(diff.other,[])
  const changes = await call('range',{kind:'prices',start:3,count:128})
  assert.deepEqual(changes.map(x=>x.sku),['S04','S06'])
  await call('range',{kind:'prices',start:-1,count:5},/无效/)
  await call('range',{kind:'others',start:0,count:300},/无效/)
  assert.deepEqual(diff.fields,['库存','备注'])
  assert.equal(await call('filter',{kind:'prices',query:' s01 ',rule:'down'}),1)
  assert.equal((await call('range',{kind:'filtered-prices',start:0,count:20}))[0].sku,'S01')
  assert.equal(await call('filter',{kind:'others',query:'包装',rule:'库存'}),0)
  assert.equal(await call('filter',{kind:'others',query:'包装',rule:'备注'}),1)
  assert.equal((await call('range',{kind:'filtered-others',start:0,count:20}))[0].sku,'S06')
  assert.equal((await call('range',{kind:'prices',start:0,count:20})).length,5)
  const meta = {source:'合成样例',key:'SKU',price:'标价_元',before:'old.csv',
    before_sheet:'',after:'<img src=x>.xlsx',after_sheet:'价目表',verdict:'复核',reason:'请复核'}
  const json = await call('report',{format:'json',meta})
  const {meta:info,...payload} = JSON.parse(await json.text())
  assert.deepEqual(payload,run(base,fixture('suspect.csv')))
  assert.equal(info.after_sheet,'价目表')
  const rendered = await (await call('report',{format:'html',meta})).text()
  assert(rendered.includes('&lt;img src=x&gt;.xlsx'))
  assert(!rendered.includes('<img'))
  assert(rendered.includes('换包装') && rendered.includes('S01'))
  const copy = await call('save',{selected:['S01']})
  assert.equal(Buffer.from(await copy.arrayBuffer()).toString('ascii',0,2),'PK')
  await call('choose',{sheets:['','调价记录']},/公式/)
  await call('save',{selected:['S01']},/重新复核/)
  await call('report',{format:'json',meta},/重新复核/)
  async function csvReport(a,b,format) {
    await call('load',{files:[a,b].map((data,i)=>({name:i+'.csv',bytes:Buffer.from(data)}))})
    await call('choose',{sheets:['','']})
    await call('analyze',{key:'SKU',price:'标价_元'})
    return (await call('report',{format,meta})).text()
  }
  const unsafe = '<script>alert(1)</script>'
  const escaped = await csvReport('SKU,标价_元,备注\n001,1,a','SKU,标价_元,备注\n001,2,'+unsafe,'html')
  assert(escaped.includes('&lt;script&gt;alert(1)&lt;/script&gt;'))
  assert(!escaped.includes(unsafe))
  const duplicate = JSON.parse(await csvReport(...['before','after'].map(id =>
    readFileSync(fixture('duplicate-price-'+id+'.csv'),'utf8')),'json'))
  assert.deepEqual(duplicate.ambiguous_prices,expected['duplicate-price-after.csv'].ambiguous_prices)
  const same = 'SKU,标价_元\n001,1'
  const ok = JSON.parse(await csvReport(same,same,'json'))
  assert.deepEqual(ok.changes,[])
  assert.equal(ok.status,'unchanged')
})
