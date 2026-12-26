///|
test "secondary edits keep SKU alignment and compare only shared headers" {
  let opts = options([][:])
  let diff = compare_tables(
    load_table("fixtures/baseline.csv"),
    load_table("fixtures/suspect.csv"),
    opts,
    "a",
    "b",
  )
  assert_true(diff.other.length() == 2)
  assert_true(
    diff.other[0].sku == "S02" &&
    diff.other[0].field == "库存" &&
    diff.other[0].new_value == "16",
  )
  assert_true(
    diff.other[1].sku == "S06" &&
    diff.other[1].field == "备注" &&
    diff.other[1].new_value == "换包装",
  )
  let a = parse_csv("SKU,标价_元,库存,备注\n01,1,10,x\n02,2,6,y", "a")
  let b = parse_csv(
    "标价_元,库存,SKU,类别\n2.00,6,02,x\n1.0,10,01,y", "b",
  )
  let result = compare_tables(a, b, opts, "a", "b")
  assert_true(result.report.signal == Unchanged && result.other.is_empty())
  assert_true(result.skipped == ["新增列 类别", "缺少列 备注"])
}
