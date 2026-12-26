///|
/// 按稳定主键对齐，after 为当前表中实际出现的顺序。每列单独检验。
#derive(Eq)
enum Signal {
  InvalidKeys
  Unchanged
  ValuesChanged
  Permutation
  SortedPermutation
}

///|
fn index_keys(
  rows : Array[(String, Int64)],
  source : String,
) -> Map[String, Int32] raise InputError {
  let index : Map[String, Int32] = Map([])
  for i, row in rows {
    let id = row.0
    if id.trim().length() == 0 {
      raise Invalid("\{source}第\{i+2}条记录的主键为空")
    }
    if index.get(id) is Some(previous) {
      raise Invalid(
        "\{source}第\{i+2}条记录的主键 \{id} 重复，首次出现在第\{previous+2}条记录",
      )
    }
    index[id] = i
  }
  index
}

///|
fn align(
  before : Array[(String, Int64)],
  after : Array[(String, Int64)],
) -> Map[String, Int32] raise InputError {
  let old = index_keys(before, "历史表")
  let current = index_keys(after, "当前表")
  for i, row in after {
    if !old.contains(row.0) {
      raise Invalid("当前表第\{i+2}条记录新增主键 \{row.0}")
    }
  }
  for i, row in before {
    if !current.contains(row.0) {
      raise Invalid(
        "当前表缺少历史表第\{i+2}条记录的主键 \{row.0}",
      )
    }
  }
  old
}

///|
#derive(ToJson)
struct Change {
  sku : String
  old_record : Int32
  new_record : Int32
  old_value : String
  new_value : String
}

///|
struct Report {
  signal : Signal
  same_multiset : Bool
  order : String
  total : Int32
  changes : Array[Change]
}

///|
fn analyze(
  before : Array[(String, Int64)],
  after : Array[(String, Int64)],
) -> Report raise InputError {
  let by_id = align(before, after)
  let changes = []
  for i, row in after {
    let old = by_id[row.0]
    if before[old].1 != row.1 {
      changes.push(Change::{
        sku: row.0,
        old_record: old + 2,
        new_record: i + 2,
        old_value: amount_text(before[old].1),
        new_value: amount_text(row.1),
      })
    }
  }
  let same_multiset = same_prices(before, after)
  let order = price_order(after)
  let signal : Signal = if changes.is_empty() {
    Unchanged
  } else if !same_multiset {
    ValuesChanged
  } else if order == "升序" || order == "降序" {
    SortedPermutation
  } else {
    Permutation
  }
  { signal, total: after.length(), changes, same_multiset, order, }
}

///|
fn diagnose(
  before : Array[(String, Int64)],
  after : Array[(String, Int64)],
) -> Signal {
  let report = analyze(before, after) catch { _ => return InvalidKeys }
  report.signal
}

///|
fn same_prices(
  before : Array[(String, Int64)],
  after : Array[(String, Int64)],
) -> Bool {
  if before.length() != after.length() {
    return false
  }
  let counts : Map[Int64, Int32] = Map([])
  for row in before {
    counts[row.1] = counts.get(row.1).unwrap_or(0) + 1
  }
  for row in after {
    guard counts.get(row.1) is Some(n) && n > 0 else { return false }
    counts[row.1] = n - 1
  }
  true
}

///|
fn price_order(rows : Array[(String, Int64)]) -> String {
  let mut up = false
  let mut down = false
  for i = 1; i < rows.length(); i = i + 1 {
    if rows[i - 1].1 < rows[i].1 {
      up = true
    }
    if rows[i - 1].1 > rows[i].1 {
      down = true
    }
    if up && down {
      return "非单调"
    }
  }
  if up {
    "升序"
  } else if down {
    "降序"
  } else {
    "全部相同"
  }
}
