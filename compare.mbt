///|
#derive(ToJson)
struct Edit {
  sku : String
  field : String
  old_value : String
  new_value : String
}

///|
struct Comparison {
  flows : PriceLinks
  report : Report
  other : Array[Edit]
  skipped : Array[String]
}

///|
fn compare_tables(
  a : Table,
  b : Table,
  opts : Options,
  before : String,
  after : String,
) -> Comparison raise InputError {
  let base = select_prices(a, opts, before)
  let now = select_prices(b, opts, after)
  let index = align(base, now)
  let report = analyze_aligned(base, now, index)
  let skipped = []
  let shared = []
  for j, title in b.header {
    if title == opts.key || title == opts.price {
      continue
    }
    match a.columns.get(title) {
      None => skipped.push("新增列 \{title}")
      Some(k) => shared.push((title, k, j))
    }
  }
  for title in a.header {
    if !b.columns.contains(title) {
      skipped.push("缺少列 \{title}")
    }
  }
  let other = []
  for i, row in now {
    let old = a.rows[index[row.0]]
    for field in shared {
      let previous = old[field.1]
      let current = b.rows[i][field.2]
      if previous != current {
        other.push(Edit::{
          sku: row.0,
          field: field.0,
          old_value: previous,
          new_value: current,
        })
      }
    }
  }
  { flows: price_links(a, b, opts, base, now, report), report, other, skipped, }
}
