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
  rows : Array[(String, Int32)],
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
  before : Array[(String, Int32)],
  after : Array[(String, Int32)],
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
fn diagnose(
  before : Array[(String, Int32)],
  after : Array[(String, Int32)],
) -> Signal {
  let by_id = align(before, after) catch { _ => return InvalidKeys }
  let changed = after.any(row => before[by_id[row.0]].1 != row.1)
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
