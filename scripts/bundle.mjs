// Assemble only explicit, redistributable files inside a fresh output folder.
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, writeFileSync } from 'node:fs'
import { homedir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../', import.meta.url))
const core = join(process.env.MOON_HOME || join(homedir(),'.moon'),'lib','core')
const out = mkdtempSync(join(root,'_build','offline-'))
const copy = (src,name) => copyFileSync(src,join(out,name))
if (!existsSync(join(root,'_build/SheetGuard.html'))) throw Error('Run node scripts/build-web.mjs first.')
copy(join(root,'_build/SheetGuard.html'),'SheetGuard.html')
copy(join(root,'LICENSE'),'LICENSE')
for (const name of ['LICENSE','NOTICE']) copy(join(core,name),'MoonBit-core-'+name+'.txt')
mkdirSync(join(out,'fixtures'))
for (const ext of ['csv','xlsx']) {
  for (const id of ['baseline','suspect']) {
    const name = 'fixtures/'+id+'.'+ext
    copy(join(root,name),name)
  }
}
writeFileSync(join(out,'README.txt'),`SheetGuard 0.1.0

解压后双击 SheetGuard.html。浏览器需支持 Web Worker。文件只在本机处理。
从“价格列被单独排序”开始。6 件商品中应有 5 件价格变化，另有 2 项其他修改。
沿 69 元的连线核对 S01 与 S04。选择“整行重新排序”，应显示 0 条价格变化。
如要复查副本，使用 fixtures/baseline.csv 与下载的副本作对照。
Excel 样例请选择“价目表”。所有示例均为合成数据。

完整演示与源码 https://github.com/mdk6402/SheetGuard
项目许可证见 LICENSE。网页包含 MoonBit 标准库编译产物，随附标准库许可证及声明。
`)
console.log(out)
