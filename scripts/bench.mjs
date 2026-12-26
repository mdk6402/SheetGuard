// Each measurement includes a fresh Node process, both file reads, analysis and JSON output.
import { spawnSync } from 'node:child_process'
import assert from 'node:assert/strict'
import { fileURLToPath } from 'node:url'
import { resolve } from 'node:path'
import { cpus } from 'node:os'
import { parseArgs } from 'node:util'

const root = fileURLToPath(new URL('../', import.meta.url))
const {values} = parseArgs({options: {
  runs: {type:'string', default:'5'},
  cli: {type:'string', default:'_build/js/release/build/sheetguard.js'},
  baseline: {type:'string'},
  format: {type:'string'},
  rows: {type:'string'}
}})
const runs = Number(values.runs)
assert(Number.isInteger(runs) && runs > 0 && runs <= 50)
const formats = values.format ? [values.format] : ['csv','xlsx']
const sizes = values.rows ? [Number(values.rows)] : [10000,100000]
const versions = [['current',values.cli]]
if (values.baseline) versions.unshift(['baseline',values.baseline])
const median = xs => {
  const sorted = [...xs].sort((x,y) => x-y)
  return (sorted[Math.floor(xs.length/2)] + sorted[Math.floor((xs.length-1)/2)]) / 2
}
function run(name, cli, n, format) {
  const file = part => resolve(root,'_build/bench',n+'-'+part+'.'+format)
  const args = ['--require',resolve(root,'scripts/peak.cjs'),resolve(root,cli),
    'check',file('before'),file('after'),'--format','json','--limit','20']
  const start = performance.now()
  const child = spawnSync(process.execPath,args,{encoding:'utf8',timeout:120000})
  const ms = Math.round(performance.now()-start)
  if (child.error) throw child.error
  if (child.status !== 0) {
    if (name==='baseline' && n===100000 && format==='xlsx' && child.status===2 &&
        /无法读取 XLSX|XML 超过处理上限/.test(child.stderr)) return null
    throw Error(child.stderr || 'CLI failed: '+child.signal)
  }
  const rss = Number(/peakKiB=(\d+)/.exec(child.stderr)?.[1])/1024
  assert(rss>0, 'Missing peak RSS')
  const r = JSON.parse(child.stdout)
  assert.equal(r.total,n)
  assert.equal(r.status,'sorted_permutation')
  assert.equal(r.order,'升序')
  assert.equal(r.same_multiset,true)
  assert.equal(r.change_count,n)
  assert.equal(r.link_count,n)
  assert.equal(r.ambiguous_count,0)
  assert.equal(r.other_count,n/50)
  assert.equal(r.other.length,20)
  assert.equal(r.changes.length,20)
  assert.equal(r.price_links.length,20)
  for (let i=0;i<20;i++) {
    const sku = String(i+1).padStart(8,'0')
    assert.equal(r.changes[i].sku,sku)
    assert.equal(r.changes[i].new_value, ((1001+i)/100).toFixed(2))
    assert.equal(r.price_links[i].from_sku,sku)
    assert.equal(r.price_links[i].to_sku,String(n-i).padStart(8,'0'))
    assert.equal(r.price_links[i].amount, r.changes[i].old_value)
    assert.equal(r.price_links[i].from_name, '商品'+(i+1))
    assert.equal(r.price_links[i].to_name, '商品'+(n-i))
    const edited = 100 * (1 + Math.floor(i/2))
    assert.equal(r.other[i].sku, String(edited).padStart(8,'0'))
    assert.equal(r.other[i].field, i%2 ? '备注' : '库存')
    assert.equal(r.other[i].new_value, i%2 ? '换包装,"新版"' : String(edited%500+1))
  }
  return {ms,rss:Math.round(rss*10)/10}
}
console.log(JSON.stringify({node:process.version,cpu:cpus()[0].model,runs}))
for (const n of sizes) {
  assert([10000,100000].includes(n))
  for (const format of formats) {
    assert(['csv','xlsx'].includes(format))
    const active = new Map()
    for (const [name,cli] of versions) {
      // One untimed validation pass per case warms the filesystem cache.
      if (run(name,cli,n,format)) active.set(name,[])
      else console.log(JSON.stringify({n,format,name,error:'baseline XLSX limit'}))
    }
    for (let i=0;i<runs;i++) {
      for (const [name,cli] of (i%2 ? [...versions].reverse() : versions)) {
        if (!active.has(name)) continue
        const sample = run(name,cli,n,format)
        assert(sample,'Unexpected failure after warm-up')
        active.get(name).push(sample)
      }
    }
    for (const [name,samples] of active) {
      console.log(JSON.stringify({n,format,name,median_ms:median(samples.map(s=>s.ms)),
        peak_MiB:Math.max(...samples.map(s=>s.rss)),samples}))
    }
  }
}
