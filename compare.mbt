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
  other_count : Int32
  other : Array[Edit]
  skipped_count : Int32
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
  let prices = price_index(base, now)
  let report = analyze_aligned(base, now, index, prices, opts.limit)
  let skipped = []
  let mut skipped_count = 0
  fn skip(label : String) -> Unit {
    skipped_count += 1
    if skipped_count <= opts.limit {
      skipped.push(label)
    }
  }
  let shared = []
  for j, title in b.header {
    if title == opts.key || title == opts.price {
      continue
    }
    match a.columns.get(title) {
      None => skip("新增列 \{title}")
      Some(k) => shared.push((title, k, j))
    }
  }
  for title in a.header {
    if !b.columns.contains(title) {
      skip("缺少列 \{title}")
    }
  }
  let other = []
  let mut other_count = 0
  for i, row in now {
    let old = a.rows[index[row.0]]
    for field in shared {
      let previous = old[field.1]
      let current = b.rows[i][field.2]
      if previous != current {
        other_count += 1
        if other_count > opts.limit {
          continue
        }
        other.push(Edit::{
          sku: row.0,
          field: field.0,
          old_value: previous,
          new_value: current,
        })
      }
    }
  }
  {
    flows: price_links(a, b, opts, base, now, prices),
    report,
    other_count,
    other,
    skipped_count,
    skipped,
  }
}
