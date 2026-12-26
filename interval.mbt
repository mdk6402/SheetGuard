///|
#derive(ToJson, Eq)
struct Interval {
  first_record : Int32
  last_record : Int32
  order : String
}

///|
/// Outside these endpoints every SKU has its original amount. The complete
/// multiset check therefore also proves equality inside, including duplicates.
fn local_sort(
  before : Array[(String, Int64)],
  after : Array[(String, Int64)],
  changes : Array[Change],
) -> Interval? {
  guard changes.length() >= 2 else { return None }
  for i, row in after {
    if before[i].0 != row.0 {
      return None
    }
  }
  let first_record = changes[0].new_record
  let last_record = changes[changes.length() - 1].new_record
  let order = price_order(after[first_record - 2:last_record - 1].to_owned())
  guard order == "升序" || order == "降序" else { return None }
  Some({ first_record, last_record, order, })
}
