///|
test "empty details still preserve the interval, independent edits and ambiguous groups" {
  let opts = options(["--limit", "0"][:])
  let a = parse_csv(
    "SKU,标价_元,备注\nA,7,x\nB,3,y\nC,2,z\nD,3,w\nE,1,v", "a",
  )
  let b = parse_csv(
    "SKU,标价_元,备注\nA,7,X\nB,2,Y\nC,3,Z\nD,3,w\nE,1,v", "b",
  )
  let result = compare_tables(a, b, opts, "a", "b")
  assert_true(
    result.report.interval ==
    Some({ first_record: 3, last_record: 4, order: "升序", }),
  )
  assert_true(
    result.report.change_count == 2 && result.report.changes.is_empty(),
  )
  assert_true(result.other_count == 3 && result.other.is_empty())
  assert_true(result.flows.link_count == 1 && result.flows.links.is_empty())
  assert_true(
    result.flows.ambiguous_count == 1 && result.flows.ambiguous.is_empty(),
  )
}

///|
test "links follow baseline order even when displayed edits have a different order" {
  let a = parse_csv("SKU,标价_元\nA,1\nB,2\nC,3", "a")
  let b = parse_csv("SKU,标价_元\nC,2\nB,1\nA,3", "b")
  let opts = options(["--limit", "1"][:])
  let diff = compare_tables(a, b, opts, "a", "b")
  assert_true(
    diff.report.changes.length() == 1 && diff.report.changes[0].sku == "C",
  )
  assert_true(diff.flows.link_count == 3 && diff.flows.links.length() == 1)
  assert_true(
    diff.flows.links[0].from_sku == "A" && diff.flows.links[0].to_sku == "B",
  )
  let fixed = parse_csv(repair(a, b, opts, ["A"]), "copy")
  assert_true(fixed.rows == [["C", "2"], ["B", "1"], ["A", "1"]])
}

///|
test "CSV slices preserve non-BMP characters, blank lines, quotes and final empty fields" {
  let table = parse_csv(
    "\uFEFF编号,商品,备注\r\n\r\n01,🍎,\"x\"\"y\r\n🍐\"\r02,\"🍎\",",
    "表",
  )
  assert_true(
    table.rows == [["01", "🍎", "x\"y\r\n🍐"], ["02", "🍎", ""]],
  )
  assert_true(parse_csv("a,b\n,\r\n", "表").rows == [["", ""]])
  for text in ["a\nx\"y", "a\n\"x\"y", "a\n\"x\"\""] {
    assert_true((Some(parse_csv(text, "表")) catch { _ => None }) is None)
  }
}
