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

///|
test "precise schema and record diagnostics include unrelated duplicate columns" {
  for
    pair in [
      ("id,a,a\n1,x,y", "第3列与第2列重名"),
      ("id,  \n1,x", "第2列为空"),
      ("a,b\n1,2,3", "应有2列，实际3列"),
      ("a,b\n1,\"bad", "第2条记录第2列"),
    ] {
    let reason = try {
      ignore(parse_csv(pair.0, "input"))
      ""
    } catch {
      Invalid(s) => s
    }
    assert_true(reason.contains("input") && reason.contains(pair.1))
  }
}
