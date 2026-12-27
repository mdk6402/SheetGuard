# SheetGuard 更新记录

## 0.1.0

首个可复现版本。下面按功能列出实际提交，完整记录见 [GitHub 提交历史](https://github.com/mdk6402/SheetGuard/commits/main/)。

### 2026-12-26

- [最初原型](https://github.com/mdk6402/SheetGuard/commit/a735cbb)按主键对照合成商品表，随后加入外部文件、列名选择、[主键校验](https://github.com/mdk6402/SheetGuard/commit/63b8b6f)、CSV 转义和[整数分金额](https://github.com/mdk6402/SheetGuard/commit/2b179eb)。
- [价格次数与排序方向](https://github.com/mdk6402/SheetGuard/commit/bcccb1e)、[其他字段修改](https://github.com/mdk6402/SheetGuard/commit/364b389)和 [JSON 报告](https://github.com/mdk6402/SheetGuard/commit/59dc8c1)支持独立复核。加入[持续集成](https://github.com/mdk6402/SheetGuard/commit/ea5518e)及 MIT 许可证。
- [离线页面](https://github.com/mdk6402/SheetGuard/commit/daae4ca)、[局部区间](https://github.com/mdk6402/SheetGuard/commit/7dc9203)、[CSV 修复副本](https://github.com/mdk6402/SheetGuard/commit/d5a6364)、[XLSX 工作表](https://github.com/mdk6402/SheetGuard/commit/e16762d)与[价格错位图](https://github.com/mdk6402/SheetGuard/commit/a8eff40)形成从判断到确认的操作流程。
- [大表性能修正](https://github.com/mdk6402/SheetGuard/commit/b02a854)解决 10 万行样例工作表超限，按行消费 XML，按输出上限构建命令行明细。保留[对照数据](benchmarks/results.jsonl)。

### 2026-12-27

- [Web Worker](https://github.com/mdk6402/SheetGuard/commit/1fe6fc4)、[虚拟滚动](https://github.com/mdk6402/SheetGuard/commit/412f81a)和[处理进度](https://github.com/mdk6402/SheetGuard/commit/717c5d0)使大表能在后台分析，网页可复核末行。
- [响应式界面](https://github.com/mdk6402/SheetGuard/commit/c2051fc)、[完整明细检索](https://github.com/mdk6402/SheetGuard/commit/f14d2d7)和[两种报告](https://github.com/mdk6402/SheetGuard/commit/d9b48ec)区分筛选视图与完整证据。
- 增加可复现的[演示步骤](docs/DEMO.md)、[工程说明](docs/ENGINEERING.md)、离线包构建和发布文件检查。
