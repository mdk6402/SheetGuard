///|
fn show_result(file : String, diff : Comparison) -> Unit {
  let report = diff.report
  let verdict = match report.signal {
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
  for field in diff.skipped {
    println("  未比较：\{field}")
  }
  if !diff.other.is_empty() {
    println(
      "  其他字段变化 \{diff.other.length()} 项，请单独复核并保留：",
    )
    for edit in diff.other {
      println(
        "  \{edit.sku}  \{edit.field}  「\{edit.old_value}」→「\{edit.new_value}」",
      )
    }
  }
}

///|
fn demo() -> Unit raise InputError {
  let base = load_table("fixtures/baseline.csv")
  let opts = options([][:])
  for
    file in [
      "suspect.csv", "whole-rows-sorted.csv", "real-edit.csv", "duplicate-key.csv",
    ] {
    let now = load_table("fixtures/" + file)
    let result = compare_tables(base, now, opts, "baseline.csv", file) catch {
      Invalid(reason) => {
        println("\{file}  \{reason}，停止推断")
        continue
      }
    }
    show_result(file, result)
  }
}
