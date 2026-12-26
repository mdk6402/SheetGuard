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
