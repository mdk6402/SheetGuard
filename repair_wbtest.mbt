///|
test "repair uses current rows, keeps edits and never changes input" {
  let opts = options([][:])
  let a = load_table("fixtures/baseline.csv")
  let b = load_table("fixtures/suspect.csv")
  let fixed = parse_csv(
    repair(a, b, opts, ["S01", "S02", "S03", "S04", "S06"]),
    "fixed",
  )
  let check = compare_tables(a, fixed, opts, "a", "fixed")
  assert_true(check.report.signal == Unchanged && check.other.length() == 2)
  assert_true(fixed.rows[1][3] == "16" && fixed.rows[5][4] == "换包装")
  assert_true(b.rows[0][2] == "35")
  for ids in [[], ["S05"], ["S01", "S01"]] {
    assert_true((Some(repair(a, b, opts, ids)) catch { _ => None }) is None)
  }
}

///|
test "partial repair keeps key order, column order, special characters and untouched prices" {
  let opts = options([][:])
  let a = parse_csv("SKU,标价_元\nA,1.0\nB,2", "a")
  let b = parse_csv(
    "备注,标价_元,SKU\n\"hello,\n\"\"x\"\"\",1,B\n,2,A", "b",
  )
  let fixed = parse_csv(repair(a, b, opts, ["A"]), "fixed")
  assert_true(fixed.header == b.header && fixed.rows[0] == b.rows[0])
  assert_true(fixed.rows[1] == ["", "1.0", "A"])
}

///|
test "withhold exports for genuine edits or possible spreadsheet formulas" {
  let opts = options([][:])
  let a = load_table("fixtures/baseline.csv")
  let edited = load_table("fixtures/real-edit.csv")
  assert_true(
    (Some(repair(a, edited, opts, ["S02"])) catch { _ => None }) is None,
  )
  let b = load_table("fixtures/suspect.csv")
  for value in ["=1+1", "  @example", "\t+2", "－2"] {
    b.rows[0][4] = value
    assert_true((Some(repair(a, b, opts, ["S01"])) catch { _ => None }) is None)
  }
}
