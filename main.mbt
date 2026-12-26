///|
fn display(value : String) -> String {
  let out = StringBuilder()
  for c in value {
    if c == '\n' {
      out.write_string("\\n")
    } else if c == '\r' {
      out.write_string("\\r")
    } else if c.to_int() < 32 || (c.to_int() >= 127 && c.to_int() <= 159) {
      out.write_char('�')
    } else {
      out.write_char(c)
    }
  }
  out.to_string()
}

///|
fn omitted(total : Int32, limit : Int32) -> Unit {
  if total > limit {
    println("  已省略 \{total-limit} 条，可用 --limit 调整。")
  }
}

///|
fn show_result(file : String, diff : Comparison, limit : Int32) -> Unit {
  let report = diff.report
  let verdict = match report.signal {
    Unchanged => "价格与商品仍对应"
    ValuesChanged => "价格值发生变化"
    SortedPermutation =>
      "价格集合和出现次数未变，出现单列排序迹象，需复核"
    Permutation => "只改变了价格归属，需复核"
  }
  println(
    "\{display(file)}  \{verdict}（共 \{report.total} 条，价格变化 \{report.changes.length()} 条）",
  )
  let same = if report.same_multiset { "相同" } else { "不同" }
  println(
    "  价格及出现次数：\{same}，当前价格列：\{report.order}",
  )
  if report.interval is Some(area) {
    println(
      "  疑似局部\{area.order}：记录 \{area.first_record}–\{area.last_record}，仅为最小候选范围。",
    )
  }
  for i, change in report.changes {
    if i >= limit {
      break
    }
    println(
      "  \{display(change.sku)}  \{change.old_value} → \{change.new_value}（记录 \{change.old_record} → \{change.new_record}）",
    )
  }
  omitted(report.changes.length(), limit)
  for i, field in diff.skipped {
    if i >= limit {
      break
    }
    println("  未比较：\{display(field)}")
  }
  omitted(diff.skipped.length(), limit)
  if !diff.other.is_empty() {
    println(
      "  其他字段变化 \{diff.other.length()} 项，请单独复核并保留：",
    )
    for i, edit in diff.other {
      if i >= limit {
        break
      }
      println(
        "  \{display(edit.sku)}  \{display(edit.field)}  「\{display(edit.old_value)}」→「\{display(edit.new_value)}」",
      )
    }
    omitted(diff.other.length(), limit)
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
        println("\{display(file)}  \{display(reason)}，停止推断")
        continue
      }
    }
    show_result(file, result, opts.limit)
  }
}
