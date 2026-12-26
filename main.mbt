///|
fn show_result(
  file : String,
  base : Array[(String, Int64)],
  now : Array[(String, Int64)],
) -> Unit {
  let signal = diagnose(base, now)
  let verdict = match signal {
    InvalidKeys => "主键重复或两表键集不同，停止推断"
    Unchanged => "价格与商品仍对应"
    ValuesChanged => "价格值发生变化"
    SortedPermutation =>
      "价格集合和出现次数未变，出现单列排序迹象，需复核"
    Permutation => "只改变了价格归属，需复核"
  }
  println("\{file}  \{verdict}")
  if signal == SortedPermutation {
    for old in base {
      for current in now {
        if old.0 == current.0 && old.1 != current.1 {
          println(
            "  \{old.0}  \{amount_text(old.1)} → \{amount_text(current.1)}",
          )
        }
      }
    }
  }
}

///|
fn demo() -> Unit raise InputError {
  let base = load_column("fixtures/baseline.csv", 2)
  for
    file in [
      "suspect.csv", "whole-rows-sorted.csv", "real-edit.csv", "duplicate-key.csv",
    ] {
    show_result(file, base, load_column("fixtures/" + file, 2))
  }
  if diagnose(
      load_column("fixtures/baseline.csv", 3),
      load_column("fixtures/suspect.csv", 3),
    ) ==
    ValuesChanged {
    println("库存另有数值修改，请单独保留。")
  }
}
