import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const file = path => fileURLToPath(new URL('../' + path, import.meta.url))
const read = path => readFileSync(file(path), 'utf8')
const demo = Object.fromEntries(['baseline','suspect','local-sort','whole-rows-sorted','real-edit','duplicate-key']
  .map(id => [id, read('fixtures/' + id + '.csv')]))
demo.xlsx = ['baseline','suspect'].map(name =>
  readFileSync(file('fixtures/' + name + '.xlsx')).toString('base64'))
const core = read('_build/js/release/build/sheetguard.js')
const page = read('web/index.html')
  .replace('/*STYLE*/', () => read('web/style.css'))
  .replace('/*CORE*/', () => core.replaceAll('</script', '<\\/script'))
  .replace('/*DATA*/', () => JSON.stringify(demo).replaceAll('<', '\\u003c'))
  .replace('/*APP*/', () => read('web/app.js'))
writeFileSync(file('_build/SheetGuard.html'), page)
console.log(file('_build/SheetGuard.html'))
