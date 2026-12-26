///|
fn show_result(file : String, report : Report) -> Unit {
  let verdict = match report.signal {
    InvalidKeys => "主键重复或两表键集不同，停止推断"
    Unchanged => "价格与商品仍对应"
    ValuesChanged => "价格值发生变化"
    SortedPermutation =>
      "价格集合和出现次数未变，出现单列排序迹象，需复核"
    Permutation => "只改变了价格归属，需复核"
  }
  println(
    "\{file}  \{verdict}（共 \{report.total} 条，价格变化 \{report.changes.length()} 条）",
  )
  let same = if report.same_multiset { "相同" } else { "不同" }
  println(
    "  价格及出现次数：\{same}，当前价格列：\{report.order}",
  )
  for change in report.changes {
    println(
      "  \{change.sku}  \{change.old_value} → \{change.new_value}（记录 \{change.old_record} → \{change.new_record}）",
    )
  }
}

///|
fn demo() -> Unit raise InputError {
  let base = load_column("fixtures/baseline.csv", 2)
  for
    file in [
      "suspect.csv", "whole-rows-sorted.csv", "real-edit.csv", "duplicate-key.csv",
    ] {
    let now = load_column("fixtures/" + file, 2)
    let report = analyze(base, now) catch {
      Invalid(reason) => {
        println("\{file}  \{reason}，停止推断")
        continue
      }
    }
    show_result(file, report)
  }
  if diagnose(
      load_column("fixtures/baseline.csv", 3),
      load_column("fixtures/suspect.csv", 3),
    ) ==
    ValuesChanged {
    println("库存另有数值修改，请单独保留。")
  }
}
