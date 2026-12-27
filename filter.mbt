///|
/// Price strings come from amount_text (non-negative, no leading zeros and
/// exactly two decimal places). Avoid floating point even for Int64 maxima.
fn price_increased(item : Change) -> Bool {
  if item.new_value.length() == item.old_value.length() {
    item.new_value > item.old_value
  } else {
    item.new_value.length() > item.old_value.length()
  }
}

///|
/// Look up matching names in both versions. A rename or row reorder must not
/// associate a search hit with the wrong SKU.
fn matching_names(
  a : Table,
  b : Table,
  opts : Options,
  query : String,
) -> Map[String, Bool] {
  let found : Map[String, Bool] = Map([])
  if query != "" {
    for table in [a, b] {
      if product_column(table, opts) is Some(col) {
        let key = table.columns[opts.key]
        for row in table.rows {
          if row[col].to_lower().contains(query) {
            found[row[key]] = true
          }
        }
      }
    }
  }
  found
}

///|
fn filter_prices(
  items : Array[Change],
  names : Map[String, Bool],
  query : String,
  direction : String,
) -> Array[Change] {
  items.filter(fn(item) {
    if direction != "" && price_increased(item) != (direction == "up") {
      return false
    }
    query == "" ||
    item.sku.to_lower().contains(query) ||
    names.contains(item.sku) ||
    item.old_value.contains(query) ||
    item.new_value.contains(query)
  })
}

///|
fn filter_edits(
  items : Array[Edit],
  names : Map[String, Bool],
  query : String,
  field : String,
) -> Array[Edit] {
  items.filter(fn(item) {
    if field != "" && item.field != field {
      return false
    }
    query == "" ||
    item.sku.to_lower().contains(query) ||
    names.contains(item.sku) ||
    item.old_value.to_lower().contains(query) ||
    item.new_value.to_lower().contains(query) ||
    item.field.to_lower().contains(query)
  })
}
