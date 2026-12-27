///|
test "direction filtering is exact across decimal widths and Int64 boundaries" {
  let a = parse_csv("SKU,标价_元\n001,9.99\n002,92233720368547758.07", "a")
  let b = parse_csv("SKU,标价_元\n001,10.00\n002,92233720368547758.06", "b")
  let diff = compare_tables(a, b, options([][:]), "a", "b")
  let up = filter_prices(diff.report.changes, Map([]), "", "up")
  let down = filter_prices(diff.report.changes, Map([]), "", "down")
  assert_true(up.length() == 1 && up[0].sku == "001")
  assert_true(down.length() == 1 && down[0].sku == "002")
}

///|
test "renames and reordering still return the right SKU when filtering" {
  let a = parse_csv("SKU,商品,标价_元,库存\nP1,Bag,1,9\nP2,Pen,2,8", "a")
  let b = parse_csv(
    "SKU,商品,标价_元,库存\nP2,Pen,1,9\nP1,手提包,2,8", "b",
  )
  let opts = options([][:])
  let diff = compare_tables(a, b, opts, "a", "b")
  for query in ["bag", "手提", "p1"] {
    let names = matching_names(a, b, opts, query)
    let prices = filter_prices(diff.report.changes, names, query, "up")
    let edits = filter_edits(diff.other, names, query, "库存")
    assert_true(prices.length() == 1 && prices[0].sku == "P1")
    assert_true(edits.length() == 1 && edits[0].sku == "P1")
  }
  assert_true(filter_edits(diff.other, Map([]), "pen", "商品").is_empty())
}
