///|
test "detail limit accepts zero and rejects negative, overflow or duplicate options" {
  assert_true(options([][:]).limit == 20)
  assert_true(options(["--limit", "0"][:]).limit == 0)
  for
    args in [
      ["--limit", "-1"],
      ["--limit", "10001"],
      ["--limit", "2", "--limit", "1"],
      ["--limit", "1.2"],
    ] {
    assert_true((Some(options(args[:])) catch { _ => None }) is None)
  }
  assert_true(display("x\n\u001b[2J") == "x\\n�[2J")
}

///|
test "JSON keeps totals with no individual records" {
  let opts = options(["--format", "json", "--limit", "0"][:])
  assert_true(opts.json)
  let result = compare_tables(
    load_table("fixtures/baseline.csv"),
    load_table("fixtures/suspect.csv"),
    opts,
    "a",
    "b",
  )
  let text = report_json(result, opts.limit).stringify()
  assert_true(
    text.contains("sorted_permutation") &&
    !text.contains("S01") &&
    !text.contains("S06"),
  )
}
