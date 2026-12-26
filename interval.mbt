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
  first_record : Int32,
  last_record : Int32,
) -> Interval? {
  guard last_record > first_record else { return None }
  for i, row in after {
    if before[i].0 != row.0 {
      return None
    }
  }
  let order = price_order(after[first_record - 2:last_record - 1].to_owned())
  guard order == "升序" || order == "降序" else { return None }
  Some({ first_record, last_record, order, })
}
