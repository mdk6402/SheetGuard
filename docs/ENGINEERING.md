# 技术与来源说明

SheetGuard 面向商品发布前的两版价目表复核。项目为原创应用，未移植第三方项目。发布单元为 `mdk6402/sheetguard`，使用 JavaScript 后端，提供可运行的命令行程序和离线网页构建入口。当前包没有为其他项目承诺稳定的库 API。

## 代码从哪里开始读

| 环节 | MoonBit 实现 | 验证方式 |
| --- | --- | --- |
| CSV、工作簿与金额 | [CSV](../csv.mbt)、[XLSX](../xlsx.mbt)、[XML](../xml.mbt)、[金额](../money.mbt) | 带引号换行、前导零、小数精度、溢出、公式与非法输入 |
| 归属判断 | [主键对齐与金额计数](../diagnosis.mbt)、[区间](../interval.mbt)、[其他字段](../compare.mbt) | 同价重复、整行排序、实际调价、主键冲突、局部变化 |
| 检索与连线 | [筛选](../filter.mbt)、[金额去向](../flow.mbt) | 检查商品改名和行序变化，重复金额不连单一来源 |
| 报告与副本 | [报告](../report.mbt)、[CSV 副本](../repair.mbt)、[工作簿副本](../xlsx_export.mbt) | 核对输出、其他列、未选择的工作表与原文件完整性 |
| 运行入口 | [命令行](../cli.mbt)、[Worker](../worker.mbt) | [端到端测试](../scripts/e2e.test.mjs)、[离线浏览器测试](../scripts/browser.cjs) |

CSV 和 XLSX 转成同一个表结构。主键按原文匹配，金额转为非负 Int64 分。按编号查到旧记录后，再按金额计数核对两表的多重集合。归属变了、金额次数相同且新列单调，才提示整列排序迹象。编号集合一致且顺序不变时，还可以判断局部单调区间。按散列表平均查找成本估算，处理 n 行、k 个共有字段的比较耗时随 n × k 增长。解析、文件解压和输出另计。

浏览器端的 JavaScript 负责文件选择、Worker 消息、虚拟滚动、SVG 绘制、报告排版和下载。Python 只在生成性能样表时使用。网页不加载远程脚本，复核不调用在线 AI 服务。

## 同类项目与差异

以下为验收准备阶段对 Mooncakes 公开项目说明的调研，未引入这些项目的源码或包。检索覆盖有限，无法据此断言生态中没有相似项目。

- [JingLan0v0/moonrow](https://mooncakes.io/docs/JingLan0v0/moonrow%400.1.0) 也可按键比较 CSV 快照。SheetGuard 在字段差异之上进一步核对价格重复次数、单调区间及唯一金额的去向。
- [moonbitlang/mbtexcel](https://mooncakes.io/docs/moonbitlang/mbtexcel%400.4.0) 提供通用 Excel 读写。[bobzhang/spreadsheet](https://mooncakes.io/docs/bobzhang/spreadsheet) 提供浏览器电子表格。SheetGuard 只支持受限工作表，围绕错列证据、人工确认和保留非价格修改设计。
- [Kleinrat/frictionless](https://mooncakes.io/docs/Kleinrat/frictionless%400.25.0) 提供表格模式、校验和对账。这里关注的具体风险是每个单价都合法且表内总和不变，商品却可能拿到了别人的价格。

## 来源、许可证和 AI 使用

- [项目代码](../LICENSE)采用 MIT 许可证，署名 mdk6402。核心依赖是 [MoonBit 标准库](https://github.com/moonbitlang/core)，包括 JSON、UTF-8、Base64 与实验性 archive/zip。离线构建产物随附所用工具链的标准库 LICENSE 和 NOTICE。
- [样表](../fixtures/)均为合成商品数据，未使用真实商户记录。两份 XLSX 测试文件由 [XlsxWriter](https://github.com/jmcnamara/XlsxWriter) 和 [openpyxl](https://openpyxl.readthedocs.io/) 生成。大表由 [生成脚本](../scripts/bench.py)按规则生成。截图来自实际运行的合成样例。
- [Node.js](https://nodejs.org/) 运行构建和测试脚本。[Playwright](https://playwright.dev/) 与 Chromium 用于可选的离线浏览器回归。以上开发工具不随网页分发。
- 本项目使用 Codex 辅助方案设计、代码实现、调试、测试、性能优化、文档及演示准备。可从[变更记录](../CHANGELOG.md)追踪工作，用 [README](../README.md) 中的命令独立重跑验证。自动化结果不能证明业务调价意图。使用者须自行确认基准版本、调价记录和要恢复的商品。
