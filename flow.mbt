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
  links : Array[PriceLink]
  ambiguous : Array[RepeatedPrice]
}

///|
fn product_name(table : Table, i : Int32, opts : Options) -> String {
  for label in ["商品", "商品名称", "品名", "Product"] {
    if label != opts.key &&
      label != opts.price &&
      table.columns.get(label) is Some(j) {
      return table.rows[i][j]
    }
  }
  ""
}

///|
fn price_links(
  a : Table,
  b : Table,
  opts : Options,
  base : Array[(String, Int64)],
  now : Array[(String, Int64)],
  report : Report,
) -> PriceLinks {
  let result : PriceLinks = { links: [], ambiguous: [], }
  if !report.same_multiset || report.changes.is_empty() {
    return result
  }
  let counts : Map[Int64, Int32] = Map([])
  let destinations : Map[Int64, Int32] = Map([])
  for i, row in now {
    counts[row.1] = counts.get(row.1).unwrap_or(0) + 1
    destinations[row.1] = i
  }
  let changed : Map[Int64, Bool] = Map([])
  for item in report.changes {
    changed[base[item.old_record - 2].1] = true
  }
  for i, row in base {
    let amount = row.1
    if !changed.contains(amount) {
      continue
    }
    changed.remove(amount)
    let count = counts[amount]
    if count > 1 {
      result.ambiguous.push({ amount: amount_text(amount), occurrences: count, })
      continue
    }
    let j = destinations[amount]
    result.links.push({
      amount: amount_text(amount),
      from_sku: row.0,
      to_sku: now[j].0,
      from_name: product_name(a, i, opts),
      to_name: product_name(b, j, opts),
      from_record: i + 2,
      to_record: j + 2,
    })
  }
  result
}
