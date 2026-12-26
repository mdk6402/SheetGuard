# SheetGuard 大表性能实测

每次从磁盘读取两份相同规模的五列表格，完成按 SKU 对齐、金额和重复次数校验、排序判断、错位连线、其他字段比较，输出每类前 20 条 JSON 明细。行数指**每份文件的数据行数**，表头另计。

| 每份表 | 格式 | 原版耗时 | 优化后耗时 | 耗时降幅 | 原版峰值内存 | 优化后峰值内存 |
| ---: | :--- | ---: | ---: | ---: | ---: | ---: |
| 1 万行 | CSV | 297 ms | 247 ms | 16.8% | 98.6 MiB | 80.9 MiB |
| 1 万行 | XLSX | 922 ms | 549 ms | 40.5% | 337.0 MiB | 104.0 MiB |
| 10 万行 | CSV | 1168 ms | 715 ms | 38.8% | 319.3 MiB | 285.7 MiB |
| 10 万行 | XLSX | 无法读取 | 3084 ms | — | — | 367.7 MiB |

[逐轮记录](results.jsonl)中 `baseline` 对应 [a8eff40](https://github.com/mdk6402/SheetGuard/commit/a8eff40b3ed0b92a9a5ac97ac92deee20104b989)，`current` 对应首次提交这份记录时的优化版。每个组合预跑 1 次后实测 5 次，新旧版本交替先后顺序。表中耗时采用中位数，峰值内存取 5 次中最高的 CLI 子进程 RSS。原版在 10 万行 XLSX 预跑时返回错误，未将失败耗时算作性能样本。

## 测量范围

- Windows，Intel Core i9-13900HX，16 GB 内存，Node.js v24.24.0，moon 0.1.20261218，moonc 1.0.0-rc3，JavaScript release 构建。
- 每轮从启动独立 Node 进程计时至退出，包含文件读取和 JSON 输出。`scripts/peak.cjs` 在进程退出时读取 `process.resourceUsage().maxRSS`。不含构建、生成数据、读回报告做断言、网页渲染或导出副本。预跑后文件可能命中系统缓存。
- 各行含 8 位带前导零的 SKU、中文商品名、精确到分的唯一标价、库存、备注。只把标价列从降序变成升序，所有商品都发生错位。每 100 行额外改一处库存和一处含逗号及双引号的备注。
- 每次运行都检查行数、判定、价格及次数、变更数、连线数、重复价格组数和其他字段改动数，并核对返回明细。10 万行数据应有 10 万次价格变更、10 万条唯一连线和 2000 项其他字段变更。
- 文件宽度、文本长度、压缩方式、机器和负载会影响结果。当前实现仍会在内存中保存表格和解压后的 XML。10 万行的结果仅适用于这组样例，更宽的工作表仍可能超过[读取上限](../README.md#excel-工作簿)。

## 发现及改动

这组 10 万行 XLSX 的单个工作表 XML 约 23.7 MiB，超过原版单部件 16 MiB 的限制。原版还会为完整工作表建立 XML 树。现在按行读取工作表，逐条处理共享字符串，读完即释放相应子树，导出时只保留价格列所需的单元格位置。单部件上限提高到 32 MiB，保留压缩包大小、总解压量、深度和节点数量限制。

CSV 解析按字段切片，只在遇到转义引号时还原内容。诊断和连线共享价格索引，对全部记录计数，仅为显示范围内的结果构建明细。`--limit 0` 仍会计算局部排序区间和重复价格组。导出按选中的 SKU 重新核对原始数据。

## 复现

在仓库根目录运行。生成器使用 Python 3.12 和 XlsxWriter，运行 SheetGuard 本身无需 Python。测试文件写入已忽略的 `_build/bench/`，重新生成会覆盖同名的合成文件。

```sh
moon build --release --target js --deny-warn
python -m pip install XlsxWriter==3.3.5
python scripts/bench.py
node scripts/bench.mjs
```

仅测一个组合可用 `node scripts/bench.mjs --format xlsx --rows 100000 --runs 5`。如需对照，在另一份检出的 `a8eff40` 代码中运行相同的 release 构建命令，将其 `_build/js/release/build/sheetguard.js` 复制为当前仓库的 `_build/bench/a8eff40.cjs`，再运行以下命令。

```sh
node scripts/bench.mjs --baseline _build/bench/a8eff40.cjs
```
