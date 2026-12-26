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
  let signal = classify(before, after, !changes.is_empty())
  { signal, total: after.length(), changes, }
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
fn classify(
  before : Array[(String, Int64)],
  after : Array[(String, Int64)],
  changed : Bool,
) -> Signal {
  if !changed {
    return Unchanged
  }
  let a = before.map(r => r.1)
  let b = after.map(r => r.1)
  let original_order = b.iter().collect()
  a.sort()
  b.sort()
  if a != b {
    return ValuesChanged
  }
  if original_order == a || original_order == a.rev() {
    SortedPermutation
  } else {
    Permutation
  }
}
