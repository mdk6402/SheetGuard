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
fn diagnose(
  before : Array[(String, Int32)],
  after : Array[(String, Int32)],
) -> Signal {
  let by_id : Map[String, Int32] = Map([])
  for row in before {
    by_id[row.0] = row.1
  }
  if by_id.length() != before.length() || before.length() != after.length() {
    return InvalidKeys
  }
  let mut changed = false
  for pair in after {
    guard by_id.get(pair.0) is Some(previous) else { return InvalidKeys }
    if previous != pair.1 {
      changed = true
    }
    by_id.remove(pair.0)
  }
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
