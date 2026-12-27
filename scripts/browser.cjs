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
  async function report(format) {
    await page.click('#exportReport')
    if (format === 'json') await page.check('#formatJson')
    const [download] = await Promise.all([
      page.waitForEvent('download',{timeout:60000}),page.click('#downloadReport')
    ])
    assert(download.suggestedFilename().endsWith('.'+format))
    const text = readFileSync(await download.path(),'utf8')
    return format === 'json' ? JSON.parse(text) : text
  }
  const demo = value => page.selectOption('#demo',value)
  page.setDefaultTimeout(15000)
  await page.goto(pathToFileURL(file('_build/SheetGuard.html')).href)
  await waitFor('count','5').catch(e => { throw Error(issues.join('\n') || e.message) })
  assert(workers.length && workers[0].url().startsWith('blob:'))
  assert.equal(await page.locator('#tracks path').count(),5)
  for (const width of [390,900,1280]) {
    await page.setViewportSize({width,height:850})
    assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
    const from = await page.locator('#historical button').first().boundingBox()
    const to = await page.locator('#present button').first().boundingBox()
    assert(from.x+from.width < to.x)
  }
  await page.locator('#historical button').nth(1).focus()
  await waitFor('flowHint','S02')
  await page.click('#prices')
  await page.fill('#query','电脑包')
  await waitFor('matches','匹配 1 / 5')
  await waitFor('rows','S01')
  await page.selectOption('#direction','up')
  await waitFor('matches','没有匹配项')
  await page.click('#resetFilters')
  await page.selectOption('#direction','down')
  await waitFor('matches','匹配 2 / 5')
  await waitFor('rows','S03')
  assert.deepEqual(await page.locator('#rows [data-index] td:first-child').allTextContents(),['S01','S03'])
  await page.click('#others')
  await page.selectOption('#field','备注')
  await waitFor('rows','换包装')
  await waitFor('matches','匹配 1 / 2')
  const printed = await report('html')
  assert(printed.includes('价格表复核报告') && printed.includes('换包装'))
  const full = await report('json')
  assert.equal(full.changes.length,5)
  assert.equal(full.other.length,2)
  assert.equal(full.meta.before,'baseline.csv')
  assert.equal(full.meta.price,'标价_元')
  await page.click('#preview')
  await page.waitForSelector('#pick input')
  assert.equal(await page.locator('#pick input').count(),5)
  await page.click('#cancel')
  await demo('duplicate-key')
  await waitFor('empty','重复')
  assert(await page.isHidden('#preview'))
  assert(await page.isHidden('#exportReport'))
  assert(await page.isHidden('#processing'))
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
  await page.setViewportSize({width:390,height:844})
  await page.click('#run')
  await waitFor('count','5')
  assert(await page.isHidden('#setup'))
  await page.click('#toggleSetup')
  assert(await page.isVisible('#setup'))
  await page.setViewportSize({width:1280,height:800})
  console.log('PASS: offline worker, switching sheets, errors and both downloads')
  if (large) {
    async function scroll(box,body,index) {
      await page.locator('#'+box).evaluate((el,i) => { el.scrollTop = i*44 },index)
      const row = page.locator('#'+body+' tr[data-index="'+index+'"]')
      await row.waitFor()
      const count = await page.locator('#'+body+' tr[data-index]').count()
      assert(count < 32,'too many DOM rows: '+count)
      assert(await row.evaluate(el => {
        const outer = el.closest('.scroll').getBoundingClientRect()
        const pos = el.getBoundingClientRect()
        return pos.height === 44 && pos.top >= outer.top && pos.bottom <= outer.bottom+1
      }),'wrong virtual position for '+index)
      return row
    }
    await page.evaluate(() => {
      window.framesSeen = 0
      requestAnimationFrame(function tick() { window.framesSeen++; requestAnimationFrame(tick) })
    })
    for (const format of ['csv','xlsx']) {
      const input = side => file('_build/bench/100000-'+side+'.'+format)
      await page.click('#clear')
      await page.setInputFiles('#old',input('before'))
      const start = Date.now()
      await page.evaluate(() => {
        window.framesSeen = 0
        window.historyOfProgress = []
        window.observer?.disconnect()
        const bar = document.getElementById('progress')
        window.observer = new MutationObserver(() => {
          window.historyOfProgress.push({
            title:document.getElementById('processTitle').textContent,
            label:document.getElementById('stage').textContent,
            value:bar.value
          })
        })
        window.observer.observe(bar,{attributes:true,attributeFilter:['value']})
      })
      await page.setInputFiles('#current',input('after'))
      await page.click('#run',{timeout:60000})
      await waitFor('count','100000')
      const events = await page.evaluate(() => window.historyOfProgress)
      for (const title of ['准备数据','分析数据']) {
        const values = events.filter(x=>x.title===title).map(x=>x.value)
        assert.equal(values[0],0)
        assert.equal(values.at(-1),100)
        assert.deepEqual(values,[...values].sort((a,b)=>a-b))
        assert(new Set(values).size >= (title === '准备数据' ? 20 : 7))
      }
      assert(events.some(x=>x.label==='按主键匹配商品'))
      assert(events.some(x=>x.label==='核对其他字段'))
      assert(await page.isHidden('#processing'))
      await waitFor('tag','分析用时')
      const frames = await page.evaluate(() => window.framesSeen)
      assert(frames > 2)
      assert.equal(await page.textContent('#edits'),'2000')
      console.log(format, '100k pair to report:',Date.now()-start,'ms, frames:',frames)
      await page.click('#next')
      await waitFor('pageNo','2 / 12500')
      await waitFor('flowHint','00000009')
      await page.click('#prices')
      await waitFor('rows','00000001')
      for (const i of [50000,99999,0,99999]) {
        const row = await scroll('detailTable','rows',i)
        assert.equal(await row.locator('td').first().textContent(),String(i+1).padStart(8,'0'))
      }
      await waitFor('foot','100000 项')
      await page.fill('#query','商品123')
      await page.fill('#query','商品100000')
      await waitFor('matches','匹配 1 / 100000')
      await waitFor('rows','00100000')
      assert.equal(await page.locator('#rows tr[data-index]').count(),1)
      if (format === 'xlsx') {
        const summary = await report('html')
        assert(summary.includes('前 50 / 共 100000 项'))
        assert(summary.includes('价目表'))
        const exported = await report('json')
        assert.equal(exported.changes.length,100000)
        assert.equal(exported.changes.at(-1).sku,'00100000')
        assert.equal(exported.price_links.length,100000)
        assert.equal(exported.price_links.at(-1).to_sku,'00000001')
        assert.equal(exported.other.length,2000)
        assert.equal(exported.meta.after_sheet,'价目表')
        console.log('PASS: HTML preview and full 100k JSON independent of active search')
      }
      await page.click('#resetFilters')
      await waitFor('rows','00000001')
      if (format === 'csv') {
        await page.setViewportSize({width:390,height:844})
        await scroll('detailTable','rows',50000)
        assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
        await page.setViewportSize({width:1280,height:800})
      }
      await page.click('#others')
      await waitFor('rows','00000100')
      const last = await scroll('detailTable','rows',1999)
      assert.equal(await last.locator('td').last().textContent(),'换包装,"新版"')
      await page.click('#preview')
      await page.check('#pick [aria-label="恢复 00000001"]')
      await scroll('pickTable','pick',99999)
      await page.check('#pick [aria-label="恢复 00100000"]')
      await waitFor('warning','将恢复 2 项')
      await scroll('pickTable','pick',0)
      assert(await page.isChecked('#pick [aria-label="恢复 00000001"]'))
      await page.check('#all')
      await page.uncheck('#pick [aria-label="恢复 00000001"]')
      await scroll('pickTable','pick',99999)
      assert(await page.isChecked('#pick [aria-label="恢复 00100000"]'))
      await waitFor('warning','将恢复 99999 项')
      if (format === 'csv') {
        const [download] = await Promise.all([page.waitForEvent('download'),page.click('#save')])
        const csv = readFileSync(await download.path(),'utf8')
        assert(csv.includes('"00000001","商品1","10.01"'))
        assert(csv.includes('"00100000","商品100000","10.01"'))
      } else await page.click('#cancel')
      console.log('PASS: bounded DOM, last price and edit, selection across windows')
    }
    await page.click('#clear')
    await page.setInputFiles('#old',file('_build/bench/100000-before.xlsx'))
    await page.setInputFiles('#current',file('_build/bench/100000-after.xlsx'))
    await page.waitForFunction(() => {
      const bar = document.getElementById('progress')
      return bar.getClientRects().length && bar.value >= 25 && bar.value < 100
    })
    await page.click('#stop')
    await waitFor('empty','请选择两份')
    assert(await page.isHidden('#processing'))
    assert(await page.isDisabled('#run'))
    await demo('real-edit')
    await waitFor('count','1')
    assert.equal(await page.textContent('#total'),'6')
    console.log('PASS: progress stages, cancellation and replacement')
  }
  assert.deepEqual(issues,[])
}
;(async () => {
  const browser = await chromium.launch()
  try { await check(await browser.newPage({offline:true})) }
  finally { await browser.close() }
})().catch(e => { console.error(e); process.exitCode = 1 })
