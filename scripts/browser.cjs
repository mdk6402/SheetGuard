// Optional browser regression test. Run after build-web.mjs, with Playwright
// and Chromium installed. --large uses the files from scripts/bench.py.
const { chromium } = require('playwright')
const assert = require('node:assert/strict')
const { resolve } = require('node:path')
const { pathToFileURL } = require('node:url')
const { readFileSync } = require('node:fs')
const file = path => resolve(__dirname,'..',path)
const large = process.argv.includes('--large')

async function check(page) {
  const issues = []
  const workers = []
  page.on('pageerror',error => issues.push(error.message))
  page.on('console',msg => { if (msg.type() === 'error') issues.push(msg.text()) })
  page.on('worker',worker => workers.push(worker))
  page.on('request',req => { if (/^https?:/.test(req.url())) issues.push('network: '+req.url()) })
  const waitFor = (id,text) => page.waitForFunction(([id,text]) => {
    const el = document.getElementById(id)
    return el.getClientRects().length && el.textContent.includes(text)
  },[id,text])
  const demo = value => page.selectOption('#demo',value)
  page.setDefaultTimeout(15000)
  await page.goto(pathToFileURL(file('_build/SheetGuard.html')).href)
  await waitFor('count','5').catch(e => { throw Error(issues.join('\n') || e.message) })
  assert(workers.length && workers[0].url().startsWith('blob:'))
  assert.equal(await page.locator('#tracks path').count(),5)
  await demo('duplicate-key')
  await waitFor('empty','重复')
  await demo('xlsx')
  await waitFor('count','5')
  await page.selectOption('#currentSheet','调价记录')
  await waitFor('empty','公式')
  await page.selectOption('#currentSheet','价目表')
  await page.click('#run')
  await waitFor('count','5')
  for (const type of ['xlsx','csv']) {
    if (type === 'csv') {
      await demo('suspect')
      await waitFor('count','5')
    }
    await page.click('#preview')
    await page.check('#all')
    const [download] = await Promise.all([page.waitForEvent('download'),page.click('#save')])
    assert(download.suggestedFilename().endsWith('.'+type))
    const bytes = readFileSync(await download.path())
    if (type === 'xlsx') assert.equal(bytes.toString('ascii',0,2),'PK')
    else assert(bytes.toString('utf8').includes('"S01","电脑包","69"'))
  }
  console.log('PASS: offline worker, switching sheets, errors and both downloads')
  if (large) {
    for (const format of ['csv','xlsx']) {
      const input = side => file('_build/bench/100000-'+side+'.'+format)
      await page.click('#clear')
      await page.setInputFiles('#old',input('before'))
      const start = Date.now()
      await page.evaluate(() => {
        window.framesSeen = 0
        requestAnimationFrame(function tick() { window.framesSeen++; requestAnimationFrame(tick) })
      })
      await page.setInputFiles('#current',input('after'))
      await page.click('#run',{timeout:60000})
      await waitFor('count','100000')
      const frames = await page.evaluate(() => window.framesSeen)
      assert(frames > 2)
      assert.equal(await page.textContent('#edits'),'2000')
      console.log(format, '100k pair to report:',Date.now()-start,'ms, frames:',frames)
    }
    await page.click('#run')
    await page.click('#clear')
    await waitFor('empty','请选择两份')
    await demo('real-edit')
    await waitFor('count','1')
    assert.equal(await page.textContent('#total'),'6')
    console.log('PASS: replace a running task')
  }
  assert.deepEqual(issues,[])
}
;(async () => {
  const browser = await chromium.launch()
  try { await check(await browser.newPage({offline:true})) }
  finally { await browser.close() }
})().catch(e => { console.error(e); process.exitCode = 1 })
