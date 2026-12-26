///|
/// 按稳定主键对齐，after 为当前表中实际出现的顺序。每列单独检验。
#derive(Eq)
enum Signal {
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
  let index : Map[String, Int32] = Map([], capacity=rows.length())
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
  interval : Interval?
  signal : Signal
  same_multiset : Bool
  order : String
  total : Int32
  change_count : Int32
  changes : Array[Change]
}

///|
fn analyze_aligned(
  before : Array[(String, Int64)],
  after : Array[(String, Int64)],
  by_id : Map[String, Int32],
  prices : Map[Int64, PriceGroup]?,
  limit : Int32,
) -> Report {
  let changes = []
  let mut change_count = 0
  let mut first = 0
  let mut last = 0
  for i, row in after {
    let old = by_id[row.0]
    if before[old].1 != row.1 {
      change_count += 1
      if change_count == 1 {
        first = i + 2
      }
      last = i + 2
      if prices is Some(groups) {
        groups[before[old].1].moved = true
      }
      if change_count > limit {
        continue
      }
      changes.push(Change::{
        sku: row.0,
        old_record: old + 2,
        new_record: i + 2,
        old_value: amount_text(before[old].1),
        new_value: amount_text(row.1),
      })
    }
  }
  let same_multiset = prices is Some(_)
  let order = price_order(after)
  let signal : Signal = if change_count == 0 {
    Unchanged
  } else if !same_multiset {
    ValuesChanged
  } else if order == "升序" || order == "降序" {
    SortedPermutation
  } else {
    Permutation
  }
  let interval = if signal == Permutation {
    local_sort(before, after, first, last)
  } else {
    None
  }
  {
    interval,
    signal,
    total: after.length(),
    change_count,
    changes,
    same_multiset,
    order,
  }
}

///|
/// One index verifies the multiset and supplies the destinations for the diagram.
struct PriceGroup {
  mut occurrences : Int32
  mut remaining : Int32
  mut destination : Int32
  mut moved : Bool
  first : Int32
}

///|
fn price_index(
  before : Array[(String, Int64)],
  after : Array[(String, Int64)],
) -> Map[Int64, PriceGroup]? {
  if before.length() != after.length() {
    return None
  }
  let groups : Map[Int64, PriceGroup] = Map([], capacity=before.length())
  for i, row in before {
    match groups.get(row.1) {
      Some(group) => {
        group.occurrences += 1
        group.remaining += 1
      }
      None =>
        groups[row.1] = {
          occurrences: 1,
          remaining: 1,
          destination: 0,
          moved: false,
          first: i,
        }
    }
  }
  for i, row in after {
    guard groups.get(row.1) is Some(group) && group.remaining > 0 else {
      return None
    }
    group.remaining -= 1
    group.destination = i
  }
  Some(groups)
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
