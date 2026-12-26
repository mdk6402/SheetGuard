///|
test "BOM, CRLF, quoted delimiters, embedded newlines, escapes and final empty fields" {
  let t = parse_csv(
    "\uFEFFSKU,描述,备注\r\n001,\"套装,大号\",\"第一行\r\n\"\"推荐\"\"\"\r\n002,包,",
    "a",
  )
  assert_true(t.header == ["SKU", "描述", "备注"])
  assert_true(
    t.rows ==
    [["001", "套装,大号", "第一行\r\n\"推荐\""], ["002", "包", ""]],
  )
}

///|
test "reject broken quoting without silently shifting columns" {
  for s in ["a,b\n1,\"bad", "a,b\n1,a\"b", "a,b\n1,\"x\"junk"] {
    assert_true((Some(parse_csv(s, "bad")) catch { _ => None }) is None)
  }
}
