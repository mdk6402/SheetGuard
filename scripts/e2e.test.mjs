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
  const ctx = {document: {}}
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
  const ctx = {document: {}}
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
