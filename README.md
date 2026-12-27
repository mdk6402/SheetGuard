# SheetGuard

[![构建与测试](https://github.com/mdk6402/SheetGuard/actions/workflows/check.yml/badge.svg)](https://github.com/mdk6402/SheetGuard/actions/workflows/check.yml)

商品价格表按单列排序后，价格总和可能分毫不差，商品却挂上了别人的价格。SheetGuard 根据商品编号比较两份价目表，列出价格归属的变化，帮助运营在发布前判断哪些商品需要复核。

MoonBit 命令行工具只读检查两份本地 CSV 或 XLSX。离线网页还可在人工确认后导出修复副本。两种方式都不会改写原文件。

## 评审入口

[65 秒操作视频](https://github.com/mdk6402/SheetGuard/raw/refs/heads/main/docs/SheetGuard-demo.mp4) / [三分钟演示](docs/DEMO.md) / [实现、同类项目与 AI 使用说明](docs/ENGINEERING.md) / [更新记录](CHANGELOG.md) / [基准测试](benchmarks/README.md)

[GitHub Actions](https://github.com/mdk6402/SheetGuard/actions/workflows/check.yml) 成功运行后，可在本次运行的 Artifacts 区下载 SheetGuard-offline。解压后双击 SheetGuard.html，无需启动服务器。也可以按下文从源码构建。

![从电脑包到收纳包的 69 元价格连线](docs/images/flow.png)

## 快速体验

安装 [MoonBit 工具链](https://www.moonbitlang.com/download/) 和 Node.js 24，在仓库根目录执行以下命令。默认构建目标是 JavaScript。

```sh
moon run .
moon test
moon run . -- check fixtures/baseline.csv fixtures/suspect.csv --key SKU --price 标价_元
```

[基准表](fixtures/baseline.csv)里，电脑包的价格是 69 元，[待复核表](fixtures/suspect.csv)里却成了 35 元。两份表的标价总和都是 394 元。运行示例可以看到 5 个商品的价格发生变化，另有 S02 库存从 8 改为 16、S06 备注新增“换包装”。工具会对两表共有的其他列按 SKU 比较原始文本，单独列出变化。仅一表存在的列会标记为未比较。

| 对照文件 | 应看到的判断 |
| --- | --- |
| [suspect.csv](fixtures/suspect.csv) | S01、S02、S03、S04、S06 的标价归属改变，标价列呈升序 |
| [local-sort.csv](fixtures/local-sort.csv) | 最小候选范围为记录 4–6，区间内价格升序 |
| [whole-rows-sorted.csv](fixtures/whole-rows-sorted.csv) | 整行重新排列，商品和价格依然对应 |
| [real-edit.csv](fixtures/real-edit.csv) | 标价值发生变化，不能仅用排序解释 |
| [duplicate-key.csv](fixtures/duplicate-key.csv) | 编号重复，停止推断 |

添加 `--format json` 可输出机器可读的报告，金额使用两位小数字符串。`status` 区分 `unchanged`、`values_changed`、`permutation` 和 `sorted_permutation`。输入错误写入标准错误流，检查成功返回 0，即使有待复核项。两种报告每类默认显示 20 条明细，`--limit 0` 仅显示摘要，最多可设 10000。文本模式会列出省略数量，JSON 中的计数为截断前的总数。明细可能包含业务信息，请勿直接公开日志。

## Excel 工作簿

无需安装 Excel 或手动转换文件。命令行和网页都支持两份 XLSX，也可以与 CSV 混用。试试 [历史工作簿](fixtures/baseline.xlsx) 和 [当前工作簿](fixtures/suspect.xlsx)。

```sh
moon run . -- check fixtures/baseline.xlsx fixtures/suspect.xlsx --sheet 价目表
moon run . -- check fixtures/baseline.xlsx fixtures/suspect.xlsx --before-sheet "编号 & 小数" --after-sheet "编号 & 小数"
moon run . -- check fixtures/baseline.csv fixtures/suspect.xlsx --after-sheet 价目表
```

- 工作簿只有一张工作表时命令行自动选取。多表时用 `--sheet` 指定同名表，或分别选表。网页可在样例中选择“XLSX · 多工作表”，切换工作表后重新复核。
- 首个非空行为表头，忽略全空行，报告显示逻辑记录号。支持共享字符串、内嵌文字、富文本内容、稀疏列和简单的纯零补位格式（如 `000`）。其他数字使用工作簿的底层值，不按日期、百分比等显示格式换算。长编号应存为文本。
- 选中的表若含公式、错误值或合并单元格会中止复核，不执行公式或读取其缓存结果。不支持 XLS、XLSM、加密文件。XLSX 限 16 MiB，解压总量限 48 MiB，单部件限 32 MiB。工作表按行、共享字符串按条处理，这两类 XML 每个部件最多 350 万个元素。解析器同时保留的树及其他 XML 部件各限 40 万个元素。表格最多 1024 列和 100 万个单元格。
- XLSX 的 ZIP 解压、XML 读取与修复由 MoonBit 实现，使用标准库实验包 `archive/zip`。两份合成工作簿分别由 XlsxWriter 和 openpyxl 生成，仅供测试，不是运行时依赖。

## 离线网页

运行以下命令后，双击 `_build/SheetGuard.html`。页面内含相同的 MoonBit 检测引擎与 CSV、XLSX 合成对照样例。选择自己的两份文件后，确认列名并点击“开始复核”。读取、解析、比对与导出均在本机 Web Worker 中执行，无需服务器。切换工作表时复用已打开的工作簿，变更列名后可直接重新复核。点击“清空数据”或换一组文件，会终止旧任务并释放其缓存。请使用支持 Web Worker 的现代浏览器。

网页将复核结论、商品与变更计数、明细分区显示。窄屏上复核完成后自动收起设置，点击“展开设置”可换表或调整列名。

选好文件后，“准备数据”显示读取和解析进度。确认列名，点击“开始复核”后，“分析数据”依次显示金额读取、主键匹配、价格核对、其他字段比对和报告汇总等步骤。百分比按处理阶段与解析位置估算，不代表剩余时间。复核结果中的分析用时从点击开始算起，不含选文件和解析时间。处理中可点击“取消并清空”终止任务。

“价格变化”“其他修改”和“预览价格修复”支持虚拟滚动。滚动条可直接拖至末尾，底部显示当前位置和总数。网页按需从后台读取明细，滚动离开后再返回仍会保留勾选。全选覆盖全部价格变化，包括屏幕外的行。长字段悬停可查看完整值。

```sh
moon build --release --target js
node scripts/build-web.mjs
```

### 搜索与筛选

在“价格变化”和“其他修改”中搜索商品编号、商品名、历史值或当前值。支持部分匹配，英文字母不区分大小写。商品名从两版的“商品”“商品名称”“品名”或“Product”列读取。价格可按上涨或下降筛选，其他修改可按字段筛选。关键词和下拉条件同时生效，范围覆盖该类全部明细。

切换两个明细标签时保留关键词，点击“重置”清除条件。筛选不改变汇总数字、价格错位图或修复范围。修复预览始终展示全部价格变化，默认不勾选。

需要分发离线包时，再运行 `node scripts/bundle.mjs`。脚本打印新建的输出目录，内含网页、合成样表与许可证。

### 价格错位图

打开默认样例，沿连线从历史表读到当前表。69.00 元原来属于 S01 电脑包，现在对应 S04 收纳包。悬停、点击或用 Tab 聚焦任一端，可以突出对应金额、商品和两版记录号。“价格变化”则按同一 SKU 查看新旧标价。每页最多展示 8 对完整连线。

- 只在两表价格及次数一致时生成连线。连线表示同一金额在两表的归属，不证明发生过误操作。
- 同价商品可能有多个来源。切换到“重复价格”样例，19.90 元会单独列出，不会画出猜测的连线。未改价的商品也参与出现次数统计。
- 整行重排和数值改变时只显示明细。命令行 JSON 的 `price_links` 与 `ambiguous_prices` 提供相同证据，`--limit` 分别约束各列表，`link_count` 和 `ambiguous_count` 为未截断的总数。

### 导出复核报告

成功复核后点击“导出复核报告”。导出始终基于所选两份原表的完整比对，不受搜索、筛选、错位图页码或修复勾选影响。生成和下载均在本机完成。报告含文件名、工作表名、所选列、导出时间、复核结论和业务数据，请妥善保管。

- HTML 适合阅读和打印，每类明细最多 50 项，超出时注明总数和截断范围。打开下载的文件可通过浏览器打印或另存为 PDF。
- JSON 保留所有明细，包括唯一金额连线、重复价格分组和未比较列。顶层字段与命令行 JSON 报告对应，另含 `meta` 元数据。金额保持两位小数字符串，商品编号保留前导零。

### 修复副本

价格及次数不变且归属发生变化时，点击“预览价格修复”，逐项核对当前价和拟恢复价。默认不选任何商品。确认选择后按当前表的格式下载独立副本。CSV 输出为 UTF-8。XLSX 保留工作簿，替换所选价格单元格并保留其样式，下载前重新解析校验。其他工作表不参与复核，其内容（包括公式）原样保留。副本保留当前表的列顺序、行顺序和其他字段内容，按主键从历史表取回选中的标价。部分恢复可能改变价格分布，请在发布前用历史表再复核一次。编号含前导零时，导入电子表格请指定编号列为文本。

如果主键异常或价格及次数不同，则不提供修复。为降低电子表格公式风险，CSV 副本中字段以等号、加减号或 @ 等字符开头时会阻止导出，普通文本也可能触发此限制。取消预览不会下载文件。

## Windows 环境

如果其他程序附带的旧版 Node.js 排在 PATH 前面，在项目根目录运行 `./scripts/activate.ps1`，让当前 PowerShell 窗口优先选用 Node.js 24。若 24 版尚未加入 PATH，可将其 node.exe 的完整路径写入本机的 `private/node24.txt`。脚本仅调整当前窗口。已验证 MoonBit 0.1.20261218、moonc 1.0.0-rc3 和 Node.js 24.24.0。

## 如何判断

1. 按 SKU 对齐两版记录，编号按文本比较，保留前导零。空白编号、重复编号或增删商品会停止推断，`check` 指出异常所在记录。报告按当前表顺序列出每个改价商品的两版记录号和金额，记录号从表头 1 开始。
2. 对比同一商品的标价。如果归属发生改变，再比较所有价格及各自出现的次数。
3. 保留当前表顺序，报告升序、降序、非单调或全部相同。只有价格与出现次数均未变、归属改变且当前价格列单调时才提示整列排序迹象。刻意调换价格也可能产生相同现象，因此只提示复核。

[diagnosis.mbt](diagnosis.mbt) 实现判定，[io.mbt](io.mbt) 读取样表，[main.mbt](main.mbt) 展示结果。[测试](diagnosis_wbtest.mbt) 覆盖重复价格、主键异常和整行重排。完整示例变化记录见 [expected.json](fixtures/expected.json)。

## 大表性能

在 i9-13900HX、Node.js 24 上对比两份各 10 万行、5 列的合成价目表，命令行 5 次实测的中位耗时为 CSV **715 毫秒**、XLSX **3.084 秒**。每类输出 20 条明细，统计覆盖全部记录。详见[万行与十万行的对照结果、峰值内存和复现方法](benchmarks/README.md)。

## 复现验证

从仓库根目录运行以下检查。端到端测试直接调用编译后的 JavaScript，对照合成样例验证报告，并逐字节比较两份输入文件在检查前后的内容。

```sh
moon fmt --check
moon check --deny-warn
moon test --deny-warn
moon build --release --target js --deny-warn
node scripts/build-web.mjs
node --test scripts/e2e.test.mjs
```

如已安装 Playwright 和 Chromium，可运行 `node scripts/browser.cjs` 检查离线网页。按[性能测试说明](benchmarks/README.md)生成样表后，加 `--large` 可覆盖十万行 CSV、XLSX 和任务切换。

## 支持范围

`check` 分别按表头匹配主键和价格，列顺序可不同。默认列名为 `SKU`、`标价_元`，可使用 `--key` 与 `--price` 指定。解析失败时返回非零退出码。CSV 使用 UTF-8（可带 BOM），支持逗号分隔、CRLF、引号内逗号与换行、双引号转义和末尾空字段。跳过空行。表头须非空且唯一，字段数须与表头一致。带换行的字段仍计作一条记录。金额按整数分比较。`69`、`69.0` 和 `69.00` 等值。拒绝负数、千分位、空金额、超过两位的小数或超出 Int64 分值范围的输入。需要可信的历史版本。

当两版 SKU 顺序相同、价格和重复次数一致、整列不单调时，检查首末变更之间的连续区间。若区间单调则标出最小候选范围（JSON 中的 `interval`）。实际选区可能更大，不推断多段操作。

## 许可证

[MIT](LICENSE) © 2026 mdk6402
