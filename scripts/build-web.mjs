import { Script } from 'node:vm'
import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const file = path => fileURLToPath(new URL('../' + path, import.meta.url))
const read = path => readFileSync(file(path), 'utf8')
const demo = Object.fromEntries(['baseline','suspect','duplicate-price-before','duplicate-price-after','local-sort','whole-rows-sorted','real-edit','duplicate-key']
  .map(id => [id, read('fixtures/' + id + '.csv')]))
demo.xlsx = ['baseline','suspect'].map(name =>
  readFileSync(file('fixtures/' + name + '.xlsx')).toString('base64'))
const core = read('_build/js/release/build/sheetguard.js')
const worker = core + '\n;\n' + read('web/report.js') + '\n;\n' + read('web/worker.js')
new Script(worker)
const page = read('web/index.html')
  .replace('/*STYLE*/', () => read('web/style.css'))
  .replace('/*WORKER*/', () => JSON.stringify(worker).replaceAll('<', '\\u003c'))
  .replace('/*CLIENT*/', () => read('web/client.js'))
  .replace('/*DATA*/', () => JSON.stringify(demo).replaceAll('<', '\\u003c'))
  .replace('/*VIRTUAL*/', () => read('web/virtual.js'))
  .replace('/*FLOW*/', () => read('web/flow.js'))
  .replace('/*DOWNLOAD*/', () => read('web/download.js'))
  .replace('/*APP*/', () => read('web/app.js'))
// Syntax-check the exact inline scripts generated for offline use before shipping.
for (const [,script] of page.matchAll(/<script>([\s\S]*?)<\/script>/g)) {
  new Script(script)
}
writeFileSync(file('_build/SheetGuard.html'), page)
console.log(file('_build/SheetGuard.html'))
