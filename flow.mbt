///|
/// Match exact amounts, never infer a source from row proximity. An unchanged
/// SKU at the same price still counts toward ambiguity.
#derive(ToJson)
struct PriceLink {
  amount : String
  from_sku : String
  to_sku : String
  from_name : String
  to_name : String
  from_record : Int32
  to_record : Int32
}

///|
#derive(ToJson)
struct RepeatedPrice {
  amount : String
  occurrences : Int32
}

///|
struct PriceLinks {
  link_count : Int32
  ambiguous_count : Int32
  links : Array[PriceLink]
  ambiguous : Array[RepeatedPrice]
}

///|
fn product_column(table : Table, opts : Options) -> Int32? {
  for label in ["商品", "商品名称", "品名", "Product"] {
    if label != opts.key &&
      label != opts.price &&
      table.columns.get(label) is Some(j) {
      return Some(j)
    }
  }
  None
}

///|
fn product_name(table : Table, i : Int32, opts : Options) -> String {
  if product_column(table, opts) is Some(j) {
    table.rows[i][j]
  } else {
    ""
  }
}

///|
fn price_links(
  a : Table,
  b : Table,
  opts : Options,
  base : Array[(String, Int64)],
  now : Array[(String, Int64)],
  prices : Map[Int64, PriceGroup]?,
) -> PriceLinks {
  let links = []
  let ambiguous = []
  let mut link_count = 0
  let mut ambiguous_count = 0
  guard prices is Some(groups) else {
    return { links, ambiguous, link_count, ambiguous_count, }
  }
  // Keep baseline ordering even if the first owner of a repeated price didn't change.
  for i, row in base {
    let amount = row.1
    let group = groups[amount]
    if !group.moved || group.first != i {
      continue
    }
    if group.occurrences > 1 {
      ambiguous_count += 1
      if ambiguous_count <= opts.limit {
        ambiguous.push({
          amount: amount_text(amount),
          occurrences: group.occurrences,
        })
      }
      continue
    }
    link_count += 1
    if link_count > opts.limit {
      continue
    }
    let j = group.destination
    links.push({
      amount: amount_text(amount),
      from_sku: row.0,
      to_sku: now[j].0,
      from_name: product_name(a, i, opts),
      to_name: product_name(b, j, opts),
      from_record: i + 2,
      to_record: j + 2,
    })
  }
  { links, ambiguous, link_count, ambiguous_count, }
}
